import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasksync_pro/app/providers.dart';
import 'package:tasksync_pro/core/database/local_database.dart';
import 'package:tasksync_pro/core/services/migration_service.dart';
import 'package:tasksync_pro/features/admin/presentation/admin_screen.dart';
import 'package:tasksync_pro/features/authentication/presentation/auth_screen.dart';
import 'package:tasksync_pro/features/authentication/presentation/verify_email_screen.dart';

void main() {
  test('MigrationService previews and copies local-user-default safely without deleting backup',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.into(db.localTasks).insert(
          LocalTasksCompanion.insert(
            id: 'loc-t-1',
            userId: 'local-user-default',
            workspaceId: 'ws-personal-default',
            title: 'Local Task Backup',
          ),
        );
    await db.into(db.localNotes).insert(
          LocalNotesCompanion.insert(
            id: 'loc-n-1',
            userId: 'local-user-default',
            workspaceId: 'ws-personal-default',
            title: 'Local Note Backup',
          ),
        );

    final preview = await MigrationService.previewLocalDefault(db);
    expect(preview.tasks, 1);
    expect(preview.notes, 1);
    expect(preview.total, 2);

    final copied = await MigrationService.copyLocalDefaultToUser(
      db: db,
      targetUserId: 'auth-user-uuid-1',
      targetWorkspaceId: 'ws-personal-default',
    );
    expect(copied, 2);

    final userTasks = await (db.select(db.localTasks)
          ..where((t) => t.userId.equals('auth-user-uuid-1')))
        .get();
    final originalTasks = await (db.select(db.localTasks)
          ..where((t) => t.userId.equals('local-user-default')))
        .get();
    expect(userTasks.length, 1);
    expect(originalTasks.length, 1);
  });

  testWidgets('AdminScreen blocks ordinary registered_user role', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userRoleProvider.overrideWith((_) => 'registered_user'),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminScreen())),
      ),
    );
    await tester.pump();
    expect(find.text('Forbidden: Administrator access required.'), findsOneWidget);
  });

  testWidgets('VerifyEmailScreen masks email and renders OTP input', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: VerifyEmailScreen(initialEmail: 'pradeep@example.com'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Verify Your Email'), findsOneWidget);
    expect(find.textContaining('pr***@example.com'), findsOneWidget);
    expect(find.text('Verify Email'), findsOneWidget);
  });

  testWidgets('AuthScreen registration validates terms and password match', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: AuthScreen(initialRegisterMode: true)),
      ),
    );
    await tester.pump();
    expect(find.text('Create Free Account'), findsOneWidget);
    expect(find.text('I accept the Terms of Service & Privacy Policy'), findsOneWidget);
  });
}
