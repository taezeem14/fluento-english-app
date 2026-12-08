import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/backup_service.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:fluento/features/stats/presentation/stats_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

/// Compact progress payload encoded into a scannable QR code for offline
/// peer-to-peer progress sharing and lightweight restore.
class QrProgressPayload {
  const QrProgressPayload({
    required this.name,
    required this.cefr,
    required this.nativeLanguage,
    required this.totalXp,
    required this.streakDays,
    required this.wordsLearned,
    required this.lessonsCompleted,
  });

  final String name;
  final String cefr;
  final String nativeLanguage;
  final int totalXp;
  final int streakDays;
  final int wordsLearned;
  final int lessonsCompleted;

  String toJsonString() => jsonEncode(<String, Object?>{
    'app': 'fluento',
    'v': 1,
    'name': name,
    'cefr': cefr,
    'lang': nativeLanguage,
    'xp': totalXp,
    'streak': streakDays,
    'words': wordsLearned,
    'lessons': lessonsCompleted,
  });

  static QrProgressPayload? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw.trim());
      if (decoded is! Map<String, Object?>) {
        return null;
      }
      if (decoded['app'] != 'fluento') {
        return null;
      }
      int readInt(String k) {
        final v = decoded[k];
        if (v is int) {
          return v;
        }
        if (v is num) {
          return v.toInt();
        }
        return 0;
      }

      return QrProgressPayload(
        name: (decoded['name'] ?? 'Learner').toString(),
        cefr: (decoded['cefr'] ?? 'A1').toString(),
        nativeLanguage: (decoded['lang'] ?? 'ur').toString(),
        totalXp: readInt('xp'),
        streakDays: readInt('streak'),
        wordsLearned: readInt('words'),
        lessonsCompleted: readInt('lessons'),
      );
    } on Object {
      return null;
    }
  }
}

/// Captures a high-DPI PNG progress card via [RepaintBoundary] and shares it
/// using `share_plus`, plus offers quick JSON/SQLite backup export.
class ShareProgressScreen extends ConsumerStatefulWidget {
  const ShareProgressScreen({super.key});

  @override
  ConsumerState<ShareProgressScreen> createState() =>
      _ShareProgressScreenState();
}

class _ShareProgressScreenState extends ConsumerState<ShareProgressScreen> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  bool _isSharing = false;

  Future<void> _shareProgressCardPng(String learnerName) async {
    if (_isSharing) {
      return;
    }
    setState(() => _isSharing = true);
    try {
      final boundary =
          _cardBoundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        return;
      }
      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        return;
      }
      final bytes = byteData.buffer.asUint8List();

      if (kIsWeb) {
        await SharePlus.instance.share(
          ShareParams(
            text: 'Learning English offline with Fluento ($learnerName)!',
          ),
        );
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final outFile = File(p.join(tempDir.path, 'fluento_progress_card.png'));
      await outFile.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(outFile.path, mimeType: 'image/png')],
          text: 'My Fluento English learning progress!',
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        FluentoToast.show(
          context,
          message: 'Could not share card on this platform: $error',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final profile = ref.watch(activeProfileProvider).valueOrNull;
    final stats =
        ref.watch(learnerStatsProvider).valueOrNull ??
        const StatsSnapshot.empty();
    final outfit = ref.watch(equippedMascotOutfitProvider);
    final name = profile?.name ?? 'Learner';
    final cefr = profile?.levelCefr ?? 'A1';

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Share Progress Card')),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          RepaintBoundary(
            key: _cardBoundaryKey,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[AppColors.primary, AppColors.primaryDark],
                ),
                borderRadius: AppRadii.xlAll,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.primaryDark.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        MascotView(
                          mood: MascotMood.celebrating,
                          outfit: outfit,
                          size: 84,
                          animate: false,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'FLUENTO',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                      letterSpacing: 1.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              Text(
                                name,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: AppRadii.pillAll,
                                ),
                                child: Padding(
                                  padding:
                                      const EdgeInsetsDirectional.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: 4,
                                      ),
                                  child: Text(
                                    'CEFR $cefr • Level ${stats.level}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: <Widget>[
                        _ShareStatBadge(
                          label: 'Streak',
                          value: '${stats.currentStreak}d',
                        ),
                        _ShareStatBadge(
                          label: 'Total XP',
                          value: '${stats.totalXp}',
                        ),
                        _ShareStatBadge(
                          label: 'Words',
                          value: '${stats.wordsLearned}',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    BidiText(
                      'انگریزی سیکھیں، مکمل طور پر آف لائن',
                      languageCode: 'ur',
                      textAlign: TextAlign.center,
                      style: AppTypography.forLanguage(
                        'ur',
                        fontSize: 15,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ChunkyButton(
            key: const Key('share_progress_card_button'),
            label: _isSharing ? 'PREPARING IMAGE...' : 'SHARE PROGRESS IMAGE',
            icon: Icons.share_rounded,
            isLoading: _isSharing,
            onPressed: _isSharing ? null : () => _shareProgressCardPng(name),
          ),
        ],
      ),
    );
  }
}

class _ShareStatBadge extends StatelessWidget {
  const _ShareStatBadge({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }
}

/// Offline QR progress export and import screen (`qr_flutter` + `mobile_scanner`
/// with manual JSON paste fallback for desktop/web/tests).
class QrProgressScreen extends ConsumerStatefulWidget {
  const QrProgressScreen({super.key});

  @override
  ConsumerState<QrProgressScreen> createState() => _QrProgressScreenState();
}

class _QrProgressScreenState extends ConsumerState<QrProgressScreen> {
  int _tabIndex = 0;
  final TextEditingController _pasteController = TextEditingController();
  bool _scannerActive = false;

  @override
  void dispose() {
    _pasteController.dispose();
    super.dispose();
  }

  Future<void> _importQrText(String raw) async {
    final parsed = QrProgressPayload.tryParse(raw);
    if (parsed == null) {
      FluentoToast.show(
        context,
        message: 'Invalid Fluento QR progress code.',
        isError: true,
      );
      return;
    }

    final actions = ref.read(profileActionsProvider);
    final profile = await actions.createProfile(
      name: parsed.name,
      nativeLanguage: parsed.nativeLanguage,
      levelCefr: parsed.cefr,
      onboardingComplete: true,
    );
    await actions.updateCefrAndUnlockUnits(profile.id, cefrCode: parsed.cefr);

    if (parsed.totalXp > 0) {
      await ref
          .read(gamificationDaoProvider)
          .addXpEvent(
            XpEventsCompanion.insert(
              profileId: profile.id,
              source: 'qr_import',
              amount: parsed.totalXp,
              localDate: '2026-12-08',
            ),
          );
    }

    if (!mounted) {
      return;
    }
    FluentoToast.show(
      context,
      message:
          'Imported ${parsed.name} (${parsed.cefr}, ${parsed.totalXp} XP)!',
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final profile = ref.watch(activeProfileProvider).valueOrNull;
    final stats =
        ref.watch(learnerStatsProvider).valueOrNull ??
        const StatsSnapshot.empty();

    final qrPayload = QrProgressPayload(
      name: profile?.name ?? 'Learner',
      cefr: profile?.levelCefr ?? 'A1',
      nativeLanguage: profile?.nativeLanguage ?? 'ur',
      totalXp: stats.totalXp,
      streakDays: stats.currentStreak,
      wordsLearned: stats.wordsLearned,
      lessonsCompleted: stats.lessonsCompleted,
    );
    final qrString = qrPayload.toJsonString();

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('QR Progress Transfer')),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          SegmentedButton<int>(
            segments: const <ButtonSegment<int>>[
              ButtonSegment<int>(
                value: 0,
                icon: Icon(Icons.qr_code_2_rounded),
                label: Text('Export QR'),
              ),
              ButtonSegment<int>(
                value: 1,
                icon: Icon(Icons.qr_code_scanner_rounded),
                label: Text('Import QR'),
              ),
            ],
            selected: <int>{_tabIndex},
            onSelectionChanged: (sel) {
              if (sel.isNotEmpty) {
                setState(() => _tabIndex = sel.first);
              }
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_tabIndex == 0) ...<Widget>[
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppRadii.lgAll,
                  border: Border.all(color: palette.border, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: QrImageView(
                    key: const Key('qr_export_image'),
                    data: qrString,
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              "Scan this code on another phone to copy ${qrPayload.name}'s "
              '${qrPayload.cefr} rank and ${qrPayload.totalXp} XP offline.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: palette.muted),
            ),
            const SizedBox(height: AppSpacing.md),
            ChunkyButton(
              label: 'COPY QR PAYLOAD',
              variant: ChunkyButtonVariant.secondary,
              icon: Icons.copy_rounded,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: qrString));
                if (context.mounted) {
                  FluentoToast.show(context, message: 'QR payload copied!');
                }
              },
            ),
          ] else ...<Widget>[
            if (_scannerActive)
              SizedBox(
                height: 240,
                child: ClipRRect(
                  borderRadius: AppRadii.lgAll,
                  child: MobileScanner(
                    onDetect: (capture) {
                      final code = capture.barcodes.firstOrNull?.rawValue;
                      if (code != null && code.isNotEmpty) {
                        setState(() => _scannerActive = false);
                        unawaited(_importQrText(code));
                      }
                    },
                  ),
                ),
              )
            else
              ChunkyButton(
                label: 'OPEN CAMERA QR SCANNER',
                icon: Icons.camera_alt_rounded,
                onPressed: () => setState(() => _scannerActive = true),
              ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('qr_import_paste_field'),
              controller: _pasteController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Or paste Fluento QR JSON payload',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ChunkyButton(
              key: const Key('qr_import_confirm_button'),
              label: 'IMPORT PROGRESS',
              variant: ChunkyButtonVariant.success,
              onPressed: () => unawaited(_importQrText(_pasteController.text)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Helper encapsulating JSON & SQLite backup export/import actions.
class BackupActionsHelper {
  static Future<void> exportJsonBackup(
    BuildContext context,
    BackupService backup,
  ) async {
    final json = await backup.exportJson();
    if (kIsWeb) {
      await Clipboard.setData(ClipboardData(text: json));
      if (context.mounted) {
        FluentoToast.show(context, message: 'JSON backup copied to clipboard.');
      }
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'fluento_backup_v1.json'));
    await file.writeAsString(json, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'application/json')],
        text: 'Fluento Offline Backup (JSON)',
      ),
    );
  }

  static Future<void> exportSqliteBackup(BuildContext context) async {
    if (kIsWeb) {
      if (context.mounted) {
        FluentoToast.show(context, message: 'Use JSON backup on web builds.');
      }
      return;
    }
    final docsDir = await getApplicationDocumentsDirectory();
    final dbFile = File(p.join(docsDir.path, 'fluento.sqlite'));
    if (!dbFile.existsSync()) {
      if (context.mounted) {
        FluentoToast.show(
          context,
          message: 'Database file not initialized yet.',
          isError: true,
        );
      }
      return;
    }
    final tempDir = await getTemporaryDirectory();
    final copy = File(p.join(tempDir.path, 'fluento_backup.sqlite'));
    await dbFile.copy(copy.path);
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(copy.path)],
        text: 'Fluento SQLite Database Backup',
      ),
    );
  }

  static Future<void> importJsonBackupFile(
    BuildContext context,
    BackupService backup,
  ) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) {
      return;
    }
    final picked = result.files.first;
    final String rawJson;
    if (picked.bytes != null) {
      rawJson = utf8.decode(picked.bytes!);
    } else if (picked.path != null) {
      rawJson = await File(picked.path!).readAsString();
    } else {
      return;
    }
    final summary = await backup.importJson(rawJson);
    if (context.mounted) {
      FluentoToast.show(
        context,
        message:
            'Restored ${summary.profilesRestored} profile(s), '
            '${summary.lessonProgressRestored} lessons & '
            '${summary.srsCardsRestored} SRS cards!',
      );
    }
  }
}
