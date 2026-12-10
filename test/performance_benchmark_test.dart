import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasksync_pro/core/database/local_database.dart';

void main() {
  test('Database insert & query benchmark across 10, 100, 1000, 10000 tasks',
      () async {
    for (final count in [10, 100, 1000, 10000]) {
      final db = AppDatabase(NativeDatabase.memory());
      final swInsert = Stopwatch()..start();
      await db.batch((batch) {
        batch.insertAll(
          db.localTasks,
          List.generate(
            count,
            (i) => LocalTasksCompanion.insert(
              id: 'bench-$count-$i',
              userId: 'bench-user',
              workspaceId: 'bench-ws',
              title: 'Benchmark Task $i',
              priority: Value(i % 4 == 0 ? 'high' : 'medium'),
            ),
          ),
        );
      });
      swInsert.stop();

      final swQuery = Stopwatch()..start();
      final rows = await (db.select(db.localTasks)
            ..where((t) =>
                t.userId.equals('bench-user') & t.isDeleted.equals(false)))
          .get();
      swQuery.stop();

      final swSearch = Stopwatch()..start();
      final matched = rows
          .where((r) => r.title.toLowerCase().contains('task 9'))
          .toList();
      swSearch.stop();

      // ignore: avoid_print
      print(
          'BENCHMARK count=$count insert_ms=${swInsert.elapsedMilliseconds} query_ms=${swQuery.elapsedMilliseconds} search_ms=${swSearch.elapsedMilliseconds} matched=${matched.length}');
      expect(rows.length, count);
      await db.close();
    }
  });
}
