import 'dart:async';

import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Left-English / Right-Native-or-Emoji pair matching exercise.
///
/// Matching pairs turn green and lock; mismatches flash red briefly. Emits a
/// valid [ExerciseSubmission] once all pairs are matched.
class MatchPairsExercise extends StatefulWidget {
  const MatchPairsExercise({
    required this.item,
    required this.nativeLanguageCode,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final LessonExerciseItem item;
  final String nativeLanguageCode;
  final bool enabled;
  final ValueChanged<ExerciseSubmission?> onChanged;

  @override
  State<MatchPairsExercise> createState() => _MatchPairsExerciseState();
}

class _MatchPairsExerciseState extends State<MatchPairsExercise> {
  final Stopwatch _stopwatch = Stopwatch();
  late final List<Map<String, Object?>> _leftItems;
  late final List<Map<String, Object?>> _rightItems;
  final Set<String> _matchedIds = <String>{};
  final List<String> _mismatchedWords = <String>[];

  String? _selectedLeftId;
  String? _selectedRightId;
  String? _errorLeftId;
  String? _errorRightId;
  Timer? _mismatchTimer;

  @override
  void initState() {
    super.initState();
    final pairs = widget.item.readMapList('pairs');
    _leftItems = deterministicShuffle(pairs, 'left_${widget.item.id}');
    _rightItems = deterministicShuffle(pairs, 'right_${widget.item.id}');
    _stopwatch.start();
  }

  @override
  void dispose() {
    _mismatchTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _tapLeft(String pairId) {
    if (!widget.enabled || _matchedIds.contains(pairId)) {
      return;
    }
    setState(() {
      _errorLeftId = null;
      _errorRightId = null;
      _selectedLeftId = _selectedLeftId == pairId ? null : pairId;
    });
    _evaluatePairIfReady();
  }

  void _tapRight(String pairId) {
    if (!widget.enabled || _matchedIds.contains(pairId)) {
      return;
    }
    setState(() {
      _errorLeftId = null;
      _errorRightId = null;
      _selectedRightId = _selectedRightId == pairId ? null : pairId;
    });
    _evaluatePairIfReady();
  }

  void _evaluatePairIfReady() {
    final leftId = _selectedLeftId;
    final rightId = _selectedRightId;
    if (leftId == null || rightId == null) {
      return;
    }

    if (leftId == rightId) {
      unawaited(HapticFeedback.selectionClick());
      setState(() {
        _matchedIds.add(leftId);
        _selectedLeftId = null;
        _selectedRightId = null;
      });
      if (_matchedIds.length == _leftItems.length && _leftItems.isNotEmpty) {
        widget.onChanged(
          ExerciseSubmission(
            answerSummary:
                '${_matchedIds.length}/${_leftItems.length} pairs matched',
            isCorrect: true,
            mistakenTokens: List<String>.unmodifiable(_mismatchedWords),
            responseMs: _stopwatch.elapsedMilliseconds,
          ),
        );
      }
      return;
    }

    // Mismatch flash red briefly
    unawaited(HapticFeedback.lightImpact());
    for (final item in _leftItems) {
      if ((item['id'] ?? '').toString() == leftId) {
        final leftWord = (item['left'] ?? '').toString();
        if (leftWord.isNotEmpty) {
          _mismatchedWords.add(leftWord);
        }
        break;
      }
    }

    _mismatchTimer?.cancel();
    setState(() {
      _errorLeftId = leftId;
      _errorRightId = rightId;
      _selectedLeftId = null;
      _selectedRightId = null;
    });
    _mismatchTimer = Timer(const Duration(milliseconds: 550), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorLeftId = null;
        _errorRightId = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: widget.item,
          nativeLanguageCode: widget.nativeLanguageCode,
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var i = 0; i < _leftItems.length; i++) ...<Widget>[
                    _buildLeftTile(_leftItems[i], i),
                    if (i < _leftItems.length - 1)
                      const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var i = 0; i < _rightItems.length; i++) ...<Widget>[
                    _buildRightTile(_rightItems[i], i),
                    if (i < _rightItems.length - 1)
                      const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLeftTile(Map<String, Object?> pair, int fallbackIdx) {
    final pairId = (pair['id'] ?? 'l_$fallbackIdx').toString();
    final text = (pair['left'] ?? '').toString();
    return _PairTile(
      key: Key('match_left_$pairId'),
      text: text,
      languageCode: 'en',
      isMatched: _matchedIds.contains(pairId),
      isSelected: _selectedLeftId == pairId,
      isError: _errorLeftId == pairId,
      enabled: widget.enabled && !_matchedIds.contains(pairId),
      onTap: () => _tapLeft(pairId),
    );
  }

  Widget _buildRightTile(Map<String, Object?> pair, int fallbackIdx) {
    final pairId = (pair['id'] ?? 'r_$fallbackIdx').toString();
    final text = LessonExerciseItem.resolveNestedText(
      pair,
      'right',
      widget.nativeLanguageCode,
      mapKey: 'right_translations',
    );
    final emoji = (pair['emoji'] ?? '').toString();
    return _PairTile(
      key: Key('match_right_$pairId'),
      text: text,
      emoji: emoji,
      languageCode: widget.nativeLanguageCode,
      isMatched: _matchedIds.contains(pairId),
      isSelected: _selectedRightId == pairId,
      isError: _errorRightId == pairId,
      enabled: widget.enabled && !_matchedIds.contains(pairId),
      onTap: () => _tapRight(pairId),
    );
  }
}

class _PairTile extends StatelessWidget {
  const _PairTile({
    required this.text,
    required this.languageCode,
    required this.isMatched,
    required this.isSelected,
    required this.isError,
    required this.enabled,
    required this.onTap,
    this.emoji = '',
    super.key,
  });

  final String text;
  final String emoji;
  final String languageCode;
  final bool isMatched;
  final bool isSelected;
  final bool isError;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    final Color background;
    final Color border;
    final Color textColor;
    if (isMatched) {
      background = palette.successTint;
      border = palette.success;
      textColor = palette.successDark;
    } else if (isError) {
      background = palette.errorTint;
      border = palette.error;
      textColor = palette.errorDark;
    } else if (isSelected) {
      background = palette.primary.withValues(alpha: 0.14);
      border = palette.primary;
      textColor = palette.primaryDark;
    } else {
      background = palette.surfaceElevated;
      border = palette.border;
      textColor = palette.textStrong;
    }

    return Semantics(
      button: enabled,
      enabled: enabled,
      selected: isSelected,
      label: isMatched ? '$text, matched' : text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: AnimatedContainer(
            duration: AppMotion.duration(context, AppMotion.fast),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppRadii.mdAll,
              border: Border.all(color: border, width: 2),
              boxShadow: isMatched
                  ? null
                  : <BoxShadow>[
                      BoxShadow(color: border, offset: const Offset(0, 3)),
                    ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (emoji.isNotEmpty) ...<Widget>[
                  Text(emoji, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: AppSpacing.xxs),
                ],
                Flexible(
                  child: BidiText(
                    text,
                    languageCode: languageCode,
                    textAlign: TextAlign.center,
                    style: AppTypography.forLanguage(
                      languageCode,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
