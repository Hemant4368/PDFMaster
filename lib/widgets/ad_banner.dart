import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../app/state/pro_provider.dart';
import '../services/ad_service.dart';

/// Small anchored banner placed at the end of content.
///
/// Takes no space while loading, on load failure, or when Pro is active.
class AdBanner extends ConsumerStatefulWidget {
  const AdBanner({super.key});

  @override
  ConsumerState<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends ConsumerState<AdBanner> {
  BannerAd? _banner;
  bool _listeningForInit = false;

  @override
  void initState() {
    super.initState();
    _loadBanner();
  }

  void _onAdsInitialized() {
    if (!AdService.isInitialized || !mounted) return;
    _stopListeningForInit();
    _loadBanner();
  }

  void _stopListeningForInit() {
    if (!_listeningForInit) return;
    _listeningForInit = false;
    AdService.initializedNotifier.removeListener(_onAdsInitialized);
  }

  void _loadBanner() {
    if (!AdService.isInitialized) {
      if (!_listeningForInit) {
        _listeningForInit = true;
        AdService.initializedNotifier.addListener(_onAdsInitialized);
      }
      return;
    }

    late final BannerAd banner;
    var disposed = false;

    void disposeBanner() {
      if (disposed) return;
      disposed = true;
      banner.dispose();
    }

    banner = BannerAd(
      adUnitId: AdConfig.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            disposeBanner();
            return;
          }
          debugPrint('Banner ad loaded.');
          setState(() => _banner = banner);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner ad failed to load: ${error.message}');
          disposeBanner();
        },
      ),
    );
    unawaited(
      banner.load().catchError((Object error) {
        debugPrint('Banner ad failed to load: $error');
        disposeBanner();
      }),
    );
  }

  @override
  void dispose() {
    _stopListeningForInit();
    _banner?.dispose();
    _banner = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(proProvider).isPro) return const SizedBox.shrink();
    final banner = _banner;
    if (banner == null) return const SizedBox.shrink();
    return Center(
      child: SizedBox(width: 320, height: 50, child: AdWidget(ad: banner)),
    );
  }
}
