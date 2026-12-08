import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:fluento/features/tutor/domain/roleplay_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Interactive branching roleplay conversation screen for a [RoleplayScenario].
class RoleplaySessionScreen extends ConsumerStatefulWidget {
  const RoleplaySessionScreen({required this.scenario, super.key});

  /// Scenario being practiced.
  final RoleplayScenario scenario;

  @override
  ConsumerState<RoleplaySessionScreen> createState() =>
      _RoleplaySessionScreenState();
}

class _RoleplaySessionScreenState extends ConsumerState<RoleplaySessionScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<_CompletedRoleplayStep> _history = <_CompletedRoleplayStep>[];

  RoleplayNode? _currentNode;
  bool _isCompleted = false;
  bool _showUrdu = true;

  @override
  void initState() {
    super.initState();
    _resetSession(notify: false);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _resetSession({bool notify = true}) {
    final start = widget.scenario.startNode;
    if (notify) {
      setState(() {
        _history.clear();
        _currentNode = start;
        _isCompleted = start == null;
      });
    } else {
      _history.clear();
      _currentNode = start;
      _isCompleted = start == null;
    }
  }

  void _selectChoice(RoleplayChoice choice) {
    final node = _currentNode;
    if (node == null) {
      return;
    }
    final nextNode = widget.scenario.nextNodeAfter(node, choice);
    setState(() {
      _history.add(_CompletedRoleplayStep(node: node, choice: choice));
      _currentNode = nextNode;
      _isCompleted = nextNode == null;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      unawaited(
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: AppMotion.duration(context, AppMotion.normal),
          curve: AppMotion.smooth,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final ttsService = ref.watch(ttsServiceProvider);
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final totalTurns = widget.scenario.totalTurns;
    final completedCount = _history.length;
    final currentStep = _isCompleted
        ? totalTurns
        : (_currentNode != null
              ? widget.scenario.stepNumberFor(_currentNode!.id)
              : 1);
    final progressValue = totalTurns == 0
        ? 1.0
        : (_isCompleted ? 1.0 : (currentStep - 1) / totalTurns);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(
          '${widget.scenario.emoji} ${widget.scenario.titleFor('en')}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          Semantics(
            button: true,
            toggled: _showUrdu,
            label: 'Toggle Urdu translations',
            child: Tooltip(
              message: _showUrdu ? 'Hide Urdu' : 'Show Urdu',
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTapTarget,
                  minHeight: AppSpacing.minTapTarget,
                ),
                child: TextButton.icon(
                  key: const Key('roleplay_urdu_toggle'),
                  onPressed: () => setState(() => _showUrdu = !_showUrdu),
                  icon: Icon(
                    _showUrdu
                        ? Icons.translate_rounded
                        : Icons.visibility_off_outlined,
                    size: 18,
                    color: palette.primary,
                  ),
                  label: Text(
                    _showUrdu ? 'اردو ON' : 'اردو OFF',
                    style: textTheme.labelMedium?.copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: 0.14),
                        borderRadius: AppRadii.pillAll,
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 4,
                        ),
                        child: Text(
                          '${widget.scenario.cefr} • ${widget.scenario.botName} '
                          '(${widget.scenario.botRoleFor('en')})',
                          style: textTheme.labelSmall?.copyWith(
                            color: palette.primaryDark,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _isCompleted
                          ? 'Completed ($completedCount/$totalTurns)'
                          : 'Turn $currentStep of $totalTurns',
                      style: textTheme.labelMedium?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: AppRadii.pillAll,
                  child: LinearProgressIndicator(
                    value: progressValue.clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: palette.surface,
                    valueColor: AlwaysStoppedAnimation<Color>(palette.primary),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              children: <Widget>[
                _ScenarioSettingBanner(
                  scenario: widget.scenario,
                  showUrdu: _showUrdu,
                  nativeLang: nativeLang,
                ),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < _history.length; i++) ...<Widget>[
                  _NpcTurnBubble(
                    ttsButtonKey: Key('roleplay_tts_$i'),
                    botName: widget.scenario.botName,
                    node: _history[i].node,
                    showUrdu: _showUrdu,
                    onPlayTts: () =>
                        unawaited(ttsService.speak(_history[i].node.botTextEn)),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _LearnerChoiceBubble(
                    choice: _history[i].choice,
                    showUrdu: _showUrdu,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _ChoiceFeedbackBanner(
                    choice: _history[i].choice,
                    showUrdu: _showUrdu,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_currentNode != null && !_isCompleted) ...<Widget>[
                  _NpcTurnBubble(
                    ttsButtonKey: Key('roleplay_tts_${_history.length}'),
                    botName: widget.scenario.botName,
                    node: _currentNode!,
                    showUrdu: _showUrdu,
                    onPlayTts: () =>
                        unawaited(ttsService.speak(_currentNode!.botTextEn)),
                  ),
                  if (_showUrdu && _currentNode!.hintUr.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    _RoleplayHintCard(hintUr: _currentNode!.hintUr),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Choose your reply',
                    style: textTheme.labelLarge?.copyWith(
                      color: palette.textStrong,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  for (
                    var i = 0;
                    i < _currentNode!.choices.length;
                    i++
                  ) ...<Widget>[
                    AnswerOption(
                      key: Key(
                        'roleplay_choice_${_currentNode!.choices[i].id}',
                      ),
                      keyBadge: '${i + 1}',
                      text: _currentNode!.choices[i].textEn,
                      subtitle:
                          _showUrdu &&
                              _currentNode!.choices[i].textUr.isNotEmpty
                          ? _currentNode!.choices[i].textUr
                          : null,
                      onTap: () => _selectChoice(_currentNode!.choices[i]),
                    ),
                    if (i < _currentNode!.choices.length - 1)
                      const SizedBox(height: AppSpacing.xs),
                  ],
                ],
                if (_isCompleted) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  _RoleplayCompletionCard(
                    scenario: widget.scenario,
                    history: _history,
                    onRestart: _resetSession,
                    onDone: () => Navigator.of(context).pop(),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletedRoleplayStep {
  const _CompletedRoleplayStep({required this.node, required this.choice});

  final RoleplayNode node;
  final RoleplayChoice choice;
}

class _ScenarioSettingBanner extends StatelessWidget {
  const _ScenarioSettingBanner({
    required this.scenario,
    required this.showUrdu,
    required this.nativeLang,
  });

  final RoleplayScenario scenario;
  final bool showUrdu;
  final String nativeLang;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final settingEn = scenario.settingFor('en');
    final settingNative = scenario.settingFor(
      nativeLang == 'en' ? 'ur' : nativeLang,
    );

    return ExerciseCard(
      backgroundColor: palette.surface,
      padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (settingEn.isNotEmpty)
            Text(
              settingEn,
              style: textTheme.bodySmall?.copyWith(
                color: palette.text,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (showUrdu && settingNative.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            BidiText(
              settingNative,
              languageCode: nativeLang == 'en' ? 'ur' : nativeLang,
              style: AppTypography.forLanguage(
                nativeLang == 'en' ? 'ur' : nativeLang,
                fontSize: 13,
                color: palette.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NpcTurnBubble extends StatelessWidget {
  const _NpcTurnBubble({
    required this.ttsButtonKey,
    required this.botName,
    required this.node,
    required this.showUrdu,
    required this.onPlayTts,
  });

  final Key ttsButtonKey;
  final String botName;
  final RoleplayNode node;
  final bool showUrdu;
  final VoidCallback onPlayTts;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ExerciseCard(
          borderColor: palette.border,
          backgroundColor: palette.surfaceElevated,
          padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.record_voice_over_rounded,
                    size: 16,
                    color: palette.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      botName,
                      style: textTheme.labelMedium?.copyWith(
                        color: palette.primaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Listen to $botName',
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTapTarget,
                        minHeight: AppSpacing.minTapTarget,
                      ),
                      child: IconButton(
                        key: ttsButtonKey,
                        tooltip: 'Listen',
                        onPressed: onPlayTts,
                        icon: Icon(
                          Icons.volume_up_rounded,
                          color: palette.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              BidiText(
                node.botTextEn,
                languageCode: 'en',
                style: textTheme.bodyLarge?.copyWith(
                  color: palette.textStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (showUrdu && node.botTextUr.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                BidiText(
                  node.botTextUr,
                  languageCode: 'ur',
                  style: AppTypography.forLanguage(
                    'ur',
                    fontSize: 14,
                    color: palette.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LearnerChoiceBubble extends StatelessWidget {
  const _LearnerChoiceBubble({required this.choice, required this.showUrdu});

  final RoleplayChoice choice;
  final bool showUrdu;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ExerciseCard(
          borderColor: palette.primary,
          backgroundColor: palette.primary.withValues(alpha: 0.12),
          padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'You',
                style: textTheme.labelSmall?.copyWith(
                  color: palette.primaryDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              BidiText(
                choice.textEn,
                languageCode: 'en',
                style: textTheme.bodyMedium?.copyWith(
                  color: palette.textStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (showUrdu && choice.textUr.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                BidiText(
                  choice.textUr,
                  languageCode: 'ur',
                  style: AppTypography.forLanguage(
                    'ur',
                    fontSize: 13,
                    color: palette.text,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceFeedbackBanner extends StatelessWidget {
  const _ChoiceFeedbackBanner({required this.choice, required this.showUrdu});

  final RoleplayChoice choice;
  final bool showUrdu;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    final Color bgColor;
    final Color borderColor;
    final Color accentColor;
    final IconData icon;
    final String badge;

    switch (choice.quality) {
      case RoleplayChoiceQuality.ideal:
        bgColor = palette.successTint;
        borderColor = palette.success;
        accentColor = palette.successDark;
        icon = Icons.check_circle_rounded;
        badge = 'Ideal';
      case RoleplayChoiceQuality.acceptable:
        bgColor = palette.primary.withValues(alpha: 0.1);
        borderColor = palette.primary;
        accentColor = palette.primaryDark;
        icon = Icons.thumb_up_alt_rounded;
        badge = 'Good';
      case RoleplayChoiceQuality.needsFix:
        bgColor = palette.warningTint;
        borderColor = palette.warning;
        accentColor = palette.warningDark;
        icon = Icons.tips_and_updates_rounded;
        badge = 'Polite Coaching Tip';
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadii.mdAll,
        border: Border.all(
          color: borderColor.withValues(alpha: 0.65),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 18, color: accentColor),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  badge,
                  style: textTheme.labelMedium?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            if (choice.feedbackEn.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                choice.feedbackEn,
                style: textTheme.bodySmall?.copyWith(
                  color: palette.textStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (showUrdu && choice.feedbackUr.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              BidiText(
                choice.feedbackUr,
                languageCode: 'ur',
                style: AppTypography.forLanguage(
                  'ur',
                  fontSize: 13,
                  color: palette.text,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoleplayHintCard extends StatelessWidget {
  const _RoleplayHintCard({required this.hintUr});

  final String hintUr;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.warningTint,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: palette.warning.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.lightbulb_outline_rounded,
              size: 18,
              color: palette.warningDark,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: BidiText(
                hintUr,
                languageCode: 'ur',
                style: textTheme.bodySmall?.copyWith(color: palette.textStrong),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleplayCompletionCard extends StatelessWidget {
  const _RoleplayCompletionCard({
    required this.scenario,
    required this.history,
    required this.onRestart,
    required this.onDone,
  });

  final RoleplayScenario scenario;
  final List<_CompletedRoleplayStep> history;
  final VoidCallback onRestart;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final idealCount = history
        .where((step) => step.choice.quality == RoleplayChoiceQuality.ideal)
        .length;
    final acceptableCount = history
        .where(
          (step) => step.choice.quality == RoleplayChoiceQuality.acceptable,
        )
        .length;
    final needsFixCount = history
        .where((step) => step.choice.quality == RoleplayChoiceQuality.needsFix)
        .length;

    return ExerciseCard(
      borderColor: palette.success,
      backgroundColor: palette.successTint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Center(
            child: MascotView(
              mood: MascotMood.celebrating,
              outfit: MascotOutfit.scholar,
              size: 88,
              animate: false,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Roleplay Complete!',
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              color: palette.successDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          BidiText(
            'شاباش! آپ نے "${scenario.titleFor('ur')}" مکالمہ مکمل کر لیا۔',
            languageCode: 'ur',
            textAlign: TextAlign.center,
            style: AppTypography.forLanguage(
              'ur',
              fontSize: 15,
              color: palette.textStrong,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              _StatPill(
                label: 'Ideal',
                value: '$idealCount',
                color: palette.successDark,
              ),
              _StatPill(
                label: 'Good',
                value: '$acceptableCount',
                color: palette.primaryDark,
              ),
              _StatPill(
                label: 'Tips',
                value: '$needsFixCount',
                color: palette.warningDark,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ChunkyButton(
            key: const Key('roleplay_restart_button'),
            label: 'PRACTICE AGAIN',
            variant: ChunkyButtonVariant.secondary,
            icon: Icons.replay_rounded,
            onPressed: onRestart,
          ),
          const SizedBox(height: AppSpacing.xs),
          ChunkyButton(
            key: const Key('roleplay_done_button'),
            label: 'BACK TO SCENARIOS',
            variant: ChunkyButtonVariant.success,
            icon: Icons.check_rounded,
            onPressed: onDone,
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Column(
          children: <Widget>[
            Text(
              value,
              style: textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}
