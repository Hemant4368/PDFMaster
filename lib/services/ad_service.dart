import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Live AdMob unit IDs for PDFly.
class AdConfig {
  static const appId = 'ca-app-pub-9330394861858238~7200555989';
  static const bannerAdUnitId = 'ca-app-pub-9330394861858238/9215225679';
  static const interstitialAdUnitId = 'ca-app-pub-9330394861858238/4890087412';
  static const appOpenAdUnitId = 'ca-app-pub-9330394861858238/5288423101';
  static const rewardedAdUnitId = 'ca-app-pub-9330394861858238/1372422800';
}

enum RewardedAdResult { rewarded, dismissed, unavailable, failed }

/// Owns AdMob startup and the full-screen ad lifecycles.
class AdService {
  AdService._();

  static const _interstitialCooldown = Duration(minutes: 3);
  static const _loadTimeout = Duration(seconds: 8);
  static const _appOpenCooldown = Duration(seconds: 30);
  static const _appOpenExpiry = Duration(hours: 4);

  static bool _initialized = false;
  static bool _initializing = false;
  static bool _consentFlowRunning = false;
  static bool _fullScreenAdShowing = false;

  static final ValueNotifier<bool> initializedNotifier = ValueNotifier<bool>(
    false,
  );

  static RewardAdState _rewarded = const RewardAdState();
  static InterstitialAdState _interstitial = const InterstitialAdState();
  static AppOpenAdState _appOpen = const AppOpenAdState();
  static DateTime? _lastInterstitialShownAt;
  static DateTime? _lastAppOpenShownAt;

  static bool get isInitialized => _initialized;

  /// Requests UMP consent (GDPR/EEA), asks iOS ATT permission, and initializes
  /// MobileAds. Safe to call after the first frame is mounted.
  static Future<void> gatherConsentAndInitialize() async {
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) return;
    if (_initialized || _consentFlowRunning) return;
    _consentFlowRunning = true;
    try {
      await _gatherUmpConsent().timeout(
        const Duration(seconds: 15),
        onTimeout: () {},
      );
      await _requestTrackingAuthorizationIfNeeded().timeout(
        const Duration(seconds: 30),
        onTimeout: () {},
      );
    } catch (error) {
      debugPrint('Ad consent flow failed: $error');
    } finally {
      _consentFlowRunning = false;
    }
    await initialize();
  }

  static Future<void> _gatherUmpConsent() async {
    final completer = Completer<void>();
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () async {
          try {
            final available = await ConsentInformation.instance
                .isConsentFormAvailable();
            final status = await ConsentInformation.instance.getConsentStatus();
            if (available && status == ConsentStatus.required) {
              await _showConsentForm();
            }
          } catch (error) {
            debugPrint('UMP consent form check failed: $error');
          } finally {
            if (!completer.isCompleted) completer.complete();
          }
        },
        (error) {
          debugPrint('UMP consent info update failed: ${error.message}');
          if (!completer.isCompleted) completer.complete();
        },
      );
    } catch (error) {
      debugPrint('UMP consent request failed: $error');
      if (!completer.isCompleted) completer.complete();
    }
    return completer.future;
  }

  static Future<void> _showConsentForm() {
    final completer = Completer<void>();
    ConsentForm.loadConsentForm(
      (form) {
        form.show((formError) {
          if (formError != null) {
            debugPrint('UMP consent form error: ${formError.message}');
          }
          unawaited(form.dispose());
          if (!completer.isCompleted) completer.complete();
        });
      },
      (formError) {
        debugPrint('UMP consent form load failed: ${formError.message}');
        if (!completer.isCompleted) completer.complete();
      },
    );
    return completer.future;
  }

  static Future<void> _requestTrackingAuthorizationIfNeeded() async {
    if (!Platform.isIOS) return;
    try {
      const channel = MethodChannel('com.pdfly/native');
      await channel.invokeMethod<Map>('requestTrackingAuthorization');
    } catch (error) {
      debugPrint('ATT authorization request skipped: $error');
    }
  }

  /// Initializes the Mobile Ads SDK and preloads the first ads.
  ///
  /// Safe to call more than once. Failures are logged and never block app start.
  static Future<void> initialize() async {
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) return;
    if (_initialized || _initializing) return;
    _initializing = true;
    try {
      await MobileAds.instance.initialize();
      _initialized = true;
      initializedNotifier.value = true;
      debugPrint(
        'AdMob initialized with live IDs '
        '(app: ${AdConfig.appId}, banner: ${AdConfig.bannerAdUnitId}, '
        'interstitial: ${AdConfig.interstitialAdUnitId}, '
        'appOpen: ${AdConfig.appOpenAdUnitId}, '
        'rewarded: ${AdConfig.rewardedAdUnitId}).',
      );
    } catch (error) {
      debugPrint('AdMob initialization failed: $error');
    } finally {
      _initializing = false;
    }
    if (_initialized) {
      unawaited(loadRewardedAd());
      unawaited(loadInterstitialAd());
      unawaited(loadAppOpenAd());
    }
  }

  /// Starts loading a rewarded ad if one is not already ready or loading.
  static Future<void> loadRewardedAd() {
    final state = _rewarded;
    if (!_initialized || state.ad != null) return Future.value();
    if (state.completer != null) return state.completer!.future;

    final completer = Completer<void>();
    _rewarded = _rewarded.copyWith(completer: completer);

    try {
      RewardedAd.load(
        adUnitId: AdConfig.rewardedAdUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            debugPrint('Rewarded ad loaded.');
            _rewarded = RewardAdState(ad: ad);
            if (!completer.isCompleted) completer.complete();
          },
          onAdFailedToLoad: (error) {
            _rewarded = const RewardAdState();
            debugPrint('Rewarded ad failed to load: ${error.message}');
            if (!completer.isCompleted) completer.complete();
          },
        ),
      ).catchError((Object error) {
        _rewarded = const RewardAdState();
        debugPrint('Rewarded ad failed to load: $error');
        if (!completer.isCompleted) completer.complete();
      });
    } catch (error) {
      _rewarded = const RewardAdState();
      debugPrint('Rewarded ad failed to load: $error');
      if (!completer.isCompleted) completer.complete();
    }
    return completer.future;
  }

  /// Shows a rewarded ad and completes once the full-screen ad closes.
  static Future<RewardedAdResult> showRewardedAd() async {
    if (!_initialized) return RewardedAdResult.unavailable;

    if (_rewarded.ad == null) {
      try {
        await loadRewardedAd().timeout(_loadTimeout);
      } catch (_) {
        // Timed out: treat as unavailable, loading may still finish later.
      }
    }

    final ad = _rewarded.ad;
    if (ad == null) return RewardedAdResult.unavailable;
    _rewarded = const RewardAdState();
    _fullScreenAdShowing = true;

    final completer = Completer<RewardedAdResult>();
    var earnedReward = false;
    var disposed = false;

    void disposeAd() {
      if (disposed) return;
      disposed = true;
      ad.dispose();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (ad) {
        debugPrint('Rewarded ad shown.');
      },
      onAdDismissedFullScreenContent: (ad) {
        _fullScreenAdShowing = false;
        disposeAd();
        unawaited(loadRewardedAd());
        if (!completer.isCompleted) {
          completer.complete(
            earnedReward
                ? RewardedAdResult.rewarded
                : RewardedAdResult.dismissed,
          );
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _fullScreenAdShowing = false;
        disposeAd();
        unawaited(loadRewardedAd());
        debugPrint('Rewarded ad failed to show: ${error.message}');
        if (!completer.isCompleted) {
          completer.complete(RewardedAdResult.failed);
        }
      },
    );

    try {
      await ad.show(
        onUserEarnedReward: (ad, reward) {
          earnedReward = true;
          debugPrint('User earned reward: ${reward.amount} ${reward.type}');
        },
      );
    } catch (error) {
      _fullScreenAdShowing = false;
      disposeAd();
      unawaited(loadRewardedAd());
      debugPrint('Rewarded ad failed to show: $error');
      if (!completer.isCompleted) {
        completer.complete(RewardedAdResult.failed);
      }
    }

    return completer.future;
  }

  /// Starts loading an interstitial if one is not already ready or loading.
  static Future<void> loadInterstitialAd() {
    final state = _interstitial;
    if (!_initialized || state.ad != null) return Future.value();
    if (state.completer != null) return state.completer!.future;

    final completer = Completer<void>();
    _interstitial = _interstitial.copyWith(completer: completer);

    try {
      InterstitialAd.load(
        adUnitId: AdConfig.interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            debugPrint('Interstitial ad loaded.');
            _interstitial = InterstitialAdState(ad: ad);
            if (!completer.isCompleted) completer.complete();
          },
          onAdFailedToLoad: (error) {
            _interstitial = const InterstitialAdState();
            debugPrint('Interstitial ad failed to load: ${error.message}');
            if (!completer.isCompleted) completer.complete();
          },
        ),
      ).catchError((Object error) {
        _interstitial = const InterstitialAdState();
        debugPrint('Interstitial ad failed to load: $error');
        if (!completer.isCompleted) completer.complete();
      });
    } catch (error) {
      _interstitial = const InterstitialAdState();
      debugPrint('Interstitial ad failed to load: $error');
      if (!completer.isCompleted) completer.complete();
    }
    return completer.future;
  }

  /// Shows an interstitial at a natural transition, respecting a 3 minute cap.
  ///
  /// Returns true only when an ad was actually shown and dismissed.
  static Future<bool> maybeShowInterstitial() async {
    if (!_initialized || _fullScreenAdShowing) return false;
    if (_interstitial.ad == null) {
      unawaited(loadInterstitialAd());
      return false;
    }

    final now = DateTime.now();
    final last = _lastInterstitialShownAt;
    if (last != null && now.difference(last) < _interstitialCooldown) {
      return false;
    }

    final ad = _interstitial.ad!;
    _interstitial = const InterstitialAdState();
    _lastInterstitialShownAt = now;
    _fullScreenAdShowing = true;

    final completer = Completer<bool>();
    var disposed = false;

    void disposeAd() {
      if (disposed) return;
      disposed = true;
      ad.dispose();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (ad) {
        debugPrint('Interstitial ad shown.');
      },
      onAdDismissedFullScreenContent: (ad) {
        _fullScreenAdShowing = false;
        disposeAd();
        unawaited(loadInterstitialAd());
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _fullScreenAdShowing = false;
        disposeAd();
        unawaited(loadInterstitialAd());
        debugPrint('Interstitial ad failed to show: ${error.message}');
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    try {
      await ad.show();
    } catch (error) {
      _fullScreenAdShowing = false;
      disposeAd();
      unawaited(loadInterstitialAd());
      debugPrint('Interstitial ad failed to show: $error');
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future;
  }

  /// Starts loading an app open ad if one is not already ready or loading.
  static Future<void> loadAppOpenAd() {
    final state = _appOpen;
    if (!_initialized || state.ad != null) return Future.value();
    if (state.completer != null) return state.completer!.future;

    final completer = Completer<void>();
    _appOpen = _appOpen.copyWith(completer: completer);

    try {
      AppOpenAd.load(
        adUnitId: AdConfig.appOpenAdUnitId,
        request: const AdRequest(),
        orientation: AppOpenAd.orientationPortrait,
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            debugPrint('App open ad loaded.');
            _appOpen = AppOpenAdState(ad: ad, loadedAt: DateTime.now());
            if (!completer.isCompleted) completer.complete();
          },
          onAdFailedToLoad: (error) {
            _appOpen = const AppOpenAdState();
            debugPrint('App open ad failed to load: ${error.message}');
            if (!completer.isCompleted) completer.complete();
          },
        ),
      ).catchError((Object error) {
        _appOpen = const AppOpenAdState();
        debugPrint('App open ad failed to load: $error');
        if (!completer.isCompleted) completer.complete();
      });
    } catch (error) {
      _appOpen = const AppOpenAdState();
      debugPrint('App open ad failed to load: $error');
      if (!completer.isCompleted) completer.complete();
    }
    return completer.future;
  }

  /// Shows a preloaded app open ad for free users when eligible.
  ///
  /// When [waitForLoad] is true (cold start), waits briefly for an in-flight
  /// load so the ad can be shown on launch. Returns true only when the ad was
  /// actually shown and dismissed.
  static Future<bool> showAppOpenAdIfAvailable({
    required bool isPro,
    bool waitForLoad = false,
  }) async {
    if (!_initialized || isPro || _fullScreenAdShowing) return false;

    var now = DateTime.now();
    final last = _lastAppOpenShownAt;
    if (last != null && now.difference(last) < _appOpenCooldown) {
      return false;
    }

    if (_appOpen.ad == null && waitForLoad) {
      try {
        await loadAppOpenAd().timeout(const Duration(seconds: 4));
      } catch (_) {
        // Timed out or failed; skip this launch and keep the app responsive.
      }
      if (!_initialized || isPro || _fullScreenAdShowing) return false;
      now = DateTime.now();
      final latest = _lastAppOpenShownAt;
      if (latest != null && now.difference(latest) < _appOpenCooldown) {
        return false;
      }
    }

    final state = _appOpen;
    final ad = state.ad;
    if (ad == null) {
      if (!waitForLoad) {
        unawaited(loadAppOpenAd());
      }
      return false;
    }

    final loadedAt = state.loadedAt;
    if (loadedAt != null && now.difference(loadedAt) > _appOpenExpiry) {
      ad.dispose();
      _appOpen = const AppOpenAdState();
      unawaited(loadAppOpenAd());
      return false;
    }

    _appOpen = const AppOpenAdState();
    _lastAppOpenShownAt = now;
    _fullScreenAdShowing = true;

    final completer = Completer<bool>();
    var disposed = false;

    void disposeAd() {
      if (disposed) return;
      disposed = true;
      ad.dispose();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<AppOpenAd>(
      onAdShowedFullScreenContent: (ad) {
        debugPrint('App open ad shown.');
      },
      onAdDismissedFullScreenContent: (ad) {
        _fullScreenAdShowing = false;
        disposeAd();
        unawaited(loadAppOpenAd());
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _fullScreenAdShowing = false;
        disposeAd();
        unawaited(loadAppOpenAd());
        debugPrint('App open ad failed to show: ${error.message}');
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    try {
      await ad.show();
    } catch (error) {
      _fullScreenAdShowing = false;
      disposeAd();
      unawaited(loadAppOpenAd());
      debugPrint('App open ad failed to show: $error');
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future;
  }
}

@immutable
class RewardAdState {
  const RewardAdState({this.ad, this.completer});
  final RewardedAd? ad;
  final Completer<void>? completer;

  RewardAdState copyWith({RewardedAd? ad, Completer<void>? completer}) {
    return RewardAdState(
      ad: ad ?? this.ad,
      completer: completer ?? this.completer,
    );
  }
}

@immutable
class InterstitialAdState {
  const InterstitialAdState({this.ad, this.completer});
  final InterstitialAd? ad;
  final Completer<void>? completer;

  InterstitialAdState copyWith({
    InterstitialAd? ad,
    Completer<void>? completer,
  }) {
    return InterstitialAdState(
      ad: ad ?? this.ad,
      completer: completer ?? this.completer,
    );
  }
}

@immutable
class AppOpenAdState {
  const AppOpenAdState({this.ad, this.completer, this.loadedAt});
  final AppOpenAd? ad;
  final Completer<void>? completer;
  final DateTime? loadedAt;

  AppOpenAdState copyWith({
    AppOpenAd? ad,
    Completer<void>? completer,
    DateTime? loadedAt,
  }) {
    return AppOpenAdState(
      ad: ad ?? this.ad,
      completer: completer ?? this.completer,
      loadedAt: loadedAt ?? this.loadedAt,
    );
  }
}
