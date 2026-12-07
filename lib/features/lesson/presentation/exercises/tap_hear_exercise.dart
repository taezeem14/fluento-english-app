import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Audio recognition exercise with normal & slow TTS playback and 4
/// comprehension tiles.
class TapHearExercise extends StatefulWidget {
  const TapHearExercise({
    required this.item,
    required this.nativeLanguageCode,
    required this.enabled,
    required this.onChanged,
    this.ttsService,
    super.key,
  });

  final LessonExerciseItem item;
  final String nativeLanguageCode;
  final bool enabled;
  final ValueChanged<ExerciseSubmission?> onChanged;
  final TtsService? ttsService;

  @override
  State<TapHearExercise> createState() => _TapHearExerciseState();
}

class _TapHearExerciseState extends State<TapHearExercise> {
  final Stopwatch _stopwatch = Stopwatch();
  late final List<Map<String, Object?>> _options;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _options = deterministicShuffle(
      widget.item.readMapList('options'),
      widget.item.id,
    );
    _stopwatch.start();
  }

  @override
  void dispose() {
    _stopwatch.stop();
    super.dispose();
  }

  void _selectOption(Map<String, Object?> option) {
    if (!widget.enabled) {
      return;
    }
    final optId = (option['id'] ?? '').toString();
    final optText = (option['text'] ?? '').toString();
    final correctId = widget.item.readString('correct_option_id');
    final isCorrect = optId.isNotEmpty && optId == correctId;

    setState(() => _selectedId = optId);
    widget.onChanged(
      ExerciseSubmission(
        answerSummary: optText,
        isCorrect: isCorrect,
        mistakenTokens: isCorrect ? const <String>[] : <String>[optText],
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final audioText = widget.item.readString('audio_text');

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
          child: Center(
            child: TtsAudioControls(
              text: audioText,
              ttsService: widget.ttsService,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (var i = 0; i < _options.length; i++) ...<Widget>[
          AnswerOption(
            key: Key('tap_hear_option_${_options[i]['id'] ?? i}'),
            keyBadge: '${i + 1}',
            text: (_options[i]['text'] ?? '').toString(),
            state: _selectedId == (_options[i]['id'] ?? '').toString()
                ? AnswerOptionState.selected
                : AnswerOptionState.idle,
            enabled: widget.enabled,
            onTap: () => _selectOption(_options[i]),
          ),
          if (i < _options.length - 1) const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
