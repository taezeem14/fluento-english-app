import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:flutter/material.dart';

/// Shared header showing the localized exercise prompt in [nativeLanguageCode].
class ExercisePromptHeader extends StatelessWidget {
  const ExercisePromptHeader({
    required this.item,
    required this.nativeLanguageCode,
    super.key,
  });

  final LessonExerciseItem item;
  final String nativeLanguageCode;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final englishPrompt = item.resolvePrompt('en');
    final nativePrompt = nativeLanguageCode == 'en'
        ? ''
        : item.resolvePrompt(nativeLanguageCode);

    return Semantics(
      header: true,
      label: englishPrompt.isNotEmpty ? englishPrompt : nativePrompt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (englishPrompt.isNotEmpty)
            Text(
              englishPrompt,
              style: textTheme.headlineSmall?.copyWith(
                color: palette.textStrong,
                fontWeight: FontWeight.w800,
              ),
            ),
          if (nativePrompt.isNotEmpty &&
              nativePrompt != englishPrompt) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            BidiText(
              nativePrompt,
              languageCode: nativeLanguageCode,
              style: AppTypography.forLanguage(
                nativeLanguageCode,
                fontSize: 15,
                color: palette.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Reusable offline TTS normal + slow (0.65x) playback controls with >=48dp
/// tap targets and accessibility labels.
class TtsAudioControls extends StatelessWidget {
  const TtsAudioControls({
    required this.text,
    this.ttsService,
    this.showSlowButton = true,
    this.compact = false,
    super.key,
  });

  final String text;
  final TtsService? ttsService;
  final bool showSlowButton;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Semantics(
          button: true,
          label: 'Listen at normal speed',
          child: Material(
            color: palette.primary,
            borderRadius: AppRadii.lgAll,
            child: InkWell(
              key: const Key('tts_play_normal_button'),
              onTap: ttsService == null
                  ? null
                  : () => unawaited(ttsService!.speak(text)),
              borderRadius: AppRadii.lgAll,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: compact ? AppSpacing.minTapTarget : 64,
                  minHeight: compact ? AppSpacing.minTapTarget : 56,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.volume_up_rounded,
                        color: palette.onAccent,
                        size: compact ? 22 : 28,
                      ),
                      if (!compact) ...<Widget>[
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'Listen',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: palette.onAccent,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (showSlowButton)
          Semantics(
            button: true,
            label: 'Listen slowly at 0.65x speed',
            child: Material(
              color: palette.surfaceElevated,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.lgAll,
                side: BorderSide(color: palette.primary, width: 2),
              ),
              child: InkWell(
                key: const Key('tts_play_slow_button'),
                onTap: ttsService == null
                    ? null
                    : () => unawaited(ttsService!.speakSlow(text)),
                borderRadius: AppRadii.lgAll,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: AppSpacing.minTapTarget,
                    minHeight: compact ? AppSpacing.minTapTarget : 56,
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const Text('🐢', style: TextStyle(fontSize: 18)),
                        const SizedBox(width: AppSpacing.xxs),
                        Text(
                          '0.65x',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: palette.primaryDark,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Indexed token stored inside [WordBankBuilder] so duplicate words in a bank
/// can be tracked, tapped, and reordered deterministically.
final class IndexedWordToken {
  const IndexedWordToken({required this.index, required this.word});

  final int index;
  final String word;
}

/// Interactive word-bank builder with tap-to-place, tap-to-return,
/// `LongPressDraggable`/`DragTarget` reordering inside the answer line, RTL
/// directionality, and an optional keyboard typing toggle.
class WordBankBuilder extends StatefulWidget {
  const WordBankBuilder({
    required this.seedKey,
    required this.tokens,
    required this.acceptedAnswers,
    required this.answerLanguageCode,
    required this.enabled,
    required this.onChanged,
    this.allowTyping = false,
    this.typingHint,
    super.key,
  });

  final String seedKey;
  final List<String> tokens;
  final List<String> acceptedAnswers;
  final String answerLanguageCode;
  final bool enabled;
  final ValueChanged<ExerciseSubmission?> onChanged;
  final bool allowTyping;
  final String? typingHint;

  @override
  State<WordBankBuilder> createState() => _WordBankBuilderState();
}

class _WordBankBuilderState extends State<WordBankBuilder> {
  late List<IndexedWordToken> _shuffledTokens;
  final List<IndexedWordToken> _selectedTokens = <IndexedWordToken>[];
  late final TextEditingController _textController;
  final Stopwatch _stopwatch = Stopwatch();
  bool _isTypingMode = false;

  @override
  void initState() {
    super.initState();
    final shuffledWords = deterministicShuffle(widget.tokens, widget.seedKey);
    _shuffledTokens = <IndexedWordToken>[
      for (var i = 0; i < shuffledWords.length; i++)
        IndexedWordToken(index: i, word: shuffledWords[i]),
    ];
    if (_shuffledTokens.isEmpty && widget.allowTyping) {
      _isTypingMode = true;
    }
    _textController = TextEditingController();
    _stopwatch.start();
  }

  @override
  void dispose() {
    _textController.dispose();
    _stopwatch.stop();
    super.dispose();
  }

  void _emitCurrent() {
    final raw = _isTypingMode
        ? _textController.text
        : _selectedTokens.map((t) => t.word).join(' ');
    if (raw.trim().isEmpty) {
      widget.onChanged(null);
      return;
    }

    final expected = widget.acceptedAnswers.isNotEmpty
        ? widget.acceptedAnswers.first
        : '';
    final isCorrect = matchesAcceptedAnswer(raw, widget.acceptedAnswers);
    final mistaken = isCorrect || expected.isEmpty
        ? const <String>[]
        : extractMistakenTokens(raw, expected);

    widget.onChanged(
      ExerciseSubmission(
        answerSummary: raw.trim(),
        isCorrect: isCorrect,
        mistakenTokens: mistaken,
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  void _placeToken(IndexedWordToken token) {
    if (!widget.enabled) {
      return;
    }
    setState(() {
      _selectedTokens.add(token);
    });
    _emitCurrent();
  }

  void _removeTokenAt(int selectedPos) {
    if (!widget.enabled) {
      return;
    }
    setState(() {
      _selectedTokens.removeAt(selectedPos);
    });
    _emitCurrent();
  }

  void _reorderToken(int fromIndex, int toIndex) {
    if (!widget.enabled || fromIndex == toIndex) {
      return;
    }
    setState(() {
      final moved = _selectedTokens.removeAt(fromIndex);
      _selectedTokens.insert(toIndex, moved);
    });
    _emitCurrent();
  }

  void _toggleMode() {
    if (!widget.enabled) {
      return;
    }
    setState(() {
      _isTypingMode = !_isTypingMode;
    });
    _emitCurrent();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final answerDirection = AppTypography.textDirectionFor(
      widget.answerLanguageCode,
    );
    final selectedIndices = <int>{for (final t in _selectedTokens) t.index};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.allowTyping && _shuffledTokens.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const Key('word_bank_mode_toggle'),
              onPressed: widget.enabled ? _toggleMode : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppSpacing.minTapTarget,
                  AppSpacing.minTapTarget,
                ),
              ),
              icon: Icon(
                _isTypingMode
                    ? Icons.grid_view_rounded
                    : Icons.keyboard_alt_outlined,
                size: 20,
              ),
              label: Text(
                _isTypingMode ? 'Use Word Bank' : 'Use Keyboard',
                style: textTheme.labelLarge?.copyWith(color: palette.primary),
              ),
            ),
          ),
        if (_isTypingMode) ...<Widget>[
          Directionality(
            textDirection: answerDirection,
            child: Semantics(
              textField: true,
              label: 'Type your answer',
              child: TextField(
                key: const Key('exercise_typing_input'),
                controller: _textController,
                enabled: widget.enabled,
                maxLines: 3,
                minLines: 2,
                textDirection: answerDirection,
                style: AppTypography.forLanguage(
                  widget.answerLanguageCode,
                  fontSize: 17,
                  color: palette.textStrong,
                ),
                decoration: InputDecoration(
                  hintText:
                      widget.typingHint ??
                      (answerDirection == TextDirection.rtl
                          ? 'یہاں اپنا جواب لکھیں...'
                          : 'Type your answer in English...'),
                  filled: true,
                  fillColor: palette.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: AppRadii.mdAll,
                    borderSide: BorderSide(color: palette.border, width: 2),
                  ),
                ),
                onChanged: (_) => _emitCurrent(),
              ),
            ),
          ),
        ] else ...<Widget>[
          Semantics(
            label: 'Answer line',
            child: Container(
              key: const Key('word_bank_answer_line'),
              constraints: const BoxConstraints(minHeight: 112),
              padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadii.lgAll,
                border: Border.all(color: palette.border, width: 2),
              ),
              child: Directionality(
                textDirection: answerDirection,
                child: _selectedTokens.isEmpty
                    ? Center(
                        child: Text(
                          answerDirection == TextDirection.rtl
                              ? 'نیچے سے الفاظ منتخب کریں'
                              : 'Tap words below to build your answer',
                          style: AppTypography.forLanguage(
                            widget.answerLanguageCode,
                            fontSize: 14,
                            color: palette.muted,
                          ),
                        ),
                      )
                    : Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: <Widget>[
                          for (var pos = 0; pos < _selectedTokens.length; pos++)
                            _buildDraggableAnswerTile(
                              token: _selectedTokens[pos],
                              position: pos,
                            ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Directionality(
            textDirection: answerDirection,
            child: Wrap(
              key: const Key('word_bank_pool'),
              alignment: WrapAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final token in _shuffledTokens)
                  WordTile(
                    key: Key('bank_tile_${token.index}'),
                    word: token.word,
                    languageCode: widget.answerLanguageCode,
                    state: selectedIndices.contains(token.index)
                        ? WordTileState.placeholder
                        : WordTileState.normal,
                    onTap:
                        widget.enabled && !selectedIndices.contains(token.index)
                        ? () => _placeToken(token)
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDraggableAnswerTile({
    required IndexedWordToken token,
    required int position,
  }) {
    final tile = WordTile(
      key: Key('answer_tile_${token.index}'),
      word: token.word,
      languageCode: widget.answerLanguageCode,
      state: WordTileState.selected,
      semanticsLabel:
          '${token.word}, placed at position ${position + 1}. Tap to remove or drag to reorder.',
      onTap: widget.enabled ? () => _removeTokenAt(position) : null,
    );

    if (!widget.enabled) {
      return tile;
    }

    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != position,
      onAcceptWithDetails: (details) => _reorderToken(details.data, position),
      builder: (context, candidateData, _) {
        final isHovered = candidateData.isNotEmpty;
        return DecoratedBox(
          decoration: isHovered
              ? BoxDecoration(
                  borderRadius: AppRadii.mdAll,
                  border: Border.all(
                    color: context.fluentoPalette.primary,
                    width: 2,
                  ),
                )
              : const BoxDecoration(),
          child: LongPressDraggable<int>(
            data: position,
            feedback: Material(
              color: Colors.transparent,
              child: Opacity(
                opacity: 0.9,
                child: WordTile(
                  word: token.word,
                  languageCode: widget.answerLanguageCode,
                  state: WordTileState.selected,
                  onTap: null,
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.3, child: tile),
            child: tile,
          ),
        );
      },
    );
  }
}
