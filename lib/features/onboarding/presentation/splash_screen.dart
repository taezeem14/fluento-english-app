import 'dart:async';

import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Branded Fluento boot splash screen that seeds the offline curriculum pack
/// idempotently, restores persisted settings/profiles, and routes to either
/// `/onboarding` or `/home`.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  String _statusText = 'Preparing offline lessons...';

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    final logger = ref.read(appLoggerProvider);
    try {
      await ref.read(contentSeedServiceProvider).seedFromBundle();
    } on Object catch (error, stackTrace) {
      logger.error(
        'Content seed failed during splash bootstrap',
        tag: 'SPLASH',
        error: error,
        stackTrace: stackTrace,
      );
    }

    if (!mounted) {
      return;
    }
    setState(() => _statusText = 'Loading your learner profile...');

    try {
      await ref.read(profileActionsProvider).loadPersistedSettings();
    } on Object catch (error, stackTrace) {
      logger.error(
        'Failed loading persisted settings during splash',
        tag: 'SPLASH',
        error: error,
        stackTrace: stackTrace,
      );
    }

    if (!mounted) {
      return;
    }

    final profileDao = ref.read(profileDaoProvider);
    final profiles = await profileDao.getAllProfiles();
    final activeId = ref.read(activeProfileIdProvider);

    final activeProfile = profiles.isEmpty
        ? null
        : profiles.firstWhere(
            (p) => p.id == activeId,
            orElse: () => profiles.first,
          );

    if (!mounted) {
      return;
    }

    if (activeProfile != null && activeProfile.onboardingComplete) {
      context.go(AppRoutes.home);
    } else {
      context.go(AppRoutes.onboarding);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[AppColors.primary, AppColors.primaryDark],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpacing.xl),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const MascotView(
                    mood: MascotMood.happy,
                    size: 148,
                    semanticsLabel: 'Bolt waving hello on Fluento splash',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Fluento',
                    style: textTheme.displayLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  BidiText(
                    'انگریزی سیکھیں، آسانی سے',
                    languageCode: 'ur',
                    textAlign: TextAlign.center,
                    style: AppTypography.forLanguage(
                      'ur',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.95),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _statusText,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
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
