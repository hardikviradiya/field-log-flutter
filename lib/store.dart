import 'package:sqflite/sqflite.dart';

typedef Visit = Map<String, Object?>;

Future<Database> openLog(DatabaseFactory factory, String path) =>
    factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE visits(id INTEGER PRIMARY KEY, shop TEXT, outcome TEXT, note TEXT, stamp INTEGER, synced INTEGER DEFAULT 0)',
          );
          await db.execute(
            'CREATE TABLE receipts(id INTEGER PRIMARY KEY, payload TEXT)',
          );
        },
      ),
    );

class Log {
  Log(this.db);
  final Database db;
  bool busy = false;
  Future<int> save(String shop, String outcome, String note, DateTime time) =>
      db.insert('visits', {
        'shop': shop,
        'outcome': outcome,
        'note': note,
        'stamp': time.millisecondsSinceEpoch,
      });
  Future<List<Visit>> today(DateTime now) {
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 1);
    return db.query(
      'visits',
      where: 'stamp >= ? AND stamp < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'stamp DESC,id DESC',
    );
  }

  Future<int> pending() async => Sqflite.firstIntValue(
    await db.rawQuery('SELECT count(*) FROM visits WHERE synced=0'),
  )!;
  Future<void> sync(Future<void> Function(Visit) send) async {
    if (busy) return;
    busy = true;
    try {
      for (final row in await db.query('visits', where: 'synced=0')) {
        await send(row);
        await db.update(
          'visits',
          {'synced': 1},
          where: 'id=?',
          whereArgs: [row['id']],
        );
      }
    } finally {
      busy = false;
    }
  }
}
