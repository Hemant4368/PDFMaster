import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:url_launcher/url_launcher.dart';

/// Store product identifiers for PDFly Pro subscriptions.
///
/// These must match the auto-renewable subscriptions configured in App Store
/// Connect and Google Play Console.
class SubscriptionProductIds {
  const SubscriptionProductIds._();

  static const monthly = 'pdfly_pro_monthly';
  static const yearly = 'pdfly_pro_yearly';

  static const all = <String>{monthly, yearly};

  static SubscriptionPeriod? periodFor(String productId) {
    return switch (productId) {
      monthly => SubscriptionPeriod.monthly,
      yearly => SubscriptionPeriod.yearly,
      _ => null,
    };
  }

  static String idFor(SubscriptionPeriod period) {
    return switch (period) {
      SubscriptionPeriod.monthly => monthly,
      SubscriptionPeriod.yearly => yearly,
    };
  }
}

enum SubscriptionPeriod { monthly, yearly }

extension SubscriptionPeriodX on SubscriptionPeriod {
  String get productId => SubscriptionProductIds.idFor(this);

  String get title => switch (this) {
    SubscriptionPeriod.monthly => 'Monthly',
    SubscriptionPeriod.yearly => 'Yearly',
  };

  String get periodLabel => switch (this) {
    SubscriptionPeriod.monthly => 'month',
    SubscriptionPeriod.yearly => 'year',
  };

  String get billingDescription => switch (this) {
    SubscriptionPeriod.monthly => 'Billed every month',
    SubscriptionPeriod.yearly => 'Billed once a year',
  };
}

/// A subscription product returned by the store, with a localized price.
@immutable
class SubscriptionOffer {
  const SubscriptionOffer({
    required this.period,
    required this.productId,
    required this.title,
    required this.description,
    required this.price,
    required this.rawPrice,
    required this.currencyCode,
    required this.currencySymbol,
  });

  final SubscriptionPeriod period;
  final String productId;
  final String title;
  final String description;
  final String price;
  final double rawPrice;
  final String currencyCode;
  final String currencySymbol;
}

enum StorePurchaseState { purchased, restored, pending, canceled, error }

/// Normalized purchase update from either StoreKit or Google Play Billing.
@immutable
class StorePurchaseEvent {
  const StorePurchaseEvent({
    required this.productId,
    required this.state,
    this.purchaseId,
    this.purchaseDate,
    this.expiresAt,
    this.autoRenewing,
    this.pendingCompletePurchase = false,
    this.errorMessage,
    this.raw,
  });

  final String productId;
  final StorePurchaseState state;
  final String? purchaseId;
  final DateTime? purchaseDate;

  /// Exact subscription expiry/renewal date when the store provides one
  /// (StoreKit 2). Null on stores that only report current entitlement.
  final DateTime? expiresAt;
  final bool? autoRenewing;
  final bool pendingCompletePurchase;
  final String? errorMessage;
  final PurchaseDetails? raw;
}

class SubscriptionStoreException implements Exception {
  const SubscriptionStoreException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Platform store abstraction so the subscription flow can be unit tested.
abstract class SubscriptionStore {
  Future<bool> isAvailable();

  Future<List<SubscriptionOffer>> loadOffers();

  Stream<List<StorePurchaseEvent>> get purchaseStream;

  Future<bool> purchase(SubscriptionOffer offer);

  Future<void> complete(StorePurchaseEvent event);

  /// Queries the store for active entitlements. When [syncWithStore] is true,
  /// iOS also syncs with the App Store first (may show an account prompt).
  Future<void> restore({bool syncWithStore = false});

  Future<void> openManageSubscriptions();
}

class InAppPurchaseSubscriptionStore implements SubscriptionStore {
  InAppPurchaseSubscriptionStore({InAppPurchase? iap})
    : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  final Map<String, ProductDetails> _detailsById = {};
  Stream<List<StorePurchaseEvent>>? _purchaseStream;

  @override
  Stream<List<StorePurchaseEvent>> get purchaseStream {
    return _purchaseStream ??= _iap.purchaseStream.map(
      (purchases) => purchases.map(_mapPurchase).toList(growable: false),
    );
  }

  @override
  Future<bool> isAvailable() async {
    try {
      return await _iap.isAvailable();
    } catch (error) {
      debugPrint('Store availability check failed: $error');
      return false;
    }
  }

  @override
  Future<List<SubscriptionOffer>> loadOffers() async {
    final response = await _iap.queryProductDetails(SubscriptionProductIds.all);
    if (response.error != null) {
      debugPrint(
        'Store product query error (${response.error!.code}): '
        '${response.error!.message}',
      );
    }
    if (response.notFoundIDs.isNotEmpty) {
      debugPrint(
        'Store products not found: ${response.notFoundIDs.join(', ')}',
      );
    }

    // Google Play can return one ProductDetails per base plan/offer for the
    // same product ID. Keep the standard-priced offer (highest first price)
    // so intro/trial offers do not replace the regular plan price.
    final selected = <String, ProductDetails>{};
    for (final details in response.productDetails) {
      if (SubscriptionProductIds.periodFor(details.id) == null) continue;
      final current = selected[details.id];
      if (current == null || details.rawPrice > current.rawPrice) {
        selected[details.id] = details;
      }
    }
    _detailsById
      ..clear()
      ..addAll(selected);

    if (selected.isEmpty && response.error != null) {
      throw SubscriptionStoreException(
        'Could not load subscription plans. Please try again.',
      );
    }

    final offers = selected.values.map(_toOffer).toList();
    offers.sort((a, b) => a.period.index.compareTo(b.period.index));
    return offers;
  }

  SubscriptionOffer _toOffer(ProductDetails details) {
    final period = SubscriptionProductIds.periodFor(details.id)!;
    return SubscriptionOffer(
      period: period,
      productId: details.id,
      title: period.title,
      description: details.description,
      price: details.price,
      rawPrice: details.rawPrice,
      currencyCode: details.currencyCode,
      currencySymbol: details.currencySymbol,
    );
  }

  @override
  Future<bool> purchase(SubscriptionOffer offer) {
    final details = _detailsById[offer.productId];
    if (details == null) {
      throw const SubscriptionStoreException(
        'This plan is no longer available. Refresh the plans and try again.',
      );
    }
    return _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: details),
    );
  }

  @override
  Future<void> complete(StorePurchaseEvent event) async {
    final raw = event.raw;
    if (raw == null || !event.pendingCompletePurchase) return;
    try {
      await _iap.completePurchase(raw);
    } catch (error) {
      // Entitlement is already delivered locally; the store will re-deliver
      // the transaction on the next launch so it can be finished then.
      debugPrint('Could not finish store transaction: $error');
    }
  }

  @override
  Future<void> restore({bool syncWithStore = false}) async {
    if (syncWithStore && Platform.isIOS) {
      final addition = _iap
          .getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>();
      await addition.sync();
    }
    await _iap.restorePurchases();
  }

  @override
  Future<void> openManageSubscriptions() async {
    if (Platform.isIOS) {
      try {
        final addition = _iap
            .getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>();
        await addition.showManageSubscriptions();
        return;
      } catch (error) {
        debugPrint('Could not open native subscription management: $error');
      }
      final opened = await launchUrl(
        Uri.parse('https://apps.apple.com/account/subscriptions'),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw const SubscriptionStoreException(
          'Could not open subscription settings. Manage your plan in the App Store app.',
        );
      }
      return;
    }

    if (Platform.isAndroid) {
      final opened = await launchUrl(
        Uri.parse(
          'https://play.google.com/store/account/subscriptions'
          '?package=com.hp.app.imageTopdf',
        ),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw const SubscriptionStoreException(
          'Could not open subscription settings. Manage your plan in the Google Play Store app.',
        );
      }
      return;
    }

    throw const SubscriptionStoreException(
      'Subscription management is only available on iOS and Android.',
    );
  }

  StorePurchaseEvent _mapPurchase(PurchaseDetails purchase) {
    final state = switch (purchase.status) {
      PurchaseStatus.purchased => StorePurchaseState.purchased,
      PurchaseStatus.restored => StorePurchaseState.restored,
      PurchaseStatus.pending => StorePurchaseState.pending,
      PurchaseStatus.canceled => StorePurchaseState.canceled,
      PurchaseStatus.error => StorePurchaseState.error,
    };

    DateTime? purchaseDate;
    final parsedPurchaseDate = int.tryParse(purchase.transactionDate ?? '');
    if (parsedPurchaseDate != null) {
      purchaseDate = DateTime.fromMillisecondsSinceEpoch(parsedPurchaseDate);
    }

    DateTime? expiresAt;
    bool? autoRenewing;
    if (purchase is SK2PurchaseDetails) {
      final parsedExpiry = int.tryParse(purchase.expirationDate ?? '');
      if (parsedExpiry != null) {
        expiresAt = DateTime.fromMillisecondsSinceEpoch(parsedExpiry);
      }
    }
    if (purchase is GooglePlayPurchaseDetails) {
      autoRenewing = purchase.billingClientPurchase.isAutoRenewing;
    }

    return StorePurchaseEvent(
      productId: purchase.productID,
      state: state,
      purchaseId: purchase.purchaseID,
      purchaseDate: purchaseDate,
      expiresAt: expiresAt,
      autoRenewing: autoRenewing,
      pendingCompletePurchase: purchase.pendingCompletePurchase,
      errorMessage: purchase.error?.message.isNotEmpty == true
          ? purchase.error!.message
          : purchase.error?.code,
      raw: purchase,
    );
  }
}
