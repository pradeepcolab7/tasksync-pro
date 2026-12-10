import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../app/providers.dart';
import '../../../core/config/app_config.dart';
import '../../../core/services/demo_data_service.dart';
import '../../../core/services/security_service.dart';
import '../../../core/services/settings_persistence.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_theme.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _hasPin = false;
  bool _biometricAvailable = false;
  String _appVersion = '1.0.0+1';

  @override
  void initState() {
    super.initState();
    _loadSecurityAndVersion();
  }

  Future<void> _loadSecurityAndVersion() async {
    final hasPin = await SecurityService.hasAppPin();
    final bio = await SecurityService.isBiometricAvailable();
    final info = await PackageInfo.fromPlatform().catchError(
      (_) => PackageInfo(
        appName: AppConfig.appName,
        packageName: AppConfig.packageId,
        version: '1.0.0',
        buildNumber: '1',
      ),
    );
    if (mounted) {
      setState(() {
        _hasPin = hasPin;
        _biometricAvailable = bio;
        _appVersion = '${info.version}+${info.buildNumber}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeChoice = ref.watch(themeChoiceProvider);
    final locale = ref.watch(localeProvider);
    final fontScale = ref.watch(fontScaleProvider);
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Settings & Personalization',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Theme Mode',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                SegmentedButton<AppThemeChoice>(
                  segments: const [
                    ButtonSegment(
                        value: AppThemeChoice.light, label: Text('Light')),
                    ButtonSegment(
                        value: AppThemeChoice.dark, label: Text('Dark')),
                    ButtonSegment(
                        value: AppThemeChoice.amoled, label: Text('AMOLED')),
                    ButtonSegment(
                        value: AppThemeChoice.system, label: Text('System')),
                  ],
                  selected: {themeChoice},
                  onSelectionChanged: (s) async {
                    ref.read(themeChoiceProvider.notifier).state = s.first;
                    await SettingsPersistence.saveThemeChoice(s.first);
                  },
                ),
                const SizedBox(height: 16),
                const Text('Accent Color',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: [
                    AppTokens.darkAccent,
                    AppTokens.primaryIndigo,
                    AppTheme.tealAccent,
                    const Color(0xFF0F4C81),
                    Colors.deepOrange,
                    const Color(0xFF059669),
                  ]
                      .map((c) => InkWell(
                            onTap: () async {
                              ref.read(accentColorProvider.notifier).state = c;
                              await SettingsPersistence.saveAccentColor(c);
                            },
                            child: CircleAvatar(
                              backgroundColor: c,
                              radius: 16,
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 16),
                Text('Font Scale: ${fontScale.toStringAsFixed(2)}x'),
                Slider(
                  min: 0.85,
                  max: 1.35,
                  divisions: 10,
                  value: fontScale,
                  onChanged: (v) async {
                    ref.read(fontScaleProvider.notifier).state = v;
                    await SettingsPersistence.saveFontScale(v);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.language),
            title: const Text('Application Language'),
            subtitle: Text(
                locale.languageCode == 'hi' ? 'हिन्दी (Hindi)' : 'English'),
            trailing: DropdownButton<String>(
              value: locale.languageCode,
              items: const [
                DropdownMenuItem(value: 'en', child: Text('English')),
                DropdownMenuItem(value: 'hi', child: Text('हिन्दी (Hindi)')),
              ],
              onChanged: (code) async {
                if (code != null) {
                  final next = Locale(code);
                  ref.read(localeProvider.notifier).state = next;
                  await SettingsPersistence.saveLocale(next);
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.fingerprint),
                title: const Text('Biometric Authentication'),
                subtitle: Text(_biometricAvailable
                    ? 'Device biometrics supported'
                    : 'Not available on this device/browser'),
                trailing: OutlinedButton(
                  onPressed: _biometricAvailable
                      ? () async {
                          final ok =
                              await SecurityService.authenticateBiometric();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text(ok
                                    ? 'Biometric verified'
                                    : 'Biometric verification cancelled')));
                          }
                        }
                      : null,
                  child: const Text('Test'),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.pin),
                title: const Text('Application PIN Lock'),
                subtitle: Text(_hasPin
                    ? 'Salted SHA-256 PIN configured in secure storage'
                    : 'No PIN configured'),
                trailing: TextButton(
                  onPressed: () async {
                    if (_hasPin) {
                      await SecurityService.clearAppPin();
                    } else {
                      await SecurityService.setAppPin('2580');
                    }
                    await _loadSecurityAndVersion();
                  },
                  child: Text(_hasPin ? 'Clear PIN' : 'Set Demo PIN'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.dataset_outlined),
                title: const Text('Demonstration Data'),
                subtitle: const Text(
                    'Load or remove clearly labeled [DEMO] tasks, manuscripts & subjects'),
                trailing: Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        await DemoDataService.seedDemoData(
                          db: db,
                          userId: userId,
                          workspaceId: wsId,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Demo data loaded')),
                          );
                        }
                      },
                      child: const Text('Load'),
                    ),
                    TextButton(
                      onPressed: () async {
                        await DemoDataService.removeDemoData(
                          db: db,
                          userId: userId,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Demo data removed')),
                          );
                        }
                      },
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.system_update),
                title: const Text('Android APK Update Checker'),
                subtitle: Text('Current version: $_appVersion'),
                trailing: FilledButton(
                  onPressed: () => _checkForUpdates(context),
                  child: const Text('Check'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    final client = SupabaseService.clientOrNull;
    if (client == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Configure SUPABASE_URL to check signed APK releases from app-update-check.'),
        ),
      );
      return;
    }
    final res = await client.functions.invoke('app-update-check');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update check response: ${res.data}')),
      );
    }
  }
}
