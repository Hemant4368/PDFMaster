import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';

/// Pro is only active through an auto-renewing store subscription.
///
/// Rewarded videos no longer unlock Pro for 24 hours; they grant a one-time
/// use of the current feature at the point of use instead.
class ProState {
  const ProState({
    this.subscriptionActive = false,
    this.subscriptionProductId,
    this.subscriptionExpiresAt,
    this.subscriptionAutoRenewing = true,
    this.subscriptionCheckedAt,
  });

  /// Whether a store subscription entitlement is stored.
  final bool subscriptionActive;
  final String? subscriptionProductId;

  /// Subscription expiry/renewal date when the store provides one.
  final DateTime? subscriptionExpiresAt;
  final bool subscriptionAutoRenewing;
  final DateTime? subscriptionCheckedAt;

  bool get isSubscriptionActive {
    if (!subscriptionActive) return false;
    final until = subscriptionExpiresAt;
    return until == null || until.isAfter(DateTime.now());
  }

  bool get isSubscribed => isSubscriptionActive;

  bool get isPro => isSubscriptionActive;

  /// Remaining subscription time, or null when expiry is unknown/not active.
  Duration? get subscriptionRemaining {
    final until = subscriptionExpiresAt;
    if (!isSubscriptionActive || until == null) return null;
    final left = until.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }
}

/// Persists the Pro subscription entitlement across app launches.
class ProNotifier extends StateNotifier<ProState> {
  ProNotifier(this._prefs) : super(const ProState()) {
    final storedSubscription = _prefs.getBool(_subActiveKey) ?? false;
    final subExpMillis = _prefs.getInt(_subExpiresKey);
    final subExpiresAt = subExpMillis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(subExpMillis);
    final subActive =
        storedSubscription &&
        (subExpiresAt == null || subExpiresAt.isAfter(DateTime.now()));
    if (storedSubscription && !subActive) {
      unawaited(_prefs.setBool(_subActiveKey, false));
    }
    // Remove legacy 24-hour rewarded-Pro values from older builds.
    if (_prefs.containsKey(_legacyUntilKey)) {
      unawaited(_prefs.remove(_legacyUntilKey));
    }
    if (_prefs.containsKey(_legacyUnlocksKey)) {
      unawaited(_prefs.remove(_legacyUnlocksKey));
    }

    state = ProState(
      subscriptionActive: subActive,
      subscriptionProductId: subActive
          ? _prefs.getString(_subProductKey)
          : null,
      subscriptionExpiresAt: subActive ? subExpiresAt : null,
      subscriptionAutoRenewing: _prefs.getBool(_subAutoRenewKey) ?? true,
      subscriptionCheckedAt: _readCheckedAt(),
    );
    _scheduleTimer();
  }

  static const _legacyUntilKey = 'pro_unlocked_until';
  static const _legacyUnlocksKey = 'pro_rewarded_unlocks';
  static const _subActiveKey = 'pro_subscription_active';
  static const _subProductKey = 'pro_subscription_product_id';
  static const _subExpiresKey = 'pro_subscription_expires_at';
  static const _subAutoRenewKey = 'pro_subscription_auto_renewing';
  static const _subCheckedKey = 'pro_subscription_checked_at';

  final SharedPreferences _prefs;
  Timer? _subscriptionTimer;

  DateTime? _readCheckedAt() {
    final millis = _prefs.getInt(_subCheckedKey);
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  /// Stores an active subscription entitlement reported by the store.
  Future<void> applySubscription({
    required String productId,
    DateTime? expiresAt,
    bool? autoRenewing,
  }) async {
    final now = DateTime.now();
    if (expiresAt != null && !expiresAt.isAfter(now)) {
      await clearSubscription();
      return;
    }

    final renewing = autoRenewing ?? true;
    await _prefs.setBool(_subActiveKey, true);
    await _prefs.setString(_subProductKey, productId);
    if (expiresAt == null) {
      await _prefs.remove(_subExpiresKey);
    } else {
      await _prefs.setInt(_subExpiresKey, expiresAt.millisecondsSinceEpoch);
    }
    await _prefs.setBool(_subAutoRenewKey, renewing);
    await _prefs.setInt(_subCheckedKey, now.millisecondsSinceEpoch);

    state = ProState(
      subscriptionActive: true,
      subscriptionProductId: productId,
      subscriptionExpiresAt: expiresAt,
      subscriptionAutoRenewing: renewing,
      subscriptionCheckedAt: now,
    );
    _scheduleTimer();
  }

  /// Clears the subscription entitlement.
  Future<void> clearSubscription() async {
    final hadSubscription =
        state.subscriptionActive ||
        state.subscriptionProductId != null ||
        state.subscriptionExpiresAt != null;
    final now = DateTime.now();
    await _prefs.setBool(_subActiveKey, false);
    await _prefs.remove(_subProductKey);
    await _prefs.remove(_subExpiresKey);
    await _prefs.setBool(_subAutoRenewKey, true);
    await _prefs.setInt(_subCheckedKey, now.millisecondsSinceEpoch);
    if (!hadSubscription) return;

    state = ProState(subscriptionCheckedAt: now);
    _scheduleTimer();
  }

  void _scheduleTimer() {
    _subscriptionTimer?.cancel();

    final now = DateTime.now();
    final subUntil = state.subscriptionExpiresAt;
    if (state.subscriptionActive && subUntil != null && subUntil.isAfter(now)) {
      // Give StoreKit a moment to deliver a renewal transaction at expiry
      // before expiring the cached entitlement.
      _subscriptionTimer = Timer(
        subUntil.difference(now) + const Duration(seconds: 1),
        () {
          if (!mounted) return;
          if (state.subscriptionExpiresAt != null &&
              !state.subscriptionExpiresAt!.isAfter(DateTime.now())) {
            unawaited(clearSubscription());
          }
        },
      );
    }
  }

  @override
  void dispose() {
    _subscriptionTimer?.cancel();
    super.dispose();
  }
}

final proProvider = StateNotifierProvider<ProNotifier, ProState>((ref) {
  return ProNotifier(ref.watch(sharedPreferencesProvider));
});
