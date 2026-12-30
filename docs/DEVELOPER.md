# PDFly Developer Guide

## Architecture Overview

PDFly is a Flutter application built with a feature-first clean architecture pattern, Riverpod state management, and GoRouter navigation.

```
lib/
├── app/                  # App-level routing, theme, state providers, constants
├── core/                 # Core services (storage, PDF, images, thumbnails)
├── features/             # Feature modules (home, tools, scanner, files, viewer, premium, settings)
├── services/             # Platform services (AdMob ad_service, subscription_service)
├── shared/               # Shared widgets and components
└── widgets/              # Global widgets (banner ads, etc.)
```

## State Management

PDFly uses Flutter Riverpod (`flutter_riverpod`) for reactive state management.

- **`SubscriptionProvider` / `SubscriptionService`**: Manages native in-app purchases (`in_app_purchase`), product loading (`pdfly_pro_monthly`, `pdfly_pro_yearly`), purchases, restoration, and active entitlement caching.
- **`ProNotifier` (`pro_provider.dart`)**: Tracks whether the user has an active Pro subscription. Cleans up legacy 24h rewarded-Pro state on startup.
- **`ToolCatalog` (`tool_catalog.dart`)**: Defines all tools, including free regular tools and `isPro: true` advanced tools (`pdf_to_word`, `pdf_to_powerpoint`, `pdf_to_excel`, `edit_pdf`, `ocr_pdf`, `protect_pdf`, `unlock_pdf`, `repair_pdf`, `sign_pdf`).

## Monetization & Gating

- **Free Tier**: 3 tasks/day for regular tools. Shows banner ads and interstitials after successful tool execution (with 3-minute cooldown). Cold start/warm resume App Open ads (30s cooldown, 4h expiry).
- **Pro Tier**: Activated exclusively via auto-renewing subscriptions (`pdfly_pro_monthly`, `pdfly_pro_yearly`). Grants unlimited tasks, removes all banner/interstitial/App Open ads, and unlocks all Pro tools.
- **Pro Tools & Rewarded Unlock**: Pro tools require an active subscription OR one watched rewarded video for a single use (`ensureTaskAccess` in `pro_unlock.dart`). Rewarded unlocks never grant Pro status or remove ads, and do not consume daily free tasks.

## AdMob Integration (`AdService`)

Live AdMob IDs (`lib/services/ad_service.dart`):
- App ID: `ca-app-pub-9330394861858238~7200555989`
- Banner: `ca-app-pub-9330394861858238/9215225679`
- Interstitial: `ca-app-pub-9330394861858238/4890087412`
- App Open: `ca-app-pub-9330394861858238/5288423101`
- Rewarded: `ca-app-pub-9330394861858238/1372422800`

Lifecycle:
- App Open ads load on app start and resume, constrained to free users only.
- Interstitial ads load in background and show after successful free tool runs with cooldown.
- Rewarded video loads on demand and invokes callback upon successful watch completion.

## In-App Purchases (`SubscriptionService`)

Uses `in_app_purchase` (StoreKit 2 on iOS, Google Play Billing on Android).
- Products: `pdfly_pro_monthly` and `pdfly_pro_yearly`.
- No backend server or third-party account required; receipts validated locally via store APIs.

## Testing & Build

- Run unit and widget tests: `flutter test`
- Static analysis: `flutter analyze`
- iOS debug build (Simulator): `flutter build ios --simulator --debug`
- Android debug build (APK): `flutter build apk --debug`
