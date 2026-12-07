import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: FluentoApp()));
}

/// Root widget for Fluento — Offline-first English learning for Urdu speakers.
class FluentoApp extends ConsumerWidget {
  const FluentoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final themeMode = ref.watch(themeModeProvider);
    final reduceMotion = ref.watch(reduceMotionProvider);
    final language = SupportedLanguage.fromCode(uiLang);

    return MaterialApp.router(
      title: 'Fluento',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: AppTheme.light(languageCode: language.code),
      darkTheme: AppTheme.dark(languageCode: language.code),
      themeMode: themeMode,
      locale: Locale(language.code),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const <Locale>[
        Locale('en'),
        Locale('ur'),
        Locale('hi'),
        Locale('ar'),
        Locale('ps'),
        Locale('bn'),
      ],
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            disableAnimations: reduceMotion || mediaQuery.disableAnimations,
          ),
          child: Directionality(
            textDirection: language.textDirection,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
