import 'dart:async';

import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Multi-profile switcher screen listing all offline learner profiles on this
/// device, supporting instant switching, deletion, and adding new profiles.
class ProfileSwitcherScreen extends ConsumerWidget {
  const ProfileSwitcherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final profilesAsync = ref.watch(allProfilesProvider);
    final activeProfile = ref.watch(activeProfileProvider).valueOrNull;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Learner Profiles')),
      body: Column(
        children: <Widget>[
          Expanded(
            child: profilesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => EmptyStateView(
                mood: MascotMood.sad,
                title: 'Could not load profiles',
                subtitle: '$error',
              ),
              data: (profiles) {
                if (profiles.isEmpty) {
                  return EmptyStateView(
                    mood: MascotMood.happy,
                    title: 'No learner profiles yet',
                    subtitle:
                        'Add a profile to start learning English offline.',
                    actionLabel: 'ADD LEARNER PROFILE',
                    onAction: () =>
                        unawaited(_showAddProfileDialog(context, ref)),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                  itemCount: profiles.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final profile = profiles[index];
                    final isActive = activeProfile?.id == profile.id;
                    final nativeLang = SupportedLanguage.fromCode(
                      profile.nativeLanguage,
                    );

                    return _ProfileCard(
                      key: Key('profile_tile_${profile.id}'),
                      profile: profile,
                      nativeLang: nativeLang,
                      isActive: isActive,
                      canDelete: profiles.length > 1,
                      onSelect: () async {
                        await ref
                            .read(profileActionsProvider)
                            .switchProfile(profile.id);
                        if (!context.mounted) {
                          return;
                        }
                        FluentoToast.show(
                          context,
                          message: 'Switched to ${profile.name}',
                        );
                      },
                      onDelete: () => unawaited(
                        _confirmDelete(context, ref, profile, textTheme),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              child: ChunkyButton(
                key: const Key('add_learner_profile_button'),
                label: 'ADD LEARNER PROFILE',
                icon: Icons.person_add_alt_1_rounded,
                onPressed: () => unawaited(_showAddProfileDialog(context, ref)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
    TextTheme textTheme,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Delete ${profile.name}?', style: textTheme.titleLarge),
          content: const Text(
            'This permanently removes this local profile and its offline '
            'progress on this device.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('CANCEL'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('DELETE'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref.read(profileActionsProvider).deleteProfile(profile.id);
    }
  }

  Future<void> _showAddProfileDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final createdProfile = await showDialog<Profile>(
      context: context,
      builder: (dialogContext) => const _AddProfileDialog(),
    );

    if (createdProfile != null && context.mounted) {
      FluentoToast.show(context, message: 'Welcome, ${createdProfile.name}!');
    }
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.nativeLang,
    required this.isActive,
    required this.canDelete,
    required this.onSelect,
    required this.onDelete,
    super.key,
  });

  final Profile profile;
  final SupportedLanguage nativeLang;
  final bool isActive;
  final bool canDelete;
  final VoidCallback onSelect;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: isActive,
      label:
          '${profile.name}, CEFR ${profile.levelCefr}, '
          '${nativeLang.englishName}${isActive ? ', active' : ''}',
      child: InkWell(
        onTap: onSelect,
        borderRadius: AppRadii.lgAll,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isActive
                ? palette.primary.withValues(alpha: 0.1)
                : palette.surfaceElevated,
            borderRadius: AppRadii.lgAll,
            border: Border.all(
              color: isActive ? palette.primary : palette.border,
              width: 2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 24,
                  backgroundColor: isActive ? palette.primary : palette.border,
                  child: Text(
                    profile.name.isNotEmpty
                        ? profile.name[0].toUpperCase()
                        : 'L',
                    style: textTheme.titleLarge?.copyWith(
                      color: isActive ? Colors.white : palette.textStrong,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        profile.name,
                        style: textTheme.titleMedium?.copyWith(
                          color: palette.textStrong,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
                        children: <Widget>[
                          _InfoBadge(
                            label: profile.levelCefr,
                            background: palette.primary.withValues(alpha: 0.15),
                            foreground: palette.primaryDark,
                          ),
                          _InfoBadge(
                            label:
                                '${nativeLang.flagEmoji} '
                                '${nativeLang.nativeName}',
                            background: palette.surface,
                            foreground: palette.textStrong,
                            languageCode: nativeLang.code,
                          ),
                          _InfoBadge(
                            label: '${profile.dailyGoalXp} XP/day',
                            background: palette.warningTint,
                            foreground: palette.warningDark,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isActive)
                  Icon(
                    Icons.check_circle_rounded,
                    key: const Key('active_profile_checkmark'),
                    color: palette.primary,
                    size: 28,
                  )
                else if (canDelete)
                  IconButton(
                    tooltip: 'Delete profile',
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: palette.muted,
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

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.label,
    required this.background,
    required this.foreground,
    this.languageCode = 'en',
  });

  final String label;
  final Color background;
  final Color foreground;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.xs,
          vertical: 2,
        ),
        child: BidiText(
          label,
          languageCode: languageCode,
          style: AppTypography.forLanguage(
            languageCode,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: foreground,
          ),
        ),
      ),
    );
  }
}

class _AddProfileDialog extends ConsumerStatefulWidget {
  const _AddProfileDialog();

  @override
  ConsumerState<_AddProfileDialog> createState() => _AddProfileDialogState();
}

class _AddProfileDialogState extends ConsumerState<_AddProfileDialog> {
  final TextEditingController _nameController = TextEditingController();
  SupportedLanguage _nativeLang = SupportedLanguage.ur;
  bool _useNativeUi = false;
  int _dailyGoalXp = 20;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final profile = await ref
          .read(profileActionsProvider)
          .createProfile(
            name: _nameController.text.trim().isEmpty
                ? 'Learner'
                : _nameController.text.trim(),
            nativeLanguage: _nativeLang.code,
            uiLanguage: _useNativeUi ? _nativeLang.code : 'en',
            dailyGoalXp: _dailyGoalXp,
            onboardingComplete: true,
          );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(profile);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: const Text('Add Learner Profile'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              key: const Key('add_profile_name_field'),
              controller: _nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Learner Name',
                hintText: 'e.g., Fatima, Bilal',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Native Language', style: textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final lang in SupportedLanguage.nativeLanguages)
                  ChoiceChip(
                    label: Text('${lang.flagEmoji} ${lang.englishName}'),
                    selected: _nativeLang == lang,
                    onSelected: (_) => setState(() => _nativeLang = lang),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Use ${_nativeLang.nativeName} UI',
                style: textTheme.bodyMedium,
              ),
              value: _useNativeUi,
              onChanged: (value) => setState(() => _useNativeUi = value),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('Daily Goal', style: textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              children: <Widget>[
                for (final xp in const <int>[10, 20, 30, 50])
                  ChoiceChip(
                    label: Text('$xp XP'),
                    selected: _dailyGoalXp == xp,
                    onSelected: (_) => setState(() => _dailyGoalXp = xp),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('CANCEL'),
        ),
        FilledButton(
          key: const Key('confirm_add_profile_button'),
          onPressed: _saving ? null : _submit,
          child: const Text('CREATE'),
        ),
      ],
    );
  }
}
