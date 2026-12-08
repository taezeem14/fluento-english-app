import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:fluento/features/tutor/data/ai_tutor_repository.dart';
import 'package:fluento/features/tutor/domain/mistake_diff_engine.dart';
import 'package:fluento/features/tutor/domain/roleplay_models.dart';
import 'package:fluento/features/tutor/presentation/roleplay_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// AI Tutor workspace featuring Tier 1 Offline / Tier 2 BYOK Chat Coach,
/// Mistake Diff Explainer, and 6 interactive Branching Roleplay Scenarios.
class AiTutorScreen extends ConsumerStatefulWidget {
  const AiTutorScreen({this.initialTabIndex = 0, super.key});

  /// `0` opens Chat Coach; `1` opens Roleplay Scenarios.
  final int initialTabIndex;

  @override
  ConsumerState<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends ConsumerState<AiTutorScreen> {
  static const List<String> _quickPrompts = <String>[
    'Explain my mistake',
    'Difference between is/am/are',
    'Practice past tense',
    'Help me in Urdu',
  ];

  late int _activeTab;
  final TextEditingController _chatController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  final List<_ChatMessageEntry> _messages = <_ChatMessageEntry>[];

  bool _isReplying = false;
  bool _useByokTier = false;
  TutorProviderKind _selectedProvider = TutorProviderKind.gemini;
  bool _hasGeminiKey = false;
  bool _hasGroqKey = false;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTabIndex.clamp(0, 1);
    _messages.add(
      const _ChatMessageEntry(
        isUser: false,
        textEn:
            'Assalam-o-Alaikum! I am Bolt, your English coach. Ask me any '
            'grammar question, tap a quick prompt below, or open Mistake Diff '
            'to compare your sentence.',
        textUr:
            'السلام علیکم! میں بولٹ ہوں، آپ کا انگریزی استاد۔ گرامر کا کوئی '
            'بھی سوال پوچھیں یا Mistake Diff سے اپنے جملے کا موازنہ کریں۔',
      ),
    );
    unawaited(_refreshSavedKeyStatus());
  }

  @override
  void dispose() {
    _chatController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  Future<void> _refreshSavedKeyStatus() async {
    final keyStorage = ref.read(secureKeyStorageProvider);
    final hasGemini = await keyStorage.hasKey(TutorProviderKind.gemini);
    final hasGroq = await keyStorage.hasKey(TutorProviderKind.groq);
    if (!mounted) {
      return;
    }
    setState(() {
      _hasGeminiKey = hasGemini;
      _hasGroqKey = hasGroq;
    });
  }

  bool get _activeProviderHasKey =>
      _selectedProvider == TutorProviderKind.gemini
      ? _hasGeminiKey
      : _hasGroqKey;

  Future<void> _sendMessage([String? overrideText]) async {
    final text = (overrideText ?? _chatController.text).trim();
    if (text.isEmpty || _isReplying) {
      return;
    }

    if (overrideText == null) {
      _chatController.clear();
    }

    final nativeLang = ref.read(effectiveNativeLanguageProvider);
    final history = _messages
        .map((m) => TutorChatTurn(isUser: m.isUser, text: m.textEn))
        .toList(growable: false);

    setState(() {
      _messages.add(_ChatMessageEntry(isUser: true, textEn: text));
      _isReplying = true;
    });
    _scrollChatToBottom();

    final repo = ref.read(aiTutorRepositoryProvider);
    final AiTutorReply reply;
    if (_useByokTier && _activeProviderHasKey) {
      reply = await repo.replyWithByok(
        userMessage: text,
        provider: _selectedProvider,
        nativeLang: nativeLang,
        history: history,
      );
    } else {
      reply = await repo.replyOffline(
        userMessage: text,
        nativeLang: nativeLang,
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _messages.add(
        _ChatMessageEntry(
          isUser: false,
          textEn: reply.textEn,
          textUr: reply.textUr,
          correction: reply.correction,
          tierUsed: reply.tierUsed,
          fellBackToOffline: reply.fellBackToOffline,
          fallbackReason: reply.fallbackReason,
        ),
      );
      _isReplying = false;
    });
    _scrollChatToBottom();
  }

  void _scrollChatToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_chatScrollController.hasClients) {
        return;
      }
      unawaited(
        _chatScrollController.animateTo(
          _chatScrollController.position.maxScrollExtent,
          duration: AppMotion.duration(context, AppMotion.normal),
          curve: AppMotion.smooth,
        ),
      );
    });
  }

  Future<void> _openMistakeDiffDialog() async {
    final nativeLang = ref.read(effectiveNativeLanguageProvider);
    final result = await showDialog<MistakeDiffResult>(
      context: context,
      builder: (context) => _MistakeDiffDialog(nativeLang: nativeLang),
    );
    if (!mounted || result == null) {
      return;
    }
    setState(() {
      _messages.add(
        _ChatMessageEntry(
          isUser: true,
          textEn: 'Expected: ${result.expected}\nAttempt: ${result.attempt}',
        ),
      );
      _messages.add(
        _ChatMessageEntry(
          isUser: false,
          textEn: result.summaryEn,
          textUr: result.summaryUr,
          correction: result,
        ),
      );
    });
    _scrollChatToBottom();
  }

  Future<void> _openByokSetupSheet() async {
    final repo = ref.read(aiTutorRepositoryProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _ByokSetupSheet(
        keyStorage: repo.keyStorage,
        initialProvider: _selectedProvider,
        initialUseByok: _useByokTier,
        tier3Enabled: repo.featureFlags.aiTutorTier3OnDeviceLlm,
        onStateChanged:
            ({
              required TutorProviderKind provider,
              required bool useByok,
              required bool hasGeminiKey,
              required bool hasGroqKey,
            }) {
              if (!mounted) {
                return;
              }
              setState(() {
                _selectedProvider = provider;
                _useByokTier = useByok;
                _hasGeminiKey = hasGeminiKey;
                _hasGroqKey = hasGroqKey;
              });
            },
      ),
    );
    await _refreshSavedKeyStatus();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final ttsService = ref.watch(ttsServiceProvider);
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('AI Tutor & Roleplay'),
        centerTitle: false,
        actions: <Widget>[
          Semantics(
            button: true,
            label: 'Configure BYOK API Key',
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTapTarget,
                minHeight: AppSpacing.minTapTarget,
              ),
              child: IconButton(
                key: const Key('tutor_byok_settings_button'),
                tooltip: 'API Key & Tier Settings',
                onPressed: () => unawaited(_openByokSetupSheet()),
                icon: const Icon(Icons.vpn_key_outlined),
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
            child: _TutorSegmentedTabBar(
              activeIndex: _activeTab,
              onChanged: (index) => setState(() => _activeTab = index),
            ),
          ),
          Expanded(
            child: _activeTab == 0
                ? _buildChatCoachTab(palette, ttsService)
                : _buildRoleplayTab(palette, nativeLang),
          ),
        ],
      ),
    );
  }

  Widget _buildChatCoachTab(FluentoPalette palette, TtsService ttsService) {
    final textTheme = Theme.of(context).textTheme;
    final isByokActive = _useByokTier && _activeProviderHasKey;
    final tierLabel = isByokActive
        ? (_selectedProvider == TutorProviderKind.gemini
              ? 'Tier 2: Gemini BYOK'
              : 'Tier 2: Groq BYOK')
        : 'Tier 1: 100% Offline';

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xxs,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  button: true,
                  label:
                      '$tierLabel. Tap to configure AI tier and BYOK API key.',
                  child: Material(
                    color: isByokActive
                        ? palette.primary.withValues(alpha: 0.14)
                        : palette.successTint,
                    borderRadius: AppRadii.pillAll,
                    child: InkWell(
                      key: const Key('tutor_tier_pill'),
                      borderRadius: AppRadii.pillAll,
                      onTap: () => unawaited(_openByokSetupSheet()),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSpacing.minTapTarget,
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                isByokActive
                                    ? Icons.auto_awesome_rounded
                                    : Icons.offline_pin_rounded,
                                size: 18,
                                color: isByokActive
                                    ? palette.primaryDark
                                    : palette.successDark,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  tierLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: isByokActive
                                        ? palette.primaryDark
                                        : palette.successDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.tune_rounded,
                                size: 16,
                                color: isByokActive
                                    ? palette.primaryDark
                                    : palette.successDark,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Semantics(
                button: true,
                label: 'Open Explain Mistake Diff tool',
                child: Material(
                  color: palette.surface,
                  borderRadius: AppRadii.pillAll,
                  child: InkWell(
                    key: const Key('open_mistake_diff_button'),
                    borderRadius: AppRadii.pillAll,
                    onTap: () => unawaited(_openMistakeDiffDialog()),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: AppRadii.pillAll,
                        border: Border.all(color: palette.border, width: 1.5),
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSpacing.minTapTarget,
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.compare_arrows_rounded,
                                size: 18,
                                color: palette.primaryDark,
                              ),
                              const SizedBox(width: AppSpacing.xxs),
                              Text(
                                'Mistake Diff',
                                style: textTheme.labelMedium?.copyWith(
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
              ),
            ],
          ),
        ),
        SizedBox(
          height: 54,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
              vertical: 3,
            ),
            itemCount: _quickPrompts.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (context, index) {
              final prompt = _quickPrompts[index];
              return _QuickPromptChip(
                key: Key('tutor_quick_prompt_$index'),
                label: prompt,
                onTap: () => unawaited(_sendMessage(prompt)),
              );
            },
          ),
        ),
        Expanded(
          child: ListView.separated(
            controller: _chatScrollController,
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            itemCount: _messages.length + (_isReplying ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              if (index >= _messages.length) {
                return const SkeletonBox(height: 76);
              }
              final msg = _messages[index];
              return _TutorChatBubble(
                index: index,
                message: msg,
                onSpeakEnglish: () => unawaited(ttsService.speak(msg.textEn)),
              );
            },
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            border: Border(top: BorderSide(color: palette.border, width: 1.5)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('tutor_chat_input'),
                      controller: _chatController,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => unawaited(_sendMessage()),
                      style: textTheme.bodyMedium?.copyWith(
                        color: palette.textStrong,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Ask Bolt about English grammar or Urdu...',
                        hintStyle: textTheme.bodyMedium?.copyWith(
                          color: palette.muted,
                        ),
                        filled: true,
                        fillColor: palette.surface,
                        contentPadding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.sm,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: AppRadii.mdAll,
                          borderSide: BorderSide(color: palette.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadii.mdAll,
                          borderSide: BorderSide(color: palette.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: AppRadii.mdAll,
                          borderSide: BorderSide(
                            color: palette.primary,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Semantics(
                    button: true,
                    label: 'Send message to AI tutor',
                    child: Material(
                      color: _isReplying ? palette.border : palette.primary,
                      borderRadius: AppRadii.mdAll,
                      child: InkWell(
                        key: const Key('tutor_send_button'),
                        borderRadius: AppRadii.mdAll,
                        onTap: _isReplying
                            ? null
                            : () => unawaited(_sendMessage()),
                        child: const SizedBox(
                          width: AppSpacing.minTapTarget,
                          height: AppSpacing.minTapTarget,
                          child: Icon(Icons.send_rounded, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRoleplayTab(FluentoPalette palette, String nativeLang) {
    final scenariosAsync = ref.watch(roleplayScenariosProvider);
    final textTheme = Theme.of(context).textTheme;
    final displayNative = nativeLang == 'en' ? 'ur' : nativeLang;

    return scenariosAsync.when(
      loading: () => ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: const <Widget>[
          SkeletonBox(height: 132),
          SizedBox(height: AppSpacing.sm),
          SkeletonBox(height: 132),
          SizedBox(height: AppSpacing.sm),
          SkeletonBox(height: 132),
        ],
      ),
      error: (err, _) => EmptyStateView(
        title: 'Could not load scenarios',
        subtitle: '$err',
        animateMascot: false,
      ),
      data: (scenarios) {
        if (scenarios.isEmpty) {
          return const EmptyStateView(
            title: 'No roleplays found',
            subtitle: 'Bundled roleplay scenarios could not be loaded.',
            animateMascot: false,
          );
        }

        return ListView.separated(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          itemCount: scenarios.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            if (index == 0) {
              return ExerciseCard(
                backgroundColor: palette.surface,
                padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
                child: Row(
                  children: <Widget>[
                    const MascotView(
                      mood: MascotMood.happy,
                      outfit: MascotOutfit.scholar,
                      size: 56,
                      animate: false,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '6 Real-World Branching Roleplays',
                            style: textTheme.titleSmall?.copyWith(
                              color: palette.textStrong,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          BidiText(
                            'حقیقی زندگی کے 6 انگریزی مکالموں کی مشق کریں۔',
                            languageCode: 'ur',
                            style: AppTypography.forLanguage(
                              'ur',
                              fontSize: 13,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            final scenario = scenarios[index - 1];
            return _RoleplayScenarioCard(
              scenario: scenario,
              nativeLang: displayNative,
              onStart: () {
                unawaited(
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RoleplaySessionScreen(scenario: scenario),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ChatMessageEntry {
  const _ChatMessageEntry({
    required this.isUser,
    required this.textEn,
    this.textUr = '',
    this.correction,
    this.tierUsed = TutorTier.tier1Offline,
    this.fellBackToOffline = false,
    this.fallbackReason,
  });

  final bool isUser;
  final String textEn;
  final String textUr;
  final MistakeDiffResult? correction;
  final TutorTier tierUsed;
  final bool fellBackToOffline;
  final String? fallbackReason;
}

class _TutorSegmentedTabBar extends StatelessWidget {
  const _TutorSegmentedTabBar({
    required this.activeIndex,
    required this.onChanged,
  });

  final int activeIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: palette.border, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _TabSegmentButton(
                key: const Key('tutor_chat_tab'),
                label: 'Chat Coach',
                icon: Icons.chat_bubble_outline_rounded,
                selected: activeIndex == 0,
                onTap: () => onChanged(0),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _TabSegmentButton(
                key: const Key('tutor_roleplay_tab'),
                label: 'Roleplay Scenarios',
                icon: Icons.theater_comedy_outlined,
                selected: activeIndex == 1,
                onTap: () => onChanged(1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabSegmentButton extends StatelessWidget {
  const _TabSegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? palette.primary : Colors.transparent,
        borderRadius: AppRadii.smAll,
        child: InkWell(
          borderRadius: AppRadii.smAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTapTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    icon,
                    size: 18,
                    color: selected ? palette.onAccent : palette.text,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected ? palette.onAccent : palette.textStrong,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickPromptChip extends StatelessWidget {
  const _QuickPromptChip({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: palette.surfaceElevated,
        borderRadius: AppRadii.pillAll,
        child: InkWell(
          borderRadius: AppRadii.pillAll,
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadii.pillAll,
              border: Border.all(color: palette.border, width: 1.5),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTapTarget,
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Center(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: palette.primaryDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TutorChatBubble extends StatelessWidget {
  const _TutorChatBubble({
    required this.index,
    required this.message,
    required this.onSpeakEnglish,
  });

  final int index;
  final _ChatMessageEntry message;
  final VoidCallback onSpeakEnglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    if (message.isUser) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ExerciseCard(
            borderColor: palette.primary,
            backgroundColor: palette.primary.withValues(alpha: 0.12),
            padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
            child: BidiText(
              message.textEn,
              style: textTheme.bodyMedium?.copyWith(
                color: palette.textStrong,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ExerciseCard(
          borderColor: palette.border,
          backgroundColor: palette.surfaceElevated,
          padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const MascotView(
                    mood: MascotMood.happy,
                    outfit: MascotOutfit.scholar,
                    size: 32,
                    animate: false,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      message.tierUsed == TutorTier.tier1Offline
                          ? 'Bolt • Offline Coach'
                          : 'Bolt • Cloud BYOK',
                      style: textTheme.labelMedium?.copyWith(
                        color: palette.primaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Listen to tutor reply',
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTapTarget,
                        minHeight: AppSpacing.minTapTarget,
                      ),
                      child: IconButton(
                        key: Key('tutor_msg_tts_$index'),
                        tooltip: 'Listen in English',
                        onPressed: onSpeakEnglish,
                        icon: Icon(
                          Icons.volume_up_rounded,
                          color: palette.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (message.fellBackToOffline &&
                  message.fallbackReason != null) ...<Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.warningTint,
                    borderRadius: AppRadii.smAll,
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 4,
                    ),
                    child: Text(
                      message.fallbackReason!,
                      style: textTheme.labelSmall?.copyWith(
                        color: palette.warningDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              BidiText(
                message.textEn,
                languageCode: 'en',
                style: textTheme.bodyMedium?.copyWith(
                  color: palette.textStrong,
                ),
              ),
              if (message.textUr.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Divider(height: 1, color: palette.border),
                const SizedBox(height: AppSpacing.xs),
                BidiText(
                  message.textUr,
                  languageCode: 'ur',
                  style: AppTypography.forLanguage(
                    'ur',
                    fontSize: 14,
                    color: palette.text,
                  ),
                ),
              ],
              if (message.correction != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                _MistakeInsightsList(result: message.correction!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MistakeInsightsList extends StatelessWidget {
  const _MistakeInsightsList({required this.result});

  final MistakeDiffResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < result.insights.length; i++) ...<Widget>[
          _MistakeInsightTile(insight: result.insights[i]),
          if (i < result.insights.length - 1)
            const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _MistakeInsightTile extends StatelessWidget {
  const _MistakeInsightTile({required this.insight});

  final MistakeInsight insight;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final style = _categoryColors(palette, insight.category);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: style.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: style.border,
                    borderRadius: AppRadii.pillAll,
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 2,
                    ),
                    child: Text(
                      style.label,
                      style: textTheme.labelSmall?.copyWith(
                        color: palette.onAccent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                if (insight.token.isNotEmpty) ...<Widget>[
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      insight.token,
                      style: textTheme.labelMedium?.copyWith(
                        color: style.fg,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              insight.explanationEn,
              style: textTheme.bodySmall?.copyWith(color: palette.textStrong),
            ),
            if (insight.explanationUr.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              BidiText(
                insight.explanationUr,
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

  static ({Color bg, Color border, Color fg, String label}) _categoryColors(
    FluentoPalette palette,
    MistakeCategory category,
  ) {
    switch (category) {
      case MistakeCategory.exactMatch:
        return (
          bg: palette.successTint,
          border: palette.success,
          fg: palette.successDark,
          label: 'Exact Match',
        );
      case MistakeCategory.articleError:
        return (
          bg: palette.warningTint,
          border: palette.warningDark,
          fg: palette.warningDark,
          label: 'Article',
        );
      case MistakeCategory.tenseOrCopula:
        return (
          bg: palette.errorTint,
          border: palette.error,
          fg: palette.errorDark,
          label: 'Tense / Copula',
        );
      case MistakeCategory.wordOrder:
        return (
          bg: palette.purple.withValues(alpha: 0.16),
          border: palette.purpleDark,
          fg: palette.purpleDark,
          label: 'Word Order',
        );
      case MistakeCategory.spelling:
        return (
          bg: palette.primary.withValues(alpha: 0.14),
          border: palette.primary,
          fg: palette.primaryDark,
          label: 'Spelling',
        );
      case MistakeCategory.missingWord:
        return (
          bg: palette.errorTint,
          border: palette.error,
          fg: palette.errorDark,
          label: 'Missing Word',
        );
      case MistakeCategory.extraWord:
        return (
          bg: palette.warningTint,
          border: palette.warningDark,
          fg: palette.warningDark,
          label: 'Extra Word',
        );
    }
  }
}

class _MistakeDiffDialog extends StatefulWidget {
  const _MistakeDiffDialog({required this.nativeLang});

  final String nativeLang;

  @override
  State<_MistakeDiffDialog> createState() => _MistakeDiffDialogState();
}

class _MistakeDiffDialogState extends State<_MistakeDiffDialog> {
  final TextEditingController _expectedController = TextEditingController(
    text: 'I am a student',
  );
  final TextEditingController _attemptController = TextEditingController(
    text: 'I is student',
  );
  MistakeDiffResult? _preview;

  @override
  void initState() {
    super.initState();
    _runAnalysis();
  }

  @override
  void dispose() {
    _expectedController.dispose();
    _attemptController.dispose();
    super.dispose();
  }

  void _runAnalysis() {
    setState(() {
      _preview = MistakeDiffEngine.analyze(
        expected: _expectedController.text,
        attempt: _attemptController.text,
        nativeLang: widget.nativeLang,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: palette.surfaceElevated,
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.compare_arrows_rounded, color: palette.primary),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Explain Mistake Diff',
                      style: textTheme.titleLarge?.copyWith(
                        color: palette.textStrong,
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTapTarget,
                      minHeight: AppSpacing.minTapTarget,
                    ),
                    child: IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Compare your English attempt against a target sentence offline.',
                style: textTheme.bodySmall?.copyWith(color: palette.muted),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('diff_expected_field'),
                controller: _expectedController,
                decoration: const InputDecoration(
                  labelText: 'Target English Sentence',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('diff_attempt_field'),
                controller: _attemptController,
                decoration: const InputDecoration(
                  labelText: 'Your Attempt',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ChunkyButton(
                key: const Key('analyze_diff_button'),
                label: 'ANALYZE MISTAKE',
                icon: Icons.auto_fix_high_rounded,
                onPressed: _runAnalysis,
              ),
              if (_preview != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _MistakeInsightsList(result: _preview!),
                const SizedBox(height: AppSpacing.md),
                ChunkyButton(
                  key: const Key('send_diff_to_chat_button'),
                  label: 'POST TO TUTOR CHAT',
                  variant: ChunkyButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(_preview),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ByokSetupSheet extends StatefulWidget {
  const _ByokSetupSheet({
    required this.keyStorage,
    required this.initialProvider,
    required this.initialUseByok,
    required this.tier3Enabled,
    required this.onStateChanged,
  });

  final SecureKeyStorage keyStorage;
  final TutorProviderKind initialProvider;
  final bool initialUseByok;
  final bool tier3Enabled;
  final void Function({
    required TutorProviderKind provider,
    required bool useByok,
    required bool hasGeminiKey,
    required bool hasGroqKey,
  })
  onStateChanged;

  @override
  State<_ByokSetupSheet> createState() => _ByokSetupSheetState();
}

class _ByokSetupSheetState extends State<_ByokSetupSheet> {
  final TextEditingController _apiKeyController = TextEditingController();
  late TutorProviderKind _provider;
  late bool _useByok;
  bool _hasGemini = false;
  bool _hasGroq = false;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    _provider = widget.initialProvider;
    _useByok = widget.initialUseByok;
    unawaited(_loadStatuses());
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _loadStatuses() async {
    final hasGemini = await widget.keyStorage.hasKey(TutorProviderKind.gemini);
    final hasGroq = await widget.keyStorage.hasKey(TutorProviderKind.groq);
    if (!mounted) {
      return;
    }
    setState(() {
      _hasGemini = hasGemini;
      _hasGroq = hasGroq;
    });
  }

  void _emitState() {
    widget.onStateChanged(
      provider: _provider,
      useByok: _useByok,
      hasGeminiKey: _hasGemini,
      hasGroqKey: _hasGroq,
    );
  }

  Future<void> _saveKey() async {
    final trimmed = _apiKeyController.text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    await widget.keyStorage.writeKey(_provider, trimmed);
    _apiKeyController.clear();
    await _loadStatuses();
    if (!mounted) {
      return;
    }
    setState(() {
      _useByok = true;
    });
    _emitState();
    FluentoToast.show(
      context,
      message: 'API key stored securely on this device.',
    );
  }

  Future<void> _clearKey() async {
    await widget.keyStorage.deleteKey(_provider);
    await _loadStatuses();
    if (!mounted) {
      return;
    }
    final activeHasKey = _provider == TutorProviderKind.gemini
        ? _hasGemini
        : _hasGroq;
    if (!activeHasKey) {
      _useByok = false;
    }
    setState(() {});
    _emitState();
    FluentoToast.show(context, message: 'API key removed from device.');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final currentHasKey = _provider == TutorProviderKind.gemini
        ? _hasGemini
        : _hasGroq;

    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpacing.md,
        end: AppSpacing.md,
        top: AppSpacing.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'AI Tutor Mode & BYOK API Key',
              style: textTheme.titleLarge?.copyWith(color: palette.textStrong),
            ),
            const SizedBox(height: AppSpacing.xs),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.successTint,
                borderRadius: AppRadii.mdAll,
                border: Border.all(
                  color: palette.success.withValues(alpha: 0.5),
                ),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 20,
                      color: palette.successDark,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Stored hardware-encrypted on your device via '
                        'flutter_secure_storage; never logged or sent to '
                        'Fluento servers.',
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.textStrong,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<TutorProviderKind>(
              segments: const <ButtonSegment<TutorProviderKind>>[
                ButtonSegment<TutorProviderKind>(
                  value: TutorProviderKind.gemini,
                  label: Text('Gemini'),
                  icon: Icon(Icons.auto_awesome_outlined),
                ),
                ButtonSegment<TutorProviderKind>(
                  value: TutorProviderKind.groq,
                  label: Text('Groq'),
                  icon: Icon(Icons.bolt_rounded),
                ),
              ],
              selected: <TutorProviderKind>{_provider},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  setState(() => _provider = selection.first);
                  _emitState();
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile.adaptive(
              key: const Key('byok_mode_switch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Use Tier 2 Cloud BYOK when online'),
              subtitle: Text(
                currentHasKey
                    ? 'Key saved for ${_provider.name}. Falls back to Tier 1 offline automatically.'
                    : 'Save a ${_provider.name} API key below to enable Tier 2.',
              ),
              value: _useByok && currentHasKey,
              onChanged: currentHasKey
                  ? (enabled) {
                      setState(() => _useByok = enabled);
                      _emitState();
                    }
                  : null,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              key: const Key('byok_api_key_field'),
              controller: _apiKeyController,
              obscureText: _obscureKey,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: _provider == TutorProviderKind.gemini
                    ? 'Gemini API Key'
                    : 'Groq API Key',
                hintText: currentHasKey
                    ? 'Key saved (enter new key to replace)'
                    : 'Paste your personal API key',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _obscureKey ? 'Show key' : 'Hide key',
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  icon: Icon(
                    _obscureKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: ChunkyButton(
                    key: const Key('save_byok_key_button'),
                    label: 'SAVE KEY',
                    icon: Icons.save_rounded,
                    onPressed: () => unawaited(_saveKey()),
                  ),
                ),
                if (currentHasKey) ...<Widget>[
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: ChunkyButton(
                      key: const Key('clear_byok_key_button'),
                      label: 'CLEAR KEY',
                      variant: ChunkyButtonVariant.danger,
                      icon: Icons.delete_outline_rounded,
                      onPressed: () => unawaited(_clearKey()),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              widget.tier3Enabled
                  ? 'Tier 3 On-Device LLM Scaffold: Enabled'
                  : 'Tier 3 On-Device LLM Scaffold: Disabled by feature flag',
              style: textTheme.labelSmall?.copyWith(color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleplayScenarioCard extends StatelessWidget {
  const _RoleplayScenarioCard({
    required this.scenario,
    required this.nativeLang,
    required this.onStart,
  });

  final RoleplayScenario scenario;
  final String nativeLang;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final nativeTitle = scenario.titleFor(nativeLang);
    final settingEn = scenario.settingFor('en');

    return ExerciseCard(
      borderColor: palette.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: AppRadii.mdAll,
                  border: Border.all(color: palette.border),
                ),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: Center(
                    child: Text(
                      scenario.emoji,
                      style: const TextStyle(fontSize: 28),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                              horizontal: AppSpacing.xs,
                              vertical: 2,
                            ),
                            child: Text(
                              scenario.cefr,
                              style: textTheme.labelSmall?.copyWith(
                                color: palette.primaryDark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            '${scenario.botName} • '
                            '${scenario.botRoleFor('en')} • '
                            '${scenario.totalTurns} turns',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: palette.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scenario.titleFor('en'),
                      style: textTheme.titleMedium?.copyWith(
                        color: palette.textStrong,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (nativeTitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      BidiText(
                        nativeTitle,
                        languageCode: nativeLang,
                        style: AppTypography.forLanguage(
                          nativeLang,
                          fontSize: 15,
                          color: palette.primaryDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (settingEn.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              settingEn,
              style: textTheme.bodySmall?.copyWith(color: palette.text),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          ChunkyButton(
            key: Key('start_roleplay_${scenario.id}'),
            label: 'START ROLEPLAY',
            icon: Icons.play_arrow_rounded,
            minHeight: AppSpacing.minTapTarget,
            onPressed: onStart,
          ),
        ],
      ),
    );
  }
}
