import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/ad_service.dart';
import 'router/app_router.dart';
import 'state/pro_provider.dart';
import 'state/providers.dart';
import 'state/subscription_provider.dart';
import 'theme/app_theme.dart';

class PdflyApp extends ConsumerStatefulWidget {
  const PdflyApp({super.key});

  @override
  ConsumerState<PdflyApp> createState() => _PdflyAppState();
}

class _PdflyAppState extends ConsumerState<PdflyApp> {
  AppLifecycleListener? _lifecycleListener;
  bool _wasBackgrounded = false;

  @override
  void initState() {
    super.initState();
    // Start the store purchase listener and entitlement sync immediately so
    // renewals, restored subscriptions and pending purchases update Pro even
    // before the paywall is opened.
    ref.read(subscriptionProvider);
    _lifecycleListener = AppLifecycleListener(
      onHide: () => _wasBackgrounded = true,
      onPause: () => _wasBackgrounded = true,
      onResume: () {
        ref.read(subscriptionProvider.notifier).refreshEntitlement();
        if (_wasBackgrounded) {
          _wasBackgrounded = false;
          _maybeShowAppOpenAd(waitForLoad: false);
        }
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initAdsAndShowAppOpen());
    });
  }

  Future<void> _initAdsAndShowAppOpen() async {
    await AdService.gatherConsentAndInitialize();
    _maybeShowAppOpenAd(waitForLoad: true);
  }

  void _maybeShowAppOpenAd({required bool waitForLoad}) {
    if (!mounted) return;
    unawaited(
      AdService.showAppOpenAdIfAvailable(
        isPro: ref.read(proProvider).isPro,
        waitForLoad: waitForLoad,
      ),
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'PDFly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
