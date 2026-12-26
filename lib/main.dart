import 'dart:async';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/design/theme/app_personalization_provider.dart';
import 'core/design/theme/app_theme.dart';
import 'core/design/theme/glass_quality_provider.dart';
import 'core/design/theme/theme_provider.dart';
import 'core/router/app_router.dart';
import 'core/config/supabase_config.dart';
import 'core/services/monitoring_service.dart';
import 'core/services/memory_manager_service.dart';
import 'core/tutorials/interactive_tour_overlay.dart';
import 'features/import/presentation/providers/import_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MemoryManagerService.instance.init();
  CrashMonitoringService.instance.init();

  if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final supabaseUrl = SupabaseConfig.isConfigured
      ? SupabaseConfig.url
      : 'https://placeholder.supabase.co';
  final supabaseAnonKey = SupabaseConfig.isConfigured
      ? SupabaseConfig.anonKey
      : 'placeholder-anon-key';

  try {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey, // ignore: deprecated_member_use
    ).timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('[Main] Supabase init warning (offline/local fallback): $e');
  }

  runApp(
    const ProviderScope(
      child: StudyVaultApp(),
    ),
  );
}

/// Global scroll behavior providing authentic iOS bouncy rubber-band physics across all platforms.
class AppScrollBehavior extends CupertinoScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }
}

class StudyVaultApp extends ConsumerStatefulWidget {
  const StudyVaultApp({super.key});

  @override
  ConsumerState<StudyVaultApp> createState() => _StudyVaultAppState();
}

class _StudyVaultAppState extends ConsumerState<StudyVaultApp> {
  StreamSubscription? _shareSubscription;

  @override
  void initState() {
    super.initState();
    AnalyticsService.instance.logEvent(AnalyticsService.appLaunch);
    _initShareReceiver();
  }

  void _openImportAfterSplash() {
    if (!mounted) return;
    final router = ref.read(appRouterProvider);
    Future<void> tryNavigate([int attempt = 0]) async {
      if (!mounted) return;
      final loc = router.routerDelegate.currentConfiguration.uri.path;
      // Wait for /splash to resolve authentication/guest routing.
      if (loc == '/splash' && attempt < 15) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        return tryNavigate(attempt + 1);
      }
      // Don't hijack /welcome before the user picks Sign In or Guest Mode.
      if (loc == '/welcome' || loc == '/login' || loc == '/signup') {
        return;
      }
      if (loc != '/import') {
        router.push('/import');
      }
    }

    tryNavigate();
  }

  void _initShareReceiver() {
    final shareService = ref.read(incomingShareServiceProvider);

    // 1. Listen for incoming runtime shares (when app is already running or backgrounded)
    _shareSubscription = shareService.incomingShareStream.listen((items) {
      if (items.isNotEmpty && mounted) {
        ref.read(importProvider.notifier).stageItems(items);
        _openImportAfterSplash();
      }
    });

    // 2. Check for cold-start share (when app was launched from Android Share Target / Open With)
    Future.microtask(() async {
      final initialItems = await shareService.getInitialSharedItems();
      if (initialItems != null && initialItems.isNotEmpty && mounted) {
        await ref.read(importProvider.notifier).stageItems(initialItems);
        _openImportAfterSplash();
      }
    });
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final glassQuality = ref.watch(glassQualityProvider);
    final personalization = ref.watch(appPersonalizationProvider);

    return MaterialApp.router(
      title: 'Study Vault',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightThemeWith(personalization.accent),
      darkTheme: AppTheme.darkThemeWith(personalization.accent),
      themeMode: themeMode,
      scrollBehavior: const AppScrollBehavior(),
      routerConfig: router,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(personalization.textScale.factor),
          ),
          child: GlassQualityScope(
            quality: glassQuality,
            child: PersonalizationScope(
              personalization: personalization,
              child: InteractiveTourOverlay(
                onNavigate: (route) => router.go(route),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
    );
  }
}
