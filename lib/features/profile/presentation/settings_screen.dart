import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/notifications/reminder_service.dart';
import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:fluento/features/profile/presentation/share_and_backup_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

/// Full application settings: languages, audio/haptics/TTS, theme, reduce
/// motion, daily reminders, backups, content packs, developer logs, licenses,
/// and data reset.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);
  List<ContentPackInstalled> _installedPacks = const <ContentPackInstalled>[];
  String _appVersion = '0.1.0';

  @override
  void initState() {
    super.initState();
    unawaited(_loadSettingsAndMeta());
  }

  Future<void> _loadSettingsAndMeta() async {
    final profileDao = ref.read(profileDaoProvider);
    final settings = await profileDao.getAllSettings();
    final packs = await ref
        .read(appDatabaseProvider)
        .select(ref.read(appDatabaseProvider).contentPacksInstalled)
        .get();

    var versionStr = '0.1.0';
    try {
      final info = await PackageInfo.fromPlatform();
      versionStr = '${info.version}+${info.buildNumber}';
    } on Object {
      versionStr = '0.1.0';
    }

    final sound = settings['sound_enabled'];
    final haptics = settings['haptics_enabled'];
    final ttsRate = double.tryParse(settings['tts_rate'] ?? '');
    final edgeTts = settings['edge_tts_enabled'];
    final ttsVoiceId = settings['tts_voice_id'];
    if (sound != null) {
      ref.read(soundEnabledProvider.notifier).state = sound != 'false';
    }
    if (haptics != null) {
      ref.read(hapticsEnabledProvider.notifier).state = haptics != 'false';
    }
    if (ttsRate != null) {
      ref.read(ttsRateProvider.notifier).state = ttsRate.clamp(0.25, 1.0);
    }
    if (edgeTts != null) {
      ref.read(edgeTtsEnabledProvider.notifier).state = edgeTts != 'false';
    }
    if (ttsVoiceId != null && ttsVoiceId.isNotEmpty) {
      ref.read(ttsVoiceIdProvider.notifier).state = ttsVoiceId;
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _reminderEnabled = settings['reminder_enabled'] == 'true';
      final h = int.tryParse(settings['reminder_hour'] ?? '') ?? 20;
      final m = int.tryParse(settings['reminder_minute'] ?? '') ?? 0;
      _reminderTime = TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
      _installedPacks = packs;
      _appVersion = versionStr;
    });
  }

  Future<void> _toggleReminder(bool enabled) async {
    final profileDao = ref.read(profileDaoProvider);
    final reminder = ref.read(reminderServiceProvider);
    setState(() => _reminderEnabled = enabled);
    await profileDao.setSetting('reminder_enabled', enabled.toString());
    if (enabled) {
      await profileDao.setSetting(
        'reminder_hour',
        _reminderTime.hour.toString(),
      );
      await profileDao.setSetting(
        'reminder_minute',
        _reminderTime.minute.toString(),
      );
      await reminder.scheduleDailyReminder(
        hour: _reminderTime.hour,
        minute: _reminderTime.minute,
      );
    } else {
      await reminder.cancelDailyReminder();
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _reminderTime = picked);
    final profileDao = ref.read(profileDaoProvider);
    await profileDao.setSetting('reminder_hour', picked.hour.toString());
    await profileDao.setSetting('reminder_minute', picked.minute.toString());
    if (_reminderEnabled) {
      await ref
          .read(reminderServiceProvider)
          .scheduleDailyReminder(hour: picked.hour, minute: picked.minute);
    }
  }

  Future<void> _confirmResetAllProgress() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset All Progress?'),
        content: const Text(
          'This erases all local learner profiles, XP, streaks, SRS cards, '
          'and settings from this device. Bundled lessons remain intact.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm_reset_progress_button'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Reset Everything',
              style: TextStyle(color: context.fluentoPalette.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await ref.read(backupServiceProvider).resetAllUserData();
    ref.read(activeProfileIdProvider.notifier).state = null;
    if (!mounted) {
      return;
    }
    context.go(AppRoutes.onboarding);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(activeProfileProvider).valueOrNull;
    final themeMode = ref.watch(themeModeProvider);
    final reduceMotion = ref.watch(reduceMotionProvider);
    final soundEnabled = ref.watch(soundEnabledProvider);
    final hapticsEnabled = ref.watch(hapticsEnabledProvider);
    final ttsRate = ref.watch(ttsRateProvider);
    final actions = ref.read(profileActionsProvider);
    final profileDao = ref.read(profileDaoProvider);

    final nativeLang = SupportedLanguage.fromCode(
      profile?.nativeLanguage ?? 'ur',
    );

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          const _SectionTitle('Languages & Goal'),
          ExerciseCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (profile != null) ...<Widget>[
                  DropdownButtonFormField<String>(
                    key: const Key('settings_native_lang_dropdown'),
                    initialValue: nativeLang.code,
                    decoration: const InputDecoration(
                      labelText: 'Native Instruction Language',
                      border: OutlineInputBorder(),
                    ),
                    items: <DropdownMenuItem<String>>[
                      for (final lang in SupportedLanguage.nativeLanguages)
                        DropdownMenuItem<String>(
                          value: lang.code,
                          child: Text(
                            '${lang.flagEmoji} ${lang.englishName} (${lang.nativeName})',
                          ),
                        ),
                    ],
                    onChanged: (code) {
                      if (code != null) {
                        unawaited(
                          actions.updateLanguages(
                            profile.id,
                            nativeLanguage: code,
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text('App UI in ${nativeLang.nativeName}'),
                    subtitle: Text(
                      nativeLang.isRtl
                          ? 'Mirrors entire app to RTL layout'
                          : 'Displays UI labels in ${nativeLang.englishName}',
                    ),
                    value: profile.uiLanguage == nativeLang.code,
                    onChanged: (useNative) {
                      unawaited(
                        actions.updateLanguages(
                          profile.id,
                          uiLanguage: useNative ? nativeLang.code : 'en',
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Daily XP Goal (${profile.dailyGoalXp} XP)',
                    style: textTheme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SegmentedButton<int>(
                    segments: const <ButtonSegment<int>>[
                      ButtonSegment<int>(value: 10, label: Text('10')),
                      ButtonSegment<int>(value: 20, label: Text('20')),
                      ButtonSegment<int>(value: 30, label: Text('30')),
                      ButtonSegment<int>(value: 50, label: Text('50')),
                    ],
                    selected: <int>{profile.dailyGoalXp},
                    onSelectionChanged: (sel) {
                      if (sel.isNotEmpty) {
                        unawaited(
                          actions.updateDailyGoal(profile.id, sel.first),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const _SectionTitle('Audio, Speech & Accessibility'),
          ExerciseCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sound Effects (SFX)'),
                  value: soundEnabled,
                  onChanged: (v) {
                    ref.read(soundEnabledProvider.notifier).state = v;
                    unawaited(profileDao.setSetting('sound_enabled', '$v'));
                  },
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Haptic Feedback'),
                  value: hapticsEnabled,
                  onChanged: (v) {
                    ref.read(hapticsEnabledProvider.notifier).state = v;
                    unawaited(profileDao.setSetting('haptics_enabled', '$v'));
                  },
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reduce Motion'),
                  value: reduceMotion,
                  onChanged: (v) => unawaited(actions.setReduceMotion(v)),
                ),
                SwitchListTile.adaptive(
                  key: const Key('settings_neural_tts_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Natural Neural Voice (Edge / Cloud)'),
                  subtitle: const Text(
                    'Caches crystal-clear MP3 voices offline with automatic '
                    'device fallback.',
                  ),
                  value: ref.watch(edgeTtsEnabledProvider),
                  onChanged: (v) {
                    ref.read(edgeTtsEnabledProvider.notifier).state = v;
                    unawaited(profileDao.setSetting('edge_tts_enabled', '$v'));
                  },
                ),
                if (ref.watch(edgeTtsEnabledProvider)) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  DropdownButtonFormField<String>(
                    key: const Key('settings_tts_voice_dropdown'),
                    initialValue: FluentoTtsVoice.fromVoiceId(
                      ref.watch(ttsVoiceIdProvider),
                    ).voiceId,
                    decoration: const InputDecoration(
                      labelText: 'English Neural Voice',
                      border: OutlineInputBorder(),
                    ),
                    items: <DropdownMenuItem<String>>[
                      for (final voice in FluentoTtsVoice.values)
                        DropdownMenuItem<String>(
                          value: voice.voiceId,
                          child: Text(voice.label),
                        ),
                    ],
                    onChanged: (voiceId) {
                      if (voiceId != null) {
                        ref.read(ttsVoiceIdProvider.notifier).state = voiceId;
                        unawaited(
                          profileDao.setSetting('tts_voice_id', voiceId),
                        );
                      }
                    },
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    Text(
                      'TTS Speech Speed (${ttsRate.toStringAsFixed(2)}x)',
                      style: textTheme.labelLarge,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => unawaited(
                        ref
                            .read(ttsServiceProvider)
                            .speak('Hello! Let us practice English together.'),
                      ),
                      icon: const Icon(Icons.volume_up_rounded, size: 18),
                      label: const Text('Test'),
                    ),
                  ],
                ),
                Slider(
                  value: ttsRate,
                  min: 0.25,
                  divisions: 6,
                  onChanged: (v) {
                    ref.read(ttsRateProvider.notifier).state = v;
                    unawaited(profileDao.setSetting('tts_rate', '$v'));
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                Text('Theme', style: textTheme.labelLarge),
                const SizedBox(height: AppSpacing.xs),
                SegmentedButton<ThemeMode>(
                  segments: const <ButtonSegment<ThemeMode>>[
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.system,
                      label: Text('System'),
                    ),
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.light,
                      label: Text('Light'),
                    ),
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.dark,
                      label: Text('Dark'),
                    ),
                  ],
                  selected: <ThemeMode>{themeMode},
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) {
                      unawaited(actions.setThemeMode(sel.first));
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const _SectionTitle('Daily Reminders'),
          ExerciseCard(
            child: Column(
              children: <Widget>[
                SwitchListTile.adaptive(
                  key: const Key('settings_reminder_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Daily Streak Reminder'),
                  subtitle: Text(
                    _reminderEnabled
                        ? 'Scheduled daily at ${_reminderTime.format(context)}'
                        : 'Off — keep your streak on your own schedule',
                  ),
                  value: _reminderEnabled,
                  onChanged: (v) => unawaited(_toggleReminder(v)),
                ),
                if (_reminderEnabled)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.schedule_rounded,
                      color: palette.primary,
                    ),
                    title: const Text('Reminder Time'),
                    trailing: Text(
                      _reminderTime.format(context),
                      style: textTheme.labelLarge?.copyWith(
                        color: palette.primaryDark,
                      ),
                    ),
                    onTap: () => unawaited(_pickReminderTime()),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const _SectionTitle('Backup, Export & QR Transfer'),
          ExerciseCard(
            child: Column(
              children: <Widget>[
                ListTile(
                  key: const Key('settings_export_json_tile'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.upload_file_rounded,
                    color: palette.primary,
                  ),
                  title: const Text('Export JSON Backup'),
                  subtitle: const Text('Includes profiles, progress & SRS'),
                  onTap: () => unawaited(
                    BackupActionsHelper.exportJsonBackup(
                      context,
                      ref.read(backupServiceProvider),
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('settings_import_json_tile'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.download_rounded, color: palette.success),
                  title: const Text('Import JSON Backup'),
                  subtitle: const Text('Restore progress from a .json file'),
                  onTap: () => unawaited(
                    BackupActionsHelper.importJsonBackupFile(
                      context,
                      ref.read(backupServiceProvider),
                    ),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.storage_rounded,
                    color: palette.purpleDark,
                  ),
                  title: const Text('Export Raw SQLite Database'),
                  onTap: () => unawaited(
                    BackupActionsHelper.exportSqliteBackup(context),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.qr_code_2_rounded,
                    color: palette.primary,
                  ),
                  title: const Text('QR Progress Transfer'),
                  onTap: () => context.push(AppRoutes.qrTransfer),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const _SectionTitle('Content Packs & Developer'),
          ExerciseCard(
            child: Column(
              children: <Widget>[
                for (final pack in _installedPacks)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.inventory_2_rounded,
                      color: palette.success,
                    ),
                    title: Text('${pack.packId} (v${pack.version})'),
                    subtitle: Text(
                      'Schema v${pack.schemaVersion} • Hash ${pack.contentHash.substring(0, 12)}...',
                    ),
                  ),
                ListTile(
                  key: const Key('settings_developer_logs_tile'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.terminal_rounded,
                    color: palette.textStrong,
                  ),
                  title: const Text('Developer Rolling Log'),
                  subtitle: const Text('View or share local diagnostics'),
                  onTap: () => unawaited(
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DeveloperLogScreen(),
                      ),
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('settings_gallery_tile'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.palette_outlined, color: palette.primary),
                  title: const Text('Design System Gallery'),
                  onTap: () => context.push(AppRoutes.gallery),
                ),
                ListTile(
                  key: const Key('settings_licenses_tile'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.gavel_rounded, color: palette.muted),
                  title: const Text('Licenses & Credits'),
                  subtitle: Text('Fluento v$_appVersion • 100% Open Source'),
                  onTap: () => unawaited(
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            LicensesAndCreditsScreen(appVersion: _appVersion),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ChunkyButton(
            key: const Key('settings_reset_progress_button'),
            label: 'RESET ALL PROGRESS',
            variant: ChunkyButtonVariant.danger,
            icon: Icons.delete_forever_rounded,
            onPressed: () => unawaited(_confirmResetAllProgress()),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: context.fluentoPalette.textStrong,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// View, copy, share, and clear the local redacted rolling log file.
class DeveloperLogScreen extends ConsumerStatefulWidget {
  const DeveloperLogScreen({super.key});

  @override
  ConsumerState<DeveloperLogScreen> createState() => _DeveloperLogScreenState();
}

class _DeveloperLogScreenState extends ConsumerState<DeveloperLogScreen> {
  String _logs = '';

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final text = await ref.read(appLoggerProvider).readAll();
    if (!mounted) {
      return;
    }
    setState(() => _logs = text);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Developer Rolling Log'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Share log',
            onPressed: _logs.isEmpty
                ? null
                : () => SharePlus.instance.share(ShareParams(text: _logs)),
            icon: const Icon(Icons.share_rounded),
          ),
          IconButton(
            tooltip: 'Copy log',
            onPressed: _logs.isEmpty
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: _logs));
                    if (context.mounted) {
                      FluentoToast.show(context, message: 'Logs copied');
                    }
                  },
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            tooltip: 'Clear log',
            onPressed: () async {
              await ref.read(appLoggerProvider).clear();
              await _refresh();
            },
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        child: SelectableText(
          _logs.isEmpty ? 'No log entries recorded yet.' : _logs,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }
}

/// Attributions, open-source dataset credits, and Flutter license viewer.
class LicensesAndCreditsScreen extends StatelessWidget {
  const LicensesAndCreditsScreen({required this.appVersion, super.key});

  final String appVersion;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    const credits = <(String, String)>[
      ('Nunito & Noto Nastaliq Urdu', 'SIL Open Font License 1.1'),
      ('Tatoeba Sentences', 'CC BY 2.0 FR'),
      ('Free Dictionary API / Wiktionary (Kaikki)', 'CC BY-SA 3.0'),
      ('Datamuse & WordFreq', 'Public / Apache-2.0'),
      ('OpenMoji / Twemoji Icons', 'CC BY-SA 4.0 / CC BY 4.0'),
      ('Bolt Mascot & Synthesized SFX', 'Original Fluento Assets (MIT / CC0)'),
    ];

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Licenses & Credits')),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          ExerciseCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Fluento v$appVersion', style: textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  '100% offline-first, zero-tracking English learning app for '
                  'Urdu, Hindi, Arabic, Pashto & Bengali speakers.',
                  style: textTheme.bodyMedium?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final (name, license) in credits) ...<Widget>[
            ExerciseCard(
              padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(name, style: textTheme.labelLarge),
                  Text(
                    license,
                    style: textTheme.bodySmall?.copyWith(color: palette.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          const SizedBox(height: AppSpacing.md),
          ChunkyButton(
            label: 'VIEW PACKAGE LICENSES',
            variant: ChunkyButtonVariant.secondary,
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Fluento',
              applicationVersion: appVersion,
            ),
          ),
        ],
      ),
    );
  }
}
