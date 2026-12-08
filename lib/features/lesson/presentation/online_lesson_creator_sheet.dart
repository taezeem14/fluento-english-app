import 'dart:async';

import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/data/hybrid_lesson_generator.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Opens the modal bottom sheet for fetching live API-powered lessons in the
/// learner's selected language and saving them permanently offline in SQLite.
Future<void> showOnlineLessonCreatorSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const OnlineLessonCreatorSheet(),
  );
}

/// Interactive bottom sheet allowing learners to pick or type any topic, fetch
/// live vocabulary + translations for their selected language, store the
/// lesson permanently offline, and launch it right away.
class OnlineLessonCreatorSheet extends ConsumerStatefulWidget {
  const OnlineLessonCreatorSheet({super.key});

  @override
  ConsumerState<OnlineLessonCreatorSheet> createState() =>
      _OnlineLessonCreatorSheetState();
}

class _OnlineLessonCreatorSheetState
    extends ConsumerState<OnlineLessonCreatorSheet> {
  late final TextEditingController _topicController;
  String _selectedCefr = 'A2';
  bool _isGenerating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _topicController = TextEditingController();
  }

  @override
  void dispose() {
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final profile = ref.read(activeProfileProvider).valueOrNull;
    final profileId = profile?.id;
    if (profileId == null || _isGenerating) {
      return;
    }

    final nativeLang = ref.read(effectiveNativeLanguageProvider);
    final topic = _topicController.text.trim();
    if (topic.isEmpty) {
      setState(() => _errorMessage = 'Pick or type a topic to generate.');
      return;
    }

    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    final result = await ref
        .read(hybridLessonGeneratorProvider)
        .generateAndStoreLesson(
          profileId: profileId,
          topic: topic,
          nativeLanguageCode: nativeLang,
          cefr: _selectedCefr,
        );

    if (!mounted) {
      return;
    }

    result.when(
      success: (summary) {
        setState(() => _isGenerating = false);
        Navigator.of(context).pop();
        FluentoToast.show(
          context,
          message:
              'Saved "${summary.topicTitle}" (${summary.exerciseCount} exercises) offline!',
        );
        unawaited(context.push(AppRoutes.lesson(summary.lessonId)));
      },
      err: (failure) {
        setState(() {
          _isGenerating = false;
          _errorMessage = failure.message;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final nativeLangCode = ref.watch(effectiveNativeLanguageProvider);
    final nativeLang = SupportedLanguage.fromCode(
      nativeLangCode == 'en' ? 'ur' : nativeLangCode,
    );
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.purple.withValues(alpha: 0.16),
                        borderRadius: AppRadii.mdAll,
                      ),
                      child: Icon(
                        Icons.cloud_download_rounded,
                        color: palette.purpleDark,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Create Online Topic Lesson',
                            style: textTheme.headlineMedium,
                          ),
                          Text(
                            '${nativeLang.flagEmoji} ${nativeLang.englishName} (${nativeLang.nativeName}) -> English • Saved Offline',
                            style: textTheme.bodySmall?.copyWith(
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isGenerating
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('online_lesson_topic_field'),
                  controller: _topicController,
                  enabled: !_isGenerating,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => unawaited(_submit()),
                  decoration: const InputDecoration(
                    labelText:
                        'Any topic (e.g. Cricket, Job Interview, Clinic)',
                    hintText: 'Type in English or your selected language...',
                    prefixIcon: Icon(Icons.auto_awesome_rounded),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final preset in onlineLessonTopicPresets)
                      ActionChip(
                        key: Key('online_topic_chip_${preset.id}'),
                        label: Text('${preset.iconEmoji} ${preset.label}'),
                        onPressed: _isGenerating
                            ? null
                            : () {
                                setState(() {
                                  _topicController.text = preset.label;
                                  _selectedCefr = preset.cefr;
                                  _errorMessage = null;
                                });
                              },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Difficulty Level (CEFR)', style: textTheme.labelLarge),
                const SizedBox(height: AppSpacing.xs),
                SegmentedButton<String>(
                  segments: const <ButtonSegment<String>>[
                    ButtonSegment<String>(value: 'A1', label: Text('A1')),
                    ButtonSegment<String>(value: 'A2', label: Text('A2')),
                    ButtonSegment<String>(value: 'B1', label: Text('B1')),
                    ButtonSegment<String>(value: 'B2', label: Text('B2')),
                  ],
                  selected: <String>{_selectedCefr},
                  onSelectionChanged: _isGenerating
                      ? null
                      : (sel) {
                          if (sel.isNotEmpty) {
                            setState(() => _selectedCefr = sel.first);
                          }
                        },
                ),
                if (_errorMessage != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  ExerciseCard(
                    backgroundColor: palette.errorTint,
                    borderColor: palette.error,
                    padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
                    child: Text(
                      _errorMessage!,
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.errorDark,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                ChunkyButton(
                  key: const Key('online_lesson_generate_button'),
                  label: _isGenerating
                      ? 'FETCHING & SAVING OFFLINE...'
                      : 'GENERATE & SAVE LESSON',
                  icon: Icons.bolt_rounded,
                  isLoading: _isGenerating,
                  onPressed: _isGenerating ? null : () => unawaited(_submit()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
