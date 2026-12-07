import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/domain/pronunciation_scorer.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Spoken English pronunciation exercise using [SpeechService] +
/// [PronunciationScorer] word-level feedback, typed fallback, and a zero-penalty
/// "Can't speak now — Skip" option when microphone access is unavailable.
class SpeakingExercise extends StatefulWidget {
  const SpeakingExercise({
    required this.item,
    required this.nativeLanguageCode,
    required this.enabled,
    required this.onChanged,
    this.ttsService,
    this.speechService,
    super.key,
  });

  final LessonExerciseItem item;
  final String nativeLanguageCode;
  final bool enabled;
  final ValueChanged<ExerciseSubmission?> onChanged;
  final TtsService? ttsService;
  final SpeechService? speechService;

  @override
  State<SpeakingExercise> createState() => _SpeakingExerciseState();
}

class _SpeakingExerciseState extends State<SpeakingExercise> {
  final Stopwatch _stopwatch = Stopwatch();
  bool _isListening = false;
  bool _micUnavailable = false;
  bool _showTypedFallback = false;
  bool _skipped = false;
  String _transcript = '';
  PronunciationResult? _result;
  late final TextEditingController _fallbackController;

  @override
  void initState() {
    super.initState();
    _fallbackController = TextEditingController();
    _stopwatch.start();
  }

  @override
  void dispose() {
    _fallbackController.dispose();
    _stopwatch.stop();
    super.dispose();
  }

  String get _targetText => widget.item.readString('target_text');

  double get _minSimilarity {
    final raw = widget.item.readDouble(
      'min_similarity',
      fallback: PronunciationScorer.defaultPassThreshold,
    );
    return raw <= 0 ? PronunciationScorer.defaultPassThreshold : raw;
  }

  Future<void> _toggleListening() async {
    if (!widget.enabled) {
      return;
    }
    final speech = widget.speechService;
    if (speech == null) {
      setState(() {
        _micUnavailable = true;
        _isListening = false;
      });
      return;
    }

    if (_isListening) {
      await speech.stopListening();
      if (!mounted) {
        return;
      }
      setState(() {
        _isListening = false;
      });
      return;
    }

    setState(() {
      _isListening = true;
      _micUnavailable = false;
      _skipped = false;
    });

    await speech.startListening(
      onResult: (recognized, isFinal) {
        if (!mounted) {
          return;
        }
        _applyTranscript(recognized, isFinal: isFinal);
      },
      onError: (_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _isListening = false;
          _micUnavailable = true;
        });
      },
    );
  }

  void _applyTranscript(String recognized, {required bool isFinal}) {
    final scored = PronunciationScorer.score(
      expected: _targetText,
      recognized: recognized,
      passThreshold: _minSimilarity,
    );
    setState(() {
      _transcript = recognized;
      _result = scored;
      _skipped = false;
      if (isFinal) {
        _isListening = false;
      }
    });

    if (recognized.trim().isEmpty) {
      widget.onChanged(null);
      return;
    }

    final mistakenTokens = <String>[
      for (final token in scored.tokens)
        if (!token.matched) token.expected,
    ];

    widget.onChanged(
      ExerciseSubmission(
        answerSummary: recognized.trim(),
        isCorrect: scored.passed,
        mistakenTokens: mistakenTokens,
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  void _skipWithoutPenalty() {
    if (!widget.enabled) {
      return;
    }
    setState(() {
      _isListening = false;
      _skipped = true;
    });
    widget.onChanged(
      ExerciseSubmission(
        answerSummary: 'Skipped speaking',
        isCorrect: true,
        skippedWithoutPenalty: true,
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final phonetic = widget.item.readString('phonetic');
    final translationUr = widget.item.readString('translation_ur');
    final allowSkip = widget.item.readBool(
      'allow_skip_without_heart_loss',
      fallback: true,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: widget.item,
          nativeLanguageCode: widget.nativeLanguageCode,
        ),
        const SizedBox(height: AppSpacing.md),
        ExerciseCard(
          backgroundColor: palette.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TtsAudioControls(
                    text: _targetText,
                    ttsService: widget.ttsService,
                    showSlowButton: false,
                    compact: true,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _targetText,
                          style: AppTypography.forLanguage(
                            'en',
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: palette.textStrong,
                          ),
                        ),
                        if (phonetic.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            phonetic,
                            style: textTheme.bodySmall?.copyWith(
                              color: palette.primaryDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (translationUr.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                BidiText(
                  translationUr,
                  languageCode: widget.nativeLanguageCode,
                  style: AppTypography.forLanguage(
                    widget.nativeLanguageCode,
                    fontSize: 15,
                    color: palette.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: Semantics(
            button: true,
            label: _isListening ? 'Stop speaking' : 'Tap to speak',
            child: InkWell(
              key: const Key('speaking_mic_button'),
              onTap: widget.enabled ? _toggleListening : null,
              borderRadius: AppRadii.pillAll,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 88, minHeight: 88),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isListening ? palette.error : palette.primary,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: _isListening
                            ? palette.errorDark
                            : palette.primaryDark,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                    child: Icon(
                      _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      size: 40,
                      color: palette.onAccent,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _isListening
              ? 'Listening... speak clearly in English'
              : 'Tap the microphone and read the sentence aloud',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: palette.muted),
        ),
        if (_micUnavailable) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          ExerciseCard(
            key: const Key('speaking_mic_unavailable_banner'),
            backgroundColor: palette.warningTint,
            borderColor: palette.warningDark,
            padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
            child: Text(
              'Microphone access is unavailable. You can skip safely without losing a heart or type the phrase below.',
              style: textTheme.bodySmall?.copyWith(
                color: palette.textStrong,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        if (_result != null && _transcript.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          ExerciseCard(
            key: const Key('speaking_score_card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'Match: ${(_result!.score * 100).round()}%',
                      style: textTheme.labelLarge?.copyWith(
                        color: _result!.passed
                            ? palette.successDark
                            : palette.errorDark,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _result!.passed ? 'Clear speech!' : 'Try once more',
                      style: textTheme.labelMedium?.copyWith(
                        color: _result!.passed
                            ? palette.successDark
                            : palette.errorDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final token in _result!.tokens)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: token.matched
                              ? palette.successTint
                              : palette.errorTint,
                          borderRadius: AppRadii.smAll,
                          border: Border.all(
                            color: token.matched
                                ? palette.success
                                : palette.error,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: AppSpacing.xxs,
                          ),
                          child: Text(
                            token.expected,
                            style: textTheme.labelMedium?.copyWith(
                              color: token.matched
                                  ? palette.successDark
                                  : palette.errorDark,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            TextButton.icon(
              key: const Key('speaking_type_fallback_toggle'),
              onPressed: widget.enabled
                  ? () =>
                        setState(() => _showTypedFallback = !_showTypedFallback)
                  : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppSpacing.minTapTarget,
                  AppSpacing.minTapTarget,
                ),
              ),
              icon: const Icon(Icons.keyboard_alt_outlined, size: 18),
              label: Text(_showTypedFallback ? 'Hide typing' : 'Type instead'),
            ),
            if (allowSkip)
              TextButton(
                key: const Key('speaking_skip_button'),
                onPressed: widget.enabled ? _skipWithoutPenalty : null,
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    AppSpacing.minTapTarget,
                    AppSpacing.minTapTarget,
                  ),
                ),
                child: Text(
                  _skipped
                      ? 'Skipped (no heart lost)'
                      : "Can't speak now — Skip",
                  style: textTheme.labelLarge?.copyWith(
                    color: _skipped ? palette.successDark : palette.muted,
                  ),
                ),
              ),
          ],
        ),
        if (_showTypedFallback) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          TextField(
            key: const Key('speaking_fallback_input'),
            controller: _fallbackController,
            enabled: widget.enabled,
            decoration: InputDecoration(
              hintText: 'Type the English sentence...',
              filled: true,
              fillColor: palette.surfaceElevated,
              border: OutlineInputBorder(
                borderRadius: AppRadii.mdAll,
                borderSide: BorderSide(color: palette.border, width: 2),
              ),
            ),
            onChanged: (value) => _applyTranscript(value, isFinal: true),
          ),
        ],
      ],
    );
  }
}
