import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/hearts_engine.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gem Shop displaying Streak Freezes, Heart Refills, Weekend Amulet,
/// collectible Bolt Mascot Outfits, and Accent Themes.
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final isUrduUi = uiLang == 'ur';

    final wallet = ref.watch(gemsWalletProvider).valueOrNull;
    final hearts = ref.watch(heartsSnapshotProvider).valueOrNull;
    final equippedOutfit = ref.watch(equippedMascotOutfitProvider);
    final selectedTheme =
        ref.watch(selectedThemeAccentProvider).valueOrNull ?? 'default';

    final gems = wallet?.balance ?? 0;
    final freezes = wallet?.freezesAvailable ?? 0;
    final hasAmulet = wallet?.weekendAmulet ?? false;
    final ownedOutfits = decodeOwnedOutfits(wallet?.ownedOutfitsJson);
    final ownedThemes = decodeOwnedThemes(wallet?.ownedThemesJson);

    final actions = ref.read(gamificationActionsProvider);
    final sfx = ref.read(sfxServiceProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(isUrduUi ? 'جواہرات کی دکان' : 'Gem Shop'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
            child: Center(
              child: GemCounter(key: const Key('shop_gem_balance'), gems: gems),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          // Hero Banner with Bolt
          ExerciseCard(
            backgroundColor: palette.primary.withValues(alpha: 0.08),
            borderColor: palette.primary.withValues(alpha: 0.4),
            child: Row(
              children: <Widget>[
                MascotView(
                  mood: MascotMood.happy,
                  outfit: equippedOutfit,
                  size: 84,
                  semanticsLabel: 'Bolt wearing ${equippedOutfit.name} outfit',
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isUrduUi
                            ? 'اپنے جواہرات خرچ کریں'
                            : 'Power-Ups & Bolt Gear',
                        style: textTheme.titleLarge?.copyWith(
                          color: palette.textStrong,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      BidiText(
                        nativeLang == 'ur'
                            ? 'اسٹریک فریز، دل اور بولٹ کے نئے ملبوسات حاصل کریں۔'
                            : 'Protect your streak and customize Bolt offline.',
                        languageCode: nativeLang == 'ur' ? 'ur' : 'en',
                        style: AppTypography.forLanguage(
                          nativeLang == 'ur' ? 'ur' : 'en',
                          fontSize: 14,
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      GemCounter(gems: gems),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Power-Ups Section
          Text(
            isUrduUi ? 'پاور اپس' : 'Power-Ups',
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.sm),

          // Streak Freeze Card
          _PowerUpShopCard(
            cardKey: const Key('shop_freeze_card'),
            buttonKey: const Key('shop_buy_freeze_button'),
            icon: Icons.ac_unit_rounded,
            iconColor: palette.primary,
            iconBg: palette.primary.withValues(alpha: 0.14),
            title: isUrduUi ? 'اسٹریک فریز' : 'Streak Freeze',
            subtitleUr: 'ایک دن کی غیر حاضری پر بھی آپ کا تسلسل محفوظ رہے گا۔',
            statusText: '$freezes / ${StreakEngine.maxFreezes} equipped',
            price: ShopPrices.streakFreeze,
            buttonLabel: freezes >= StreakEngine.maxFreezes
                ? 'MAXED (2/2)'
                : 'BUY (${ShopPrices.streakFreeze})',
            canBuy:
                gems >= ShopPrices.streakFreeze &&
                freezes < StreakEngine.maxFreezes,
            onPressed: () async {
              final ok = await actions.buyStreakFreeze();
              if (!context.mounted) {
                return;
              }
              if (ok) {
                unawaited(sfx.play(SfxType.celebrate));
                FluentoToast.show(
                  context,
                  message: 'Streak Freeze equipped! (${freezes + 1}/2)',
                );
              } else {
                unawaited(sfx.play(SfxType.wrong));
                FluentoToast.show(
                  context,
                  message: 'Need ${ShopPrices.streakFreeze} gems or under max.',
                  isError: true,
                );
              }
            },
          ),
          const SizedBox(height: AppSpacing.sm),

          // Heart Refill Card
          _PowerUpShopCard(
            cardKey: const Key('shop_heart_refill_card'),
            buttonKey: const Key('shop_buy_heart_refill_button'),
            icon: Icons.favorite_rounded,
            iconColor: palette.error,
            iconBg: palette.errorTint,
            title: isUrduUi ? 'دل مکمل بھریں' : 'Full Heart Refill',
            subtitleUr: 'بغیر انتظار کیے فوری طور پر پورے 5 دل حاصل کریں۔',
            statusText: hearts == null
                ? '5 / ${HeartsEngine.defaultMaxHearts} hearts'
                : hearts.isUnlimited
                ? 'Unlimited hearts active'
                : '${hearts.hearts} / ${hearts.maxHearts} hearts',
            price: ShopPrices.heartRefill,
            buttonLabel: (hearts?.isFull ?? true)
                ? 'HEARTS FULL'
                : 'REFILL (${ShopPrices.heartRefill})',
            canBuy: gems >= ShopPrices.heartRefill && !(hearts?.isFull ?? true),
            onPressed: () async {
              final ok = await actions.buyHeartRefill();
              if (!context.mounted) {
                return;
              }
              if (ok) {
                unawaited(sfx.play(SfxType.celebrate));
                FluentoToast.show(context, message: 'Hearts refilled to 5/5!');
              } else {
                unawaited(sfx.play(SfxType.wrong));
                FluentoToast.show(
                  context,
                  message: 'Could not refill hearts.',
                  isError: true,
                );
              }
            },
          ),
          const SizedBox(height: AppSpacing.sm),

          // Weekend Amulet Card
          _PowerUpShopCard(
            cardKey: const Key('shop_amulet_card'),
            buttonKey: const Key('shop_buy_amulet_button'),
            icon: Icons.shield_rounded,
            iconColor: palette.purple,
            iconBg: palette.purple.withValues(alpha: 0.16),
            title: isUrduUi ? 'ویک اینڈ تعویذ' : 'Weekend Amulet',
            subtitleUr:
                'ہفتہ اور اتوار کو آپ کا تسلسل خودکار طور پر محفوظ رہتا ہے۔',
            statusText: hasAmulet ? 'Active on weekends' : 'Not owned',
            price: ShopPrices.weekendAmulet,
            buttonLabel: hasAmulet
                ? 'ACTIVE'
                : 'BUY (${ShopPrices.weekendAmulet})',
            canBuy: gems >= ShopPrices.weekendAmulet && !hasAmulet,
            onPressed: () async {
              final ok = await actions.buyWeekendAmulet();
              if (!context.mounted) {
                return;
              }
              if (ok) {
                unawaited(sfx.play(SfxType.celebrate));
                FluentoToast.show(
                  context,
                  message: 'Weekend Amulet activated!',
                );
              } else {
                unawaited(sfx.play(SfxType.wrong));
                FluentoToast.show(
                  context,
                  message: 'Need ${ShopPrices.weekendAmulet} gems.',
                  isError: true,
                );
              }
            },
          ),

          const SizedBox(height: AppSpacing.xl),

          // Bolt Mascot Outfits Section
          Text(
            isUrduUi ? 'بولٹ کے ملبوسات' : 'Bolt Mascot Outfits',
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Collect outfits and dress up Bolt across your learning journey.',
            style: textTheme.bodySmall?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: AppSpacing.sm),

          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 520 ? 3 : 2;
              final cardWidth =
                  (constraints.maxWidth - (cols - 1) * AppSpacing.sm) / cols;

              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  for (final item in kMascotOutfitCatalog)
                    Builder(
                      builder: (context) {
                        final isOwned = ownedOutfits.contains(item.outfit.name);
                        final isEquipped = equippedOutfit == item.outfit;
                        final canAfford = gems >= item.cost;

                        return SizedBox(
                          width: cardWidth,
                          child: Semantics(
                            label:
                                '${item.name}, ${item.cost} gems, '
                                '${isEquipped
                                    ? 'equipped'
                                    : isOwned
                                    ? 'owned'
                                    : 'locked'}',
                            child: ExerciseCard(
                              key: Key('outfit_card_${item.outfit.name}'),
                              padding: const EdgeInsetsDirectional.all(
                                AppSpacing.sm,
                              ),
                              borderColor: isEquipped
                                  ? palette.primary
                                  : isOwned
                                  ? palette.success.withValues(alpha: 0.5)
                                  : palette.border,
                              backgroundColor: isEquipped
                                  ? palette.primary.withValues(alpha: 0.06)
                                  : palette.surfaceElevated,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Center(
                                    child: MascotView(
                                      mood: isEquipped
                                          ? MascotMood.celebrating
                                          : MascotMood.idle,
                                      outfit: item.outfit,
                                      size: 80,
                                      animate: false,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    item.name,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall?.copyWith(
                                      color: palette.textStrong,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  BidiText(
                                    item.nameUr,
                                    languageCode: 'ur',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.forLanguage(
                                      'ur',
                                      fontSize: 12,
                                      color: palette.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  ChunkyButton(
                                    key: Key(
                                      'outfit_action_${item.outfit.name}',
                                    ),
                                    minHeight: 48,
                                    padding:
                                        const EdgeInsetsDirectional.symmetric(
                                          horizontal: AppSpacing.sm,
                                          vertical: AppSpacing.xs,
                                        ),
                                    variant: isEquipped
                                        ? ChunkyButtonVariant.success
                                        : isOwned
                                        ? ChunkyButtonVariant.secondary
                                        : ChunkyButtonVariant.primary,
                                    label: isEquipped
                                        ? 'EQUIPPED'
                                        : isOwned
                                        ? 'EQUIP'
                                        : 'BUY ${item.cost}',
                                    icon: isEquipped
                                        ? Icons.check_rounded
                                        : isOwned
                                        ? Icons.checkroom_rounded
                                        : Icons.diamond_rounded,
                                    onPressed: isEquipped
                                        ? null
                                        : isOwned
                                        ? () async {
                                            final ok = await actions
                                                .equipMascotOutfit(item.outfit);
                                            if (!context.mounted) {
                                              return;
                                            }
                                            if (ok) {
                                              unawaited(
                                                sfx.play(SfxType.levelUp),
                                              );
                                              FluentoToast.show(
                                                context,
                                                message:
                                                    '${item.name} equipped!',
                                              );
                                            }
                                          }
                                        : canAfford
                                        ? () async {
                                            final ok = await actions
                                                .buyMascotOutfit(
                                                  item.outfit,
                                                  item.cost,
                                                );
                                            if (!context.mounted) {
                                              return;
                                            }
                                            if (ok) {
                                              unawaited(
                                                sfx.play(SfxType.celebrate),
                                              );
                                              FluentoToast.show(
                                                context,
                                                message:
                                                    'Unlocked ${item.name}!',
                                              );
                                            }
                                          }
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),

          const SizedBox(height: AppSpacing.xl),

          // Accent Themes Section
          Text(
            isUrduUi ? 'رنگ اور تھیمز' : 'Accent Themes',
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.sm),

          for (final themeItem in kThemeAccentCatalog) ...<Widget>[
            _AccentThemeRow(
              item: themeItem,
              isOwned: ownedThemes.contains(themeItem.id),
              isSelected: selectedTheme == themeItem.id,
              canAfford: gems >= themeItem.cost,
              onBuy: () async {
                final ok = await actions.buyThemeAccent(
                  themeItem.id,
                  themeItem.cost,
                );
                if (!context.mounted) {
                  return;
                }
                if (ok) {
                  unawaited(sfx.play(SfxType.celebrate));
                  FluentoToast.show(
                    context,
                    message: '${themeItem.name} theme unlocked & active!',
                  );
                }
              },
              onEquip: () async {
                final ok = await actions.equipThemeAccent(themeItem.id);
                if (!context.mounted) {
                  return;
                }
                if (ok) {
                  unawaited(sfx.play(SfxType.tap));
                  FluentoToast.show(
                    context,
                    message: '${themeItem.name} theme selected!',
                  );
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _PowerUpShopCard extends StatelessWidget {
  const _PowerUpShopCard({
    required this.cardKey,
    required this.buttonKey,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitleUr,
    required this.statusText,
    required this.price,
    required this.buttonLabel,
    required this.canBuy,
    required this.onPressed,
  });

  final Key cardKey;
  final Key buttonKey;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitleUr;
  final String statusText;
  final int price;
  final String buttonLabel;
  final bool canBuy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: '$title, $statusText, costs $price gems',
      child: ExerciseCard(
        key: cardKey,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: AppRadii.mdAll,
              ),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(icon, color: iconColor, size: 30),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(title, style: textTheme.titleMedium),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: AppRadii.pillAll,
                          border: Border.all(color: palette.border),
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 2,
                          ),
                          child: Text(
                            statusText,
                            style: textTheme.labelSmall?.copyWith(
                              color: palette.textStrong,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  BidiText(
                    subtitleUr,
                    languageCode: 'ur',
                    style: AppTypography.forLanguage(
                      'ur',
                      fontSize: 13,
                      color: palette.muted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ChunkyButton(
                      key: buttonKey,
                      label: buttonLabel,
                      icon: Icons.diamond_rounded,
                      isFullWidth: false,
                      minHeight: 48,
                      variant: canBuy
                          ? ChunkyButtonVariant.primary
                          : ChunkyButtonVariant.secondary,
                      onPressed: canBuy ? onPressed : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentThemeRow extends StatelessWidget {
  const _AccentThemeRow({
    required this.item,
    required this.isOwned,
    required this.isSelected,
    required this.canAfford,
    required this.onBuy,
    required this.onEquip,
  });

  final ThemeAccentCatalogItem item;
  final bool isOwned;
  final bool isSelected;
  final bool canAfford;
  final VoidCallback onBuy;
  final VoidCallback onEquip;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: '${item.name} theme, ${item.cost} gems',
      child: ExerciseCard(
        key: Key('theme_card_${item.id}'),
        borderColor: isSelected ? item.accentColor : palette.border,
        child: Row(
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: item.accentColor,
                shape: BoxShape.circle,
                border: Border.all(color: palette.onAccent, width: 2),
              ),
              child: const SizedBox(width: 40, height: 40),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(item.name, style: textTheme.titleSmall),
                  BidiText(
                    item.nameUr,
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
            const SizedBox(width: AppSpacing.sm),
            ChunkyButton(
              key: Key('theme_action_${item.id}'),
              isFullWidth: false,
              minHeight: 48,
              variant: isSelected
                  ? ChunkyButtonVariant.success
                  : isOwned
                  ? ChunkyButtonVariant.secondary
                  : ChunkyButtonVariant.primary,
              label: isSelected
                  ? 'ACTIVE'
                  : isOwned
                  ? 'USE'
                  : '${item.cost} 💎',
              onPressed: isSelected
                  ? null
                  : isOwned
                  ? onEquip
                  : canAfford
                  ? onBuy
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
