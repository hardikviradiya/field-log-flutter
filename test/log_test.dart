import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:field_log/store.dart';

void main() {
  sqfliteFfiInit();
  test(
    'failed visit survives reopen and is acknowledged once, even next day',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      final file = '${dir.path}/test.db';
      final day = DateTime(2026, 4, 1);
      var log = Log(await openLog(databaseFactoryFfiNoIsolate, file));
      await log.save('Market', 'Follow up', 'Friday', day);
      await expectLater(
        log.sync((_) async => throw Exception('offline')),
        throwsException,
      );
      await log.db.close();
      log = Log(await openLog(databaseFactoryFfiNoIsolate, file));
      expect((await log.today(day)).single['note'], 'Friday');
      expect(await log.today(DateTime(2026, 4, 2)), isEmpty);
      expect(await log.pending(), 1);
      final sent = <Visit>[];
      for (var i = 0; i < 2; i++) {
        await log.sync((row) async => sent.add(row));
      }
      expect(sent.single['shop'], 'Market');
      expect(await log.pending(), 0);
      await log.db.close();
      await dir.delete(recursive: true);
    },
  );
}
