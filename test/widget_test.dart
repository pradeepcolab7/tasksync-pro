import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasksync_pro/app/providers.dart';
import 'package:tasksync_pro/core/database/local_database.dart';
import 'package:tasksync_pro/core/router/app_router.dart';
import 'package:tasksync_pro/main.dart';

void main() {
  testWidgets(
      'TaskSyncProApp renders Public Landing Page and routes to Dashboard',
      (tester) async {
    final inMemoryDb = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(inMemoryDb),
        ],
        child: const TaskSyncProApp(skipBootstrap: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('TaskSync Pro'), findsOneWidget);
    expect(find.text('Create Free Account'), findsWidgets);
    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Created by: Dr. Pradeep Gupta'), findsOneWidget);

    appRouter.go('/dashboard');
    await tester.pumpAndSettle();

    expect(find.text('Smart Dashboard'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    appRouter.go('/projects');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create_project_button')), findsOneWidget);
    expect(find.byTooltip('Quick Add Task'), findsNothing);
    await tester.tap(find.byKey(const Key('create_project_button')));
    await tester.pumpAndSettle();

    expect(find.text('New Project'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextField, 'Project Name'),
      'Research Launch',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Objectives / Scope'),
      'Prepare the publication plan',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();

    expect(find.text('Research Launch'), findsOneWidget);
    expect(find.text('Prepare the publication plan'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await inMemoryDb.close();
  });
}
