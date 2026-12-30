# PDFly – Project Summary

A complete, self‑contained Flutter PDF toolkit with native monetization (subscriptions + AdMob), Pro‑tool tiering, and a free‑first user experience.

---

## 1. Shipped Features

### 1.1 Bundle & App Configuration
- **Bundle ID / Android namespace**: `com.hp.app.imageTopdf`
- **App Group**: `group.com.hp.app.imageTopdf`
- iOS blank‑screen fix applied at launch.

### 1.2 AdMob (Live IDs wired)
| Format | Ad Unit ID |
|---|---|
| App ID | `ca-app-pub-9330394861858238~7200555989` |
| Banner | `ca-app-pub-9330394861858238/9215225679` |
| Interstitial | `ca-app-pub-9330394861858238/4890087412` |
| App Open | `ca-app-pub-9330394861858238/5288423101` |
| Rewarded | `ca-app-pub-9330394861858238/1372422800` |

- App Open ads: free users only on cold start / warm resume; 30 s cooldown; expire after 4 h; skipped for Pro.
- Interstitial: shows after successful free‑tool execution, 3‑min cooldown.
- Rewarded: one‑time unlock for a Pro tool; does **not** grant Pro status or consume daily tasks.

### 1.3 Native Subscriptions
- Products (auto‑renewable, grouped as **PDFly Pro**):
  - `pdfly_pro_monthly` – 1 month, US $4.99
  - `pdfly_pro_yearly` – 1 year, US $29.99 (shown only when store returns it)
- No third‑party account or backend. Entitlement cached locally via store APIs.
- `SubscriptionService` (`lib/services/subscription_service.dart`) handles product catalog, purchase, restore, and manage flows for both StoreKit 2 and Google Play Billing.
- `ProNotifier` (`pro_provider.dart`) tracks active subscription; legacy 24 h rewarded‑Pro state is cleaned on startup.
- Paywall renders only offers returned by the store; prices are read at runtime.

### 1.4 Free Tier
- 3 tasks per day for regular tools.
- Banner ad displayed at bottom of UI.
- Interstitial ad after each successful tool run (3‑min cooldown).
- App Open ad on app start/resume (free users only).

### 1.5 Pro Tier
- Unlimited tasks, no banner/interstitial/App Open ads.
- All **Pro tools** unlocked:
  `pdf_to_word`, `pdf_to_powerpoint`, `pdf_to_excel`, `edit_pdf`, `ocr_pdf`, `protect_pdf`, `unlock_pdf`, `repair_pdf`, `sign_pdf`.
- Pro‑tool gate: subscription OR one rewarded video for a single use; does **not** consume free daily task.

### 1.6 Pro‑Tool Access Gate (`ensureTaskAccess` in `pro_unlock.dart`)
- **Pro user** → passes regardless of task count.
- **Regular user** → passes while `freeTasks > 0`; decrements task counter.
- **Pro tool by regular user** → passes only with active subscription **or** one rewarded video (`unlockOneUseWithAd`). Rewarded unlock executes the pending task once and never sets Pro.

### 1.7 Scanner Gate
- Save uses same access gate; only consumes free task for non‑Pro users.

### 1.8 UI Elements
- **ProBadge** gold “PRO” badge on Tools grid, Home popular cards, and tool‑picker header.
- Paywall plan cards rendered from store offers (monthly/yearly).
- Savings badge on yearly card when compared to monthly.
- Restore / Manage purchase UI.

### 1.9 Removed / Deprecated
- `login_screen.dart`, `/login` route.
- Settings “Local mode” card.
- Files “Cloud storage / Add account” row.
- Legacy 24 h rewarded‑Pro state and prefs.
- Third‑party auth / server receipt validation.

### 1.10 Testing & Build
- `flutter test`: 70 passed.
- `flutter analyze`: no errors on changed files.
- `flutter build ios --simulator --debug` and `flutter build apk --debug` succeed.

---

## 2. Architecture Overview
```
lib/
├── app/                  # routing, theme, state providers, constants
├── core/                 # storage, PDF, images, thumbnails
├── features/             # home, tools, scanner, files, viewer, premium, settings
├── services/             # AdMob ad_service, subscription_service
├── shared/               # branding, cards, feedback widgets
└── widgets/              # ad_banner, etc.
```
State management: Riverpod (`flutter_riverpod`). Key notifiers:
- `SubscriptionProvider` – catalog loading, purchase/restore state, entitlement caching.
- `ProNotifier` – active subscription flag, legacy cleanup.
- `ToolCatalog` – tool definitions, `isPro` flags.

---

## 3. Monetization & Gating Summary
| Tier | Tasks / Day | Ads | Pro Tools |
|---|---|---|---|
| **Free** | 3 (regular) | Banner + interstitial + App Open (cold/resume) | Locked |
| **Pro** (active sub) | Unlimited | None (ads skipped) | All unlocked |
| **Pro** (rewarded one‑time) | +1 use only | Ads still shown per free rules | Unlocked for that execution only |

---

## 4. Store Setup Checklist
1. **App Store Connect**
   - Create subscription group **PDFly Pro**.
   - Add two auto‑renewable subscriptions: `pdfly_pro_monthly` (1 month) & `pdfly_pro_yearly` (1 year).
   - Add localized prices; yearly card shown only when store returns that product.
   - Associate group with app version review info (screenshot required).
2. **Google Play Console**
   - Add same product IDs: `pdfly_pro_monthly`, `pdfly_pro_yearly`.
   - Configure in‑app products under **Billing**.
   - Add test accounts for internal testing.
3. **Product IDs** must match `lib/services/subscription_service.dart` (`SubscriptionProductIds.monthly` / `yearly`).

---

## 5. Future Roadmap
- Verify sandbox purchase / restore flows on iOS simulator and Android test devices.
- Test Pro‑tool gating, rewarded‑ad one‑time unlock, and subscription entitlement persistence on physical devices.
- Confirm live AdMob impressions in AdMob console.
- Add StoreKit configuration file for simulator auto‑renewable purchases.
- Explore optional server‑side receipt validation for fraud protection.
- Consider “Ad‑Free Lifetime” one‑time purchase as alternative to recurring sub.
- Plan additional Pro tools (PDF/A conversion, batch processing) and language localization.

---
*This file consolidates all developed features and future‑plan items. Refer to `docs/SUBSCRIPTIONS.md` for detailed product‑setup notes and `docs/APP_STORE_SUBMISSION.md` for legal / submission fields.*