import 'package:drift/drift.dart' hide Column;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);

    return StreamBuilder<List<LocalTask>>(
      stream: (db.select(db.localTasks)
            ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false)))
          .watch(),
      builder: (context, snap) {
        final tasks = snap.data ?? const <LocalTask>[];
        final completed = tasks.where((t) => t.status == 'completed').length;
        final inProgress = tasks.where((t) => t.status == 'in_progress').length;
        final pending = tasks
            .where((t) => t.status != 'completed' && t.status != 'in_progress')
            .length;

        final totalEst =
            tasks.fold<int>(0, (s, t) => s + (t.estimatedMinutes ?? 0));
        final totalAct = tasks.fold<int>(0, (s, t) => s + t.actualMinutes);

        final priorities = ['critical', 'urgent', 'high', 'medium', 'low'];
        final priorityCounts = priorities
            .map((p) => tasks.where((t) => t.priority == p).length.toDouble())
            .toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Productivity Analytics',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Calculated strictly from your local/synced records (${tasks.length} tasks).',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Task Status Distribution',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 200,
                      child: tasks.isEmpty
                          ? const Center(child: Text('No task data yet'))
                          : PieChart(
                              PieChartData(
                                sections: [
                                  PieChartSectionData(
                                    value: completed.toDouble(),
                                    title: 'Done\n$completed',
                                    color: Colors.green,
                                    radius: 65,
                                  ),
                                  PieChartSectionData(
                                    value: inProgress.toDouble(),
                                    title: 'Active\n$inProgress',
                                    color: const Color(0xFF0D9488),
                                    radius: 65,
                                  ),
                                  PieChartSectionData(
                                    value: pending.toDouble(),
                                    title: 'Pending\n$pending',
                                    color: const Color(0xFF0F4C81),
                                    radius: 65,
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Priority Breakdown (C / U / H / M / L)',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 200,
                      child: BarChart(
                        BarChartData(
                          borderData: FlBorderData(show: false),
                          barGroups: List.generate(
                            priorities.length,
                            (i) => BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: priorityCounts[i],
                                  color: const Color(0xFF0D9488),
                                  width: 22,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.timelapse, color: Color(0xFF0F4C81)),
                title: const Text('Estimated vs Actual Duration'),
                subtitle: Text(
                    'Estimated: $totalEst min • Actual Logged: $totalAct min'),
              ),
            ),
          ],
        );
      },
    );
  }
}
