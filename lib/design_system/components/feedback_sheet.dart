import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';
import 'chunky_button.dart';

/// Bottom feedback banner/sheet shown after checking an exercise answer.
///
/// Renders green styling for correct answers and red styling for incorrect
/// answers, with correct solution display, native-language explanation,
/// expandable "Why?" details, report action, and chunky CONTINUE button.
class FeedbackSheet extends StatefulWidget {
  const FeedbackSheet({
    required this.isCorrect,
    required this.onContinue,
    this.header,
    this.correctAnswer,
    this.correctAnswerLanguageCode = 'en',
    this.nativeExplanation,
    this.nativeLanguageCode = 'ur',
    this.whyDetails,
    this.whyLabel = 'Why?',
    this.continueLabel = 'CONTINUE',
    this.reportLabel = 'Report issue',
    this.onReportIssue,
    super.key,
  });

  /// True for green celebratory feedback, false for red corrective feedback.
  final bool isCorrect;

  /// Invoked when the user presses the CONTINUE button.
  final VoidCallback onContinue;

  /// Optional custom encouraging header (defaults to `Great job!` / `Not quite right`).
  final String? header;

  /// Correct solution shown when the answer was incorrect (or as reinforcement).
  final String? correctAnswer;

  /// Language code for [correctAnswer].
  final String correctAnswerLanguageCode;

  /// Concise explanation in the learner's native language (e.g. Urdu).
  final String? nativeExplanation;

  /// Language code for [nativeExplanation] and [whyDetails].
  final String nativeLanguageCode;

  /// Optional deeper grammar/usage note revealed when "Why?" is expanded.
  final String? whyDetails;

  /// Button text for expanding [whyDetails].
  final String whyLabel;

  /// Label for the bottom chunky CTA button.
  final String continueLabel;

  /// Label & tooltip for the report issue action.
  final String reportLabel;

  /// Optional callback for reporting a content or grading issue.
  final VoidCallback? onReportIssue;

  @override
  State<FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<FeedbackSheet> {
  bool _showWhy = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final background = widget.isCorrect
        ? palette.successTint
        : palette.errorTint;
    final accent = widget.isCorrect ? palette.successDark : palette.errorDark;
    final iconColor = widget.isCorrect ? palette.success : palette.error;
    final titleText =
        widget.header ?? (widget.isCorrect ? 'Awesome!' : 'Correct solution:');
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      liveRegion: true,
      label: '${widget.isCorrect ? 'Correct' : 'Incorrect'}. $titleText',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          border: Border(
            top: BorderSide(color: iconColor.withValues(alpha: 0.35), width: 2),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.background,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.all(4),
                        child: Icon(
                          widget.isCorrect
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          color: iconColor,
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        titleText,
                        style: textTheme.headlineSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (widget.onReportIssue != null)
                      Semantics(
                        button: true,
                        label: widget.reportLabel,
                        child: IconButton(
                          tooltip: widget.reportLabel,
                          onPressed: widget.onReportIssue,
                          icon: Icon(Icons.flag_outlined, color: accent),
                        ),
                      ),
                  ],
                ),
                if (widget.correctAnswer != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Directionality(
                    textDirection: AppTypography.textDirectionFor(
                      widget.correctAnswerLanguageCode,
                    ),
                    child: Text(
                      widget.correctAnswer!,
                      style: AppTypography.forLanguage(
                        widget.correctAnswerLanguageCode,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                ],
                if (widget.nativeExplanation != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Directionality(
                    textDirection: AppTypography.textDirectionFor(
                      widget.nativeLanguageCode,
                    ),
                    child: Text(
                      widget.nativeExplanation!,
                      style: AppTypography.forLanguage(
                        widget.nativeLanguageCode,
                        fontSize: 15,
                        color: palette.textStrong,
                      ),
                    ),
                  ),
                ],
                if (widget.whyDetails != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _showWhy = !_showWhy),
                      style: TextButton.styleFrom(
                        foregroundColor: accent,
                        minimumSize: const Size(
                          AppSpacing.minTapTarget,
                          AppSpacing.minTapTarget,
                        ),
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.xs,
                        ),
                      ),
                      icon: Icon(
                        _showWhy
                            ? Icons.expand_less_rounded
                            : Icons.help_outline_rounded,
                        size: 20,
                      ),
                      label: Text(
                        widget.whyLabel,
                        style: textTheme.labelLarge?.copyWith(color: accent),
                      ),
                    ),
                  ),
                  AnimatedCrossFade(
                    duration: AppMotion.duration(context, AppMotion.normal),
                    crossFadeState: _showWhy
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: const SizedBox.shrink(),
                    secondChild: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: AppSpacing.sm,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.background.withValues(alpha: 0.78),
                          borderRadius: AppRadii.mdAll,
                          border: Border.all(
                            color: iconColor.withValues(alpha: 0.3),
                            width: 1.5,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.all(
                            AppSpacing.sm,
                          ),
                          child: Directionality(
                            textDirection: AppTypography.textDirectionFor(
                              widget.nativeLanguageCode,
                            ),
                            child: Text(
                              widget.whyDetails!,
                              style: AppTypography.forLanguage(
                                widget.nativeLanguageCode,
                                fontSize: 14,
                                color: palette.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                ChunkyButton(
                  label: widget.continueLabel,
                  variant: widget.isCorrect
                      ? ChunkyButtonVariant.success
                      : ChunkyButtonVariant.danger,
                  onPressed: widget.onContinue,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
