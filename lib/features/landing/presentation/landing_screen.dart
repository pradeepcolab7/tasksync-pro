import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 960;
    final bg = isDark ? AppTokens.darkBackground : AppTokens.lightBackground;
    final border = isDark ? AppTokens.darkBorder : AppTokens.lightBorder;

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: border)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTokens.primaryIndigo, AppTokens.darkAccent],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.bolt_rounded,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'TaskSync Pro',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => context.go('/auth'),
                    child: const Text('Sign In'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => context.go('/auth?mode=register'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTokens.darkAccent,
                      foregroundColor: const Color(0xFF06201E),
                      padding: EdgeInsets.symmetric(
                        horizontal: width < 520 ? 12 : 16,
                        vertical: 10,
                      ),
                    ),
                    child: Text(
                      width < 520 ? 'Get Started' : 'Create Free Account',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 64 : 20,
              vertical: isWide ? 48 : 28,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 5, child: _HeroCopy(isWide: isWide)),
                      const SizedBox(width: 40),
                      const Expanded(flex: 6, child: _DemoPreviewCard()),
                    ],
                  )
                else ...[
                  _HeroCopy(isWide: isWide),
                  const SizedBox(height: 28),
                  const _DemoPreviewCard(),
                ],
                const SizedBox(height: 52),
                Text(
                  'Everything you need in one private workspace',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  alignment: WrapAlignment.center,
                  children: const [
                    _FeatureTile(
                      icon: Icons.check_circle_outline,
                      title: 'Smart Tasks & Subtasks',
                      desc: 'Priorities, Eisenhower matrix, recycle bin, and inline subtasks.',
                    ),
                    _FeatureTile(
                      icon: Icons.view_kanban_outlined,
                      title: 'Projects, Kanban & Gantt',
                      desc: 'Organize milestones with live completion tracking and timelines.',
                    ),
                    _FeatureTile(
                      icon: Icons.calendar_month_outlined,
                      title: 'Calendar & Reminders',
                      desc: 'Month, Agenda, and Timeline views with .ics export.',
                    ),
                    _FeatureTile(
                      icon: Icons.timer_outlined,
                      title: 'Pomodoro Focus Timer',
                      desc: 'Timestamp-accurate focus sessions with break intervals.',
                    ),
                    _FeatureTile(
                      icon: Icons.science_outlined,
                      title: 'Research & Academics',
                      desc: 'Track manuscripts, habits, goals, and structured notes.',
                    ),
                    _FeatureTile(
                      icon: Icons.verified_user_outlined,
                      title: 'Isolated Cloud Sync',
                      desc: 'Email OTP verification and PostgreSQL Row Level Security.',
                    ),
                  ],
                ),
                const SizedBox(height: 48),
                Divider(color: border),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Text(
                      '© 2026 TaskSync Pro • Support: pradeepcolab7@gmail.com',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => _showLegalDialog(
                            context,
                            'Privacy Policy',
                            'TaskSync Pro stores your personal tasks, projects, notes, and focus sessions in your private account workspace protected by PostgreSQL Row Level Security (RLS). Email verification establishes ownership of your email address. We do not sell user data or expose private records to other users.',
                          ),
                          child: const Text('Privacy Policy'),
                        ),
                        TextButton(
                          onPressed: () => _showLegalDialog(
                            context,
                            'Terms of Service',
                            'By creating a TaskSync Pro account, you agree to use the platform lawfully, keep your credentials secure, and understand that free-tier cloud resources are provided on a best-effort basis. You may export or delete your account data at any time.',
                          ),
                          child: const Text('Terms of Service'),
                        ),
                      ],
                    ),
                  ],
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  static void _showLegalDialog(
      BuildContext context, String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 460, child: Text(body)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.isWide});
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          isWide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTokens.primaryIndigo.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'TaskSync Pro V3.0 • Multi-User Cloud Workspace',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF818CF8)),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Organize smarter.\nFocus better.\nAchieve more.',
          textAlign: isWide ? TextAlign.left : TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.12,
              ),
        ),
        const SizedBox(height: 16),
        Text(
          'Your personal workspace for tasks, projects, schedules, focused work and everyday productivity.',
          textAlign: isWide ? TextAlign.left : TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTokens.darkTextSecondary,
              ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: isWide ? WrapAlignment.start : WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => context.go('/auth?mode=register'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTokens.darkAccent,
                foregroundColor: const Color(0xFF06201E),
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              ),
              icon: const Icon(Icons.rocket_launch_outlined, size: 18),
              label: const Text('Create Free Account',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/auth'),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              ),
              icon: const Icon(Icons.login, size: 18),
              label: const Text('Sign In'),
            ),
          ],
        ),
      ],
    );
  }
}

class _DemoPreviewCard extends StatelessWidget {
  const _DemoPreviewCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Workspace Preview',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTokens.warning.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'DEMONSTRATION PREVIEW',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.warning),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _demoRow('Finalize literature review', 'Research • CRITICAL',
                AppTokens.error),
            const SizedBox(height: 8),
            _demoRow('Sprint planning & Kanban triage', 'Projects • HIGH',
                AppTokens.warning),
            const SizedBox(height: 8),
            _demoRow('25m Deep Focus Pomodoro', 'Focus • MEDIUM',
                AppTokens.darkAccent),
          ],
        ),
      ),
    );
  }

  static Widget _demoRow(String title, String sub, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                Text(sub, style: const TextStyle(fontSize: 11.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.desc,
  });

  final IconData icon;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppTokens.darkAccent, size: 24),
              const SizedBox(height: 10),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 6),
              Text(desc, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
