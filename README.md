# pdfly

PDFly - offline PDF toolkit with monetization via native subscriptions and AdMob ads.

## Quick Links

- [Developer Guide (DEVELOPER.md)](docs/DEVELOPER.md) — Architecture, state management, monetization, and testing reference
- [Subscriptions Reference (SUBSCRIPTIONS.md)](docs/SUBSCRIPTIONS.md) — Product IDs, store setup, entitlement behavior
- [App Store Submission (APP_STORE_SUBMISSION.md)](docs/APP_STORE_SUBMISSION.md) — Release fields, legal URLs, pre-submission checks

## AdMob Setup

Live AdMob IDs wired into the app:

| Format      | Ad Unit ID                              |
| ----------- | --------------------------------------- |
| App ID      | `ca-app-pub-9330394861858238~7200555989` |
| Banner      | `ca-app-pub-9330394861858238/9215225679` |
| Interstitial| `ca-app-pub-9330394861858238/4890087412` |
| App Open    | `ca-app-pub-9330394861858238/5288423101` |
| Rewarded    | `ca-app-pub-9330394861858238/1372422800` |

## Subscriptions

PDFly uses native in-app purchases through `in_app_purchase` (StoreKit 2 on iOS, Google Play Billing on Android). Product IDs:

| Plan        | Product ID        | Duration   |
| ----------- | ----------------- | ---------- |
| Monthly     | `pdfly_pro_monthly` | 1 month    |
| Yearly      | `pdfly_pro_yearly`  | 1 year     |

Configure these in both App Store Connect and Google Play Console. See `docs/SUBSCRIPTIONS.md` for full setup steps.

Key behaviors:
- **Pro tier**: Activated via active auto-renewing subscription only. Grants unlimited tasks, no ads, all Pro tools unlocked.
- **Free tier**: 3 tasks/day for regular tools, banner/interstitial ads after success, optional rewarded video for one-time Pro tool use.
