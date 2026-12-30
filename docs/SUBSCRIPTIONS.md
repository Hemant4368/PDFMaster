# PDFly Pro subscriptions

PDFly uses native in-app purchases through `in_app_purchase` (StoreKit 2 on
iOS, Google Play Billing on Android). No third-party account or backend is
required to run the purchase flow.

## Product IDs

Configure these **auto-renewable subscription** product IDs in both stores:

| Plan     | Product ID           | Notes                    |
| -------- | -------------------- | ------------------------ |
| Monthly  | `pdfly_pro_monthly`  | Auto-renewing, 1 month   |
| Yearly   | `pdfly_pro_yearly`   | Auto-renewing, 1 year    |

The IDs live in `lib/services/subscription_service.dart`
(`SubscriptionProductIds`). Keep them in sync if you rename them.

## Apple App Store Connect

1. Accept the Paid Apps agreement and complete tax/banking details.
2. Create a subscription group named **PDFly Pro**.
3. Add two auto-renewable subscriptions in the group with the product IDs
   above. Add localized display names/descriptions and pricing.
4. Add the subscription group to the app version review information (a review
   screenshot is required).
5. In Xcode, the Runner target has the **In-App Purchase** capability enabled
   and the bundle ID is `com.hp.app.imageTopdf`.
6. Test with a Sandbox/StoreKit tester account. For local simulator testing,
   add a StoreKit configuration file to the Runner scheme in Xcode with both
   products.

Apple issues renewals, cancellations, and refunds. StoreKit 2 reports the
current entitlement and its exact expiry/renewal date to the app.

## Google Play Console

1. Upload a signed build to a testing track (internal testing works) so the
   app is available for billing tests.
2. Go to **Monetize → Products → Subscriptions** and create a subscription
   product for each ID above.
3. Add a base plan (monthly or yearly, auto-renewing), set the price, and
   activate the base plan.
4. Add license tester accounts under **Setup → License testing** and install
   the app from the Play Store testing link on a device/emulator that has
   Google Play installed.
5. The manifest already includes `com.android.vending.BILLING`.

Google Play Billing reports active subscriptions (`queryPurchasesAsync`), but
does not return an exact expiry timestamp to the client. PDFly refreshes the
entitlement on app start and resume, and keeps the cached entitlement while the
store is unreachable.

## Entitlement behavior

- Active subscription → Pro: unlimited tasks, no banner ads, no interstitial
  ads, and all Pro tools unlocked.
- Pro tools (`isPro: true` in `tool_catalog.dart`): PDF to Word/PowerPoint/Excel,
  Edit PDF, OCR PDF, Protect PDF, Unlock PDF, Repair PDF, and Sign PDF.
- Free plan → 3 tasks/day for regular tools, banner ad, optional interstitial
  with cooldown. Pro tools require a subscription or a rewarded video for one
  single use and do not consume a free daily task.
- Rewarded video → one single use of a Pro tool, or one additional regular task
  after the daily limit, only if the video is fully watched. It never activates
  Pro, removes ads, or grants 24 hours of Pro.
- Pro entitlements and the selected plan are persisted in `SharedPreferences`.
  `Restore purchases` re-checks the store account (and syncs with the App Store
  on iOS).

## Before production release

For stronger entitlement security, add server-side receipt/transaction
validation (App Store Server API and Google Play Developer API) and gate Pro on
the verified result. The current implementation validates through the platform
store APIs and local persistence, which is sufficient for the offline-first
build but can be bypassed on a compromised device.
