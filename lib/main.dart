import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'store.dart';

const green = Color(0xff106452);
const outcomes = ['Order placed', 'Follow up', 'No order', 'Shop closed'];
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await openLog(
    databaseFactory,
    path.join(await getDatabasesPath(), 'field.db'),
  );
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green),
        scaffoldBackgroundColor: const Color(0xfff5f6f1),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 54),
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      home: Visits(Log(db)),
    ),
  );
}

class Visits extends StatefulWidget {
  const Visits(this.log, {super.key});
  final Log log;
  @override
  State<Visits> createState() => _VisitsState();
}

class _VisitsState extends State<Visits> {
  List<Visit> rows = [];
  int count = 0;
  String status = 'Checking connection';
  DateTime date = DateTime.now();
  late final Timer timer;
  late final StreamSubscription<List<ConnectivityResult>> sub;
  late final AppLifecycleListener listener;
  bool running = false, again = false;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
    sub = Connectivity().onConnectivityChanged.listen((_) => refresh());
    listener = AppLifecycleListener(onResume: refresh);
  }

  @override
  void dispose() {
    timer.cancel();
    sub.cancel();
    listener.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final now = DateTime.now();
    final data = await widget.log.today(now);
    final pending = await widget.log.pending();
    if (mounted) {
      setState(() {
        date = now;
        rows = data;
        count = pending;
      });
    }
  }

  Future<void> refresh() async {
    if (running) {
      again = true;
      return;
    }
    running = true;
    try {
      await load();
      final offline = (await Connectivity().checkConnectivity()).contains(
        ConnectivityResult.none,
      );
      if (!mounted) return;
      setState(
        () => status = offline
            ? 'Offline · saved on phone'
            : count > 0
            ? 'Syncing…'
            : 'All synced',
      );
      if (!offline && count > 0) {
        await widget.log.sync((row) async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          if ((await Connectivity().checkConnectivity()).contains(
            ConnectivityResult.none,
          )) {
            throw StateError('Disconnected');
          }
          await widget.log.db.insert('receipts', {
            'id': row['id'],
            'payload': jsonEncode(row),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        });
        await load();
        if (mounted) {
          setState(() => status = count == 0 ? 'All synced' : 'Sync pending');
        }
      }
    } catch (_) {
      if (mounted) setState(() => status = 'Sync failed · retrying soon');
    } finally {
      running = false;
      if (again && mounted) {
        again = false;
        refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.route_rounded, color: green),
                const SizedBox(width: 8),
                const Text(
                  'Field Log',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: green,
                    fontSize: 18,
                  ),
                ),
                const Spacer(),
                Text(DateFormat('EEE, MMM d').format(date)),
              ],
            ),
            const SizedBox(height: 26),
            Text(
              "Today's visits (${rows.length})",
              style: const TextStyle(
                fontSize: 29,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: count > 0
                    ? const Color(0xffffedcb)
                    : const Color(0xffdceee4),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.only(left: 14),
              child: Row(
                children: [
                  Icon(
                    count > 0
                        ? Icons.cloud_upload_outlined
                        : Icons.cloud_done_outlined,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(count > 0 ? '$status\n$count pending' : status),
                  ),
                  IconButton(
                    onPressed: refresh,
                    tooltip: 'Retry sync',
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            Expanded(
              child: rows.isEmpty
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          backgroundColor: Color(0xffe1ebdf),
                          radius: 42,
                          child: Icon(
                            Icons.storefront_outlined,
                            size: 42,
                            color: green,
                          ),
                        ),
                        SizedBox(height: 18),
                        Text(
                          'No visits yet',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text('Log your first stop, even offline.'),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      itemCount: rows.length,
                      itemBuilder: (_, i) {
                        final v = rows[i];
                        final done = v['synced'] == 1;
                        return Card(
                          color: Colors.white,
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(17),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${v["shop"]}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 18,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      DateFormat.jm().format(
                                        DateTime.fromMillisecondsSinceEpoch(
                                          v['stamp'] as int,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (v['note'] != '')
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text('${v["note"]}'),
                                  ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${v["outcome"]}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      done ? '✓ Synced' : '◷ Pending',
                                      style: TextStyle(
                                        color: done ? green : Colors.brown,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            FilledButton.icon(
              onPressed: () async {
                if (await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(builder: (_) => Entry(widget.log)),
                        ) ==
                        true &&
                    mounted) {
                  refresh();
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Log visit'),
            ),
          ],
        ),
      ),
    ),
  );
}

class Entry extends StatefulWidget {
  const Entry(this.log, {super.key});
  final Log log;
  @override
  State<Entry> createState() => _EntryState();
}

class _EntryState extends State<Entry> {
  String shop = '', note = '';
  String? outcome;
  bool saving = false;
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Log visit')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              decoration: const InputDecoration(labelText: 'Shop name'),
              textCapitalization: TextCapitalization.words,
              onChanged: (s) => setState(() => shop = s.trim()),
            ),
            const SizedBox(height: 24),
            const Text(
              'Outcome',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final item in outcomes)
                  ChoiceChip(
                    label: Text(item),
                    selected: outcome == item,
                    onSelected: (_) => setState(() => outcome = item),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                alignLabelWithHint: true,
              ),
              maxLines: 4,
              onChanged: (s) => note = s.trim(),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: saving || shop.isEmpty || outcome == null
                  ? null
                  : () async {
                      setState(() => saving = true);
                      try {
                        await widget.log.save(
                          shop,
                          outcome!,
                          note,
                          DateTime.now(),
                        );
                        if (context.mounted) Navigator.pop(context, true);
                      } catch (_) {
                        if (context.mounted) {
                          setState(() => saving = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Could not save. Please try again.',
                              ),
                            ),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save visit'),
            ),
            const SizedBox(height: 12),
            const Text(
              'Saves on this phone first.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}
