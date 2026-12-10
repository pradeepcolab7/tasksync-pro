import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasksync_pro/core/database/local_database.dart';
import 'package:tasksync_pro/core/services/demo_data_service.dart';
import 'package:tasksync_pro/core/services/sync_service.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('isolates local tasks between independent user accounts', () async {
    await db.into(db.localTasks).insert(
          LocalTasksCompanion.insert(
            id: 't-user-a',
            userId: 'user-a',
            workspaceId: 'ws-a',
            title: 'User A Private Task',
          ),
        );
    await db.into(db.localTasks).insert(
          LocalTasksCompanion.insert(
            id: 't-user-b',
            userId: 'user-b',
            workspaceId: 'ws-b',
            title: 'User B Task',
          ),
        );

    final userATasks = await (db.select(db.localTasks)
          ..where((t) => t.userId.equals('user-a')))
        .get();
    final userBTasks = await (db.select(db.localTasks)
          ..where((t) => t.userId.equals('user-b')))
        .get();

    expect(userATasks.length, equals(1));
    expect(userATasks.first.title, equals('User A Private Task'));
    expect(userBTasks.length, equals(1));
    expect(userBTasks.first.title, equals('User B Task'));
  });

  test('seeds and cleanly removes demo data without affecting real tasks',
      () async {
    await db.into(db.localTasks).insert(
          LocalTasksCompanion.insert(
            id: 'real-task-1',
            userId: 'user-a',
            workspaceId: 'ws-a',
            title: 'Real Production Task',
            isDemo: const Value(false),
          ),
        );

    await DemoDataService.seedDemoData(
      db: db,
      userId: 'user-a',
      workspaceId: 'ws-a',
    );
    var all = await db.select(db.localTasks).get();
    expect(all.length, greaterThan(1));

    await DemoDataService.removeDemoData(db: db, userId: 'user-a');
    all = await db.select(db.localTasks).get();
    expect(all.length, equals(1));
    expect(all.first.id, equals('real-task-1'));
  });

  test('enqueues durable offline sync outbox operations', () async {
    final sync = SyncService(db);
    await sync.enqueueOperation(
      userId: 'user-a',
      workspaceId: 'ws-a',
      entityType: 'task',
      entityId: 't-1',
      operation: 'create',
      baseVersion: 0,
      payload: {'title': 'Offline Task'},
    );

    final outbox = await db.select(db.localSyncOutbox).get();
    expect(outbox.length, equals(1));
    expect(outbox.first.status, equals('pending'));
  });
}
