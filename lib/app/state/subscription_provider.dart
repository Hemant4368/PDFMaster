import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/subscription_service.dart';
import 'pro_provider.dart';
import 'providers.dart';

enum SubscriptionCatalogStatus { loading, ready, unavailable }

enum SubscriptionActionStatus {
  success,
  notFound,
  pending,
  canceled,
  failed,
  unavailable,
  busy,
}

@immutable
class SubscriptionActionResult {
  const SubscriptionActionResult({required this.status, this.message});

  const SubscriptionActionResult.busy()
    : status = SubscriptionActionStatus.busy,
      message = null;

  final SubscriptionActionStatus status;
  final String? message;

  bool get isSuccess => status == SubscriptionActionStatus.success;
  bool get isError =>
      status == SubscriptionActionStatus.failed ||
      status == SubscriptionActionStatus.unavailable;
}

@immutable
class SubscriptionState {
  const SubscriptionState({
    this.catalogStatus = SubscriptionCatalogStatus.loading,
    this.offers = const [],
    this.selectedPeriod = SubscriptionPeriod.yearly,
    this.catalogMessage,
    this.purchasing = false,
    this.purchasingProductId,
    this.restoring = false,
  });

  final SubscriptionCatalogStatus catalogStatus;
  final List<SubscriptionOffer> offers;
  final SubscriptionPeriod selectedPeriod;
  final String? catalogMessage;
  final bool purchasing;
  final String? purchasingProductId;
  final bool restoring;

  SubscriptionOffer? offerFor(SubscriptionPeriod period) {
    for (final offer in offers) {
      if (offer.period == period) return offer;
    }
    return null;
  }

  SubscriptionOffer? get selectedOffer => offerFor(selectedPeriod);

  bool get canPurchase =>
      catalogStatus == SubscriptionCatalogStatus.ready &&
      selectedOffer != null &&
      !purchasing &&
      !restoring;

  SubscriptionState copyWith({
    SubscriptionCatalogStatus? catalogStatus,
    List<SubscriptionOffer>? offers,
    SubscriptionPeriod? selectedPeriod,
    Object? catalogMessage = _unset,
    bool? purchasing,
    Object? purchasingProductId = _unset,
    bool? restoring,
  }) {
    return SubscriptionState(
      catalogStatus: catalogStatus ?? this.catalogStatus,
      offers: offers ?? this.offers,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      catalogMessage: identical(catalogMessage, _unset)
          ? this.catalogMessage
          : catalogMessage as String?,
      purchasing: purchasing ?? this.purchasing,
      purchasingProductId: identical(purchasingProductId, _unset)
          ? this.purchasingProductId
          : purchasingProductId as String?,
      restoring: restoring ?? this.restoring,
    );
  }
}

const _unset = Object();

/// Owns store catalog loading, purchases, restores, and entitlement sync.
class SubscriptionNotifier extends StateNotifier<SubscriptionState> {
  SubscriptionNotifier(this._ref, this._store, this._prefs)
    : super(SubscriptionState(selectedPeriod: _readSelectedPeriod(_prefs))) {
    _subscription = _store.purchaseStream.listen(
      _onStoreEvents,
      onError: _onStoreStreamError,
    );
    unawaited(_bootstrap());
  }

  static const _selectedPlanKey = 'subscription_selected_plan';

  final Ref _ref;
  final SubscriptionStore _store;
  final SharedPreferences _prefs;

  StreamSubscription<List<StorePurchaseEvent>>? _subscription;
  Future<void> _eventQueue = Future<void>.value();
  Completer<SubscriptionActionResult>? _purchaseCompleter;
  Completer<SubscriptionActionResult>? _restoreCompleter;
  String? _purchaseProductId;
  bool _loadingOffers = false;
  bool _silentRefreshInFlight = false;

  static SubscriptionPeriod _readSelectedPeriod(SharedPreferences prefs) {
    final stored = prefs.getString(_selectedPlanKey);
    return SubscriptionPeriod.values.firstWhere(
      (period) => period.name == stored,
      orElse: () => SubscriptionPeriod.yearly,
    );
  }

  Future<void> _bootstrap() async {
    await Future.wait([
      loadOffers(),
      _refreshEntitlement(userInitiated: false),
    ]);
  }

  Future<void> loadOffers() async {
    if (_loadingOffers) return;
    _loadingOffers = true;
    if (mounted) {
      state = state.copyWith(
        catalogStatus: SubscriptionCatalogStatus.loading,
        catalogMessage: null,
      );
    }

    try {
      if (!await _store.isAvailable()) {
        if (mounted) {
          state = state.copyWith(
            catalogStatus: SubscriptionCatalogStatus.unavailable,
            offers: const [],
            catalogMessage:
                'The store is not available on this device right now.',
          );
        }
        return;
      }

      final offers = await _store.loadOffers();
      if (!mounted) return;
      if (offers.isEmpty) {
        state = state.copyWith(
          catalogStatus: SubscriptionCatalogStatus.unavailable,
          offers: const [],
          catalogMessage:
              'Subscription plans are not available yet. '
              'Please try again later.',
        );
        return;
      }

      var selected = state.selectedPeriod;
      if (!offers.any((offer) => offer.period == selected)) {
        selected = offers.first.period;
      }
      state = state.copyWith(
        catalogStatus: SubscriptionCatalogStatus.ready,
        offers: offers,
        selectedPeriod: selected,
        catalogMessage: null,
      );
    } on SubscriptionStoreException catch (error) {
      debugPrint('Subscription plans unavailable: ${error.message}');
      if (mounted) {
        state = state.copyWith(
          catalogStatus: SubscriptionCatalogStatus.unavailable,
          offers: const [],
          catalogMessage: error.message,
        );
      }
    } catch (error) {
      debugPrint('Could not load subscription plans: $error');
      if (mounted) {
        state = state.copyWith(
          catalogStatus: SubscriptionCatalogStatus.unavailable,
          offers: const [],
          catalogMessage:
              'Could not load subscription plans. '
              'Check your connection and try again.',
        );
      }
    } finally {
      _loadingOffers = false;
    }
  }

  void selectPeriod(SubscriptionPeriod period) {
    if (state.selectedPeriod == period) return;
    unawaited(_prefs.setString(_selectedPlanKey, period.name));
    state = state.copyWith(selectedPeriod: period);
  }

  /// Buys the selected (or supplied) subscription plan.
  Future<SubscriptionActionResult> purchase([
    SubscriptionPeriod? period,
  ]) async {
    if (state.purchasing || _purchaseCompleter != null) {
      return const SubscriptionActionResult.busy();
    }
    if (state.restoring) {
      return const SubscriptionActionResult.busy();
    }
    final offer = state.offerFor(period ?? state.selectedPeriod);
    if (offer == null) {
      return const SubscriptionActionResult(
        status: SubscriptionActionStatus.unavailable,
        message: 'That plan is not available right now. Please try again.',
      );
    }

    final completer = Completer<SubscriptionActionResult>();
    _purchaseCompleter = completer;
    _purchaseProductId = offer.productId;
    state = state.copyWith(
      purchasing: true,
      purchasingProductId: offer.productId,
    );

    try {
      final started = await _store.purchase(offer);
      if (!started) {
        return const SubscriptionActionResult(
          status: SubscriptionActionStatus.failed,
          message: 'Could not start the purchase. Please try again.',
        );
      }
      return await completer.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () => const SubscriptionActionResult(
          status: SubscriptionActionStatus.failed,
          message:
              'The purchase timed out. If you were charged, '
              'tap Restore purchases.',
        ),
      );
    } catch (error) {
      debugPrint('Subscription purchase failed: $error');
      return SubscriptionActionResult(
        status: SubscriptionActionStatus.failed,
        message: _friendlyError(error, purchasing: true),
      );
    } finally {
      if (identical(_purchaseCompleter, completer)) {
        _purchaseCompleter = null;
        _purchaseProductId = null;
      }
      if (mounted) {
        state = state.copyWith(purchasing: false, purchasingProductId: null);
      }
    }
  }

  /// User-initiated restore. On iOS this also syncs with the App Store.
  Future<SubscriptionActionResult> restorePurchases() {
    return _refreshEntitlement(userInitiated: true);
  }

  /// Silent entitlement refresh on app resume.
  Future<void> refreshEntitlement() async {
    await _refreshEntitlement(userInitiated: false);
  }

  Future<SubscriptionActionResult> openManageSubscriptions() async {
    try {
      await _store.openManageSubscriptions();
      return const SubscriptionActionResult(
        status: SubscriptionActionStatus.success,
      );
    } catch (error) {
      debugPrint('Open manage subscriptions failed: $error');
      final message = error is SubscriptionStoreException
          ? error.message
          : 'Could not open subscription settings. Manage your plan in your '
                'store account.';
      return SubscriptionActionResult(
        status: SubscriptionActionStatus.failed,
        message: message,
      );
    }
  }

  Future<SubscriptionActionResult> _refreshEntitlement({
    required bool userInitiated,
  }) async {
    if (state.purchasing || _purchaseCompleter != null) {
      return const SubscriptionActionResult.busy();
    }
    if (userInitiated && state.restoring) {
      return const SubscriptionActionResult.busy();
    }
    if (!userInitiated &&
        (_silentRefreshInFlight || _restoreCompleter != null)) {
      return const SubscriptionActionResult.busy();
    }

    if (userInitiated) {
      state = state.copyWith(restoring: true);
    } else {
      _silentRefreshInFlight = true;
    }

    final completer = Completer<SubscriptionActionResult>();
    _restoreCompleter = completer;
    try {
      if (!await _store.isAvailable()) {
        return const SubscriptionActionResult(
          status: SubscriptionActionStatus.unavailable,
          message: 'The store is not available on this device right now.',
        );
      }

      await _store.restore(syncWithStore: userInitiated);
      return await completer.future.timeout(
        const Duration(seconds: 25),
        onTimeout: () => const SubscriptionActionResult(
          status: SubscriptionActionStatus.failed,
          message: 'The store took too long to respond. Please try again.',
        ),
      );
    } catch (error) {
      debugPrint('Restore purchases failed: $error');
      return SubscriptionActionResult(
        status: SubscriptionActionStatus.failed,
        message: _friendlyError(error, purchasing: false),
      );
    } finally {
      if (identical(_restoreCompleter, completer)) {
        _restoreCompleter = null;
      }
      if (userInitiated && mounted) {
        state = state.copyWith(restoring: false);
      }
      if (!userInitiated) {
        _silentRefreshInFlight = false;
      }
    }
  }

  void _onStoreEvents(List<StorePurchaseEvent> events) {
    // Serialize async processing so overlapping store updates keep order.
    _eventQueue = _eventQueue
        .then((_) => _handleStoreEvents(events))
        .catchError((Object error) {
          debugPrint('Error handling store purchase update: $error');
        });
  }

  void _onStoreStreamError(Object error) {
    debugPrint('Store purchase stream error: $error');
  }

  Future<void> _handleStoreEvents(List<StorePurchaseEvent> events) async {
    if (!mounted) return;

    final relevant = events
        .where(
          (event) =>
              SubscriptionProductIds.periodFor(event.productId) != null ||
              event.productId.isEmpty,
        )
        .toList(growable: false);

    var activated = false;
    StorePurchaseEvent? purchaseOutcome;

    for (final event in relevant) {
      final known = SubscriptionProductIds.periodFor(event.productId) != null;
      final isEntitlement =
          event.state == StorePurchaseState.purchased ||
          event.state == StorePurchaseState.restored;

      if (known && isEntitlement) {
        final expiresAt = event.expiresAt;
        if (expiresAt == null || expiresAt.isAfter(DateTime.now())) {
          await _ref
              .read(proProvider.notifier)
              .applySubscription(
                productId: event.productId,
                expiresAt: expiresAt,
                autoRenewing: event.autoRenewing,
              );
          activated = true;
        } else if (_ref.read(proProvider).subscriptionProductId ==
            event.productId) {
          await _ref.read(proProvider.notifier).clearSubscription();
        }
        if (event.pendingCompletePurchase) {
          await _store.complete(event);
        }
      }

      if (_purchaseCompleter != null && !_purchaseCompleter!.isCompleted) {
        final matchesProduct =
            event.productId == _purchaseProductId ||
            event.productId.isEmpty ||
            known;
        if (matchesProduct) {
          purchaseOutcome ??= event;
        }
      }
    }

    final purchaseCompleter = _purchaseCompleter;
    if (purchaseCompleter != null &&
        !purchaseCompleter.isCompleted &&
        purchaseOutcome != null) {
      purchaseCompleter.complete(_resultForPurchase(purchaseOutcome));
    }

    final restoreCompleter = _restoreCompleter;
    if (restoreCompleter != null && !restoreCompleter.isCompleted) {
      if (activated) {
        restoreCompleter.complete(
          const SubscriptionActionResult(
            status: SubscriptionActionStatus.success,
            message: 'Your PDFly Pro subscription is active.',
          ),
        );
      } else if (relevant.any(
        (event) =>
            event.state == StorePurchaseState.error ||
            event.state == StorePurchaseState.canceled,
      )) {
        restoreCompleter.complete(
          const SubscriptionActionResult(
            status: SubscriptionActionStatus.failed,
            message: 'Could not restore purchases. Please try again.',
          ),
        );
      } else {
        // The store returned no active subscription entitlement.
        await _ref.read(proProvider.notifier).clearSubscription();
        restoreCompleter.complete(
          const SubscriptionActionResult(
            status: SubscriptionActionStatus.notFound,
            message: 'No active subscription was found for this store account.',
          ),
        );
      }
    }
  }

  SubscriptionActionResult _resultForPurchase(StorePurchaseEvent event) {
    switch (event.state) {
      case StorePurchaseState.purchased:
      case StorePurchaseState.restored:
        return const SubscriptionActionResult(
          status: SubscriptionActionStatus.success,
          message:
              'Welcome to PDFly Pro! Unlimited tasks and no banner ads are active.',
        );
      case StorePurchaseState.pending:
        return const SubscriptionActionResult(
          status: SubscriptionActionStatus.pending,
          message:
              'Your purchase is pending approval. Pro unlocks automatically '
              'once the store confirms it.',
        );
      case StorePurchaseState.canceled:
        return const SubscriptionActionResult(
          status: SubscriptionActionStatus.canceled,
          message: 'Purchase canceled.',
        );
      case StorePurchaseState.error:
        return const SubscriptionActionResult(
          status: SubscriptionActionStatus.failed,
          message: 'The purchase could not be completed. Please try again.',
        );
    }
  }

  String _friendlyError(Object error, {required bool purchasing}) {
    if (error is SubscriptionStoreException) return error.message;
    if (error is PlatformException) {
      return purchasing
          ? 'The store could not start the purchase. Please try again.'
          : 'Could not connect to the store. Check your connection and try again.';
    }
    return purchasing
        ? 'The purchase could not be completed. Please try again.'
        : 'Could not restore purchases. Please try again.';
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}

final subscriptionStoreProvider = Provider<SubscriptionStore>((ref) {
  return InAppPurchaseSubscriptionStore();
});

final subscriptionProvider =
    StateNotifierProvider<SubscriptionNotifier, SubscriptionState>((ref) {
      return SubscriptionNotifier(
        ref,
        ref.watch(subscriptionStoreProvider),
        ref.watch(sharedPreferencesProvider),
      );
    });
