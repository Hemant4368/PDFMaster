# PDFly Future Development Roadmap

## Immediate Next Steps

1. **Store product configuration**
   - Add `pdfly_pro_monthly` and `pdfly_pro_yearly` auto‑renewable subscriptions in **App Store Connect** and **Google Play Console**.
   - Verify product IDs match those defined in `lib/services/subscription_service.dart`.
2. **StoreKit testing**
   - Add a `StoreKit` configuration file (`StoreKitConfiguration.storekit`) for iOS simulator purchases.
   - Create sandbox Apple IDs and test purchase, restore, cancellation, and renewal flows.
3. **Google Play testing**
   - Upload an internal test build, add test tester accounts, and validate purchase & restore on Android devices.
4. **Pro‑tool gating validation**
   - Verify that all Pro tools (`pdf_to_word`, `pdf_to_powerpoint`, `pdf_to_excel`, `edit_pdf`, `ocr_pdf`, `protect_pdf`, `unlock_pdf`, `repair_pdf`, `sign_pdf`) respect subscription status and one‑time rewarded unlock.
   - Ensure free‑tier tasks are decremented only for non‑Pro users.
5. **AdMob live‑device verification**
   - Deploy a release‑candidate build to a physical iOS device and Android phone.
   - Confirm banner, interstitial, app‑open, and rewarded ads load and display correctly.
   - Check cooldown logic (3 min interstitial, 30 s app‑open, 4 h expiry).

## Mid‑Term Enhancements

- **Store‑side receipt validation** (optional) – integrate server‑side verification for increased fraud protection.
- **Dynamic pricing / promotions** – expose promotional offers (discount codes) via StoreKit 2 and Play Billing APIs.
- **Additional Pro tools** – consider adding OCR language packs, PDF/A conversion, batch processing, and cloud sync as premium add‑ons.
- **Analytics dashboard** – expose anonymized usage metrics (tasks run, ad impressions) to help guide future monetization decisions.
- **Accessibility & localization** – translate UI strings, add support for Right‑to‑Left languages, and ensure VoiceOver/TalkBack compatibility.

## Long‑Term Vision

- **Cross‑platform subscription sync** – allow users to switch between iOS and Android devices while retaining their Pro status (requires secure backend).
- **Hybrid ad‑free model** – offer a one‑time “Ad‑Free Lifetime” purchase as an alternative to recurring subscriptions.
- **Enterprise licensing** – bulk licensing for businesses that need PDF processing on multiple devices.
- **AI‑enhanced PDF features** – integrate on‑device machine‑learning models for smarter OCR, auto‑tagging, and content summarization.

---

*All above items are prioritized based on user impact, technical effort, and revenue potential. Adjust the roadmap as feedback and market data accumulate.*