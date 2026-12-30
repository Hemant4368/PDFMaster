# App Store Submission Reference

## Public links (wired in app)

| Field | URL |
| --- | --- |
| Privacy Policy URL | https://hpdeveloper01.blogspot.com/2023/10/ios-app-privacy-policy.html |
| Terms of Use / EULA URL | https://hpdeveloper01.blogspot.com/2024/07/ios-app-terms-of-service.html |
| Support URL | https://hpdeveloper01.blogspot.com/2026/08/app-support-center.html |

In-app entry points:

- Settings → About & legal → Terms and conditions / Privacy policy / Support center
- Paywall fine print → Terms of Use / Privacy Policy

Constants live in `lib/app/constants/app_links.dart`.

## App Store Connect fields

- Bundle ID: `com.hp.app.imageTopdf`
- Subscription group: PDFly Pro
  - `pdfly_pro_monthly` — auto-renewable, 1 month
  - `pdfly_pro_yearly` — auto-renewable, 1 year
- App Privacy URL: use Privacy Policy URL above
- Support URL: use Support URL above
- Support email: `hp.developer0110@gmail.com`

## Pre-submission checks

- **Implemented in repo:**
  - `ios/Runner/PrivacyInfo.xcprivacy` added and linked in Xcode (`Runner` resources).
  - `NSUserTrackingUsageDescription`, `SKAdNetworkItems`, and `ITSAppUsesNonExemptEncryption` (`false`) added to `ios/Runner/Info.plist`.
  - Google UMP consent + iOS ATT (`ATTrackingManager`) wired in `AdService.gatherConsentAndInitialize()` before `MobileAds.instance.initialize()`.
- **Remaining external / manual checks:**
  - Hosted privacy page must match actual SDKs and App Privacy answers. Current page
    lists Firebase Analytics, Firebase Remote Config, Crashlytics and OneSignal;
    update the page to match the app's actual AdMob + store-purchase data practices.
  - Verify `pdfly_pro_monthly` and `pdfly_pro_yearly` both load and complete
    sandbox purchases on a physical device.
