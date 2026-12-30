import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

class _LegalSection {
  const _LegalSection(this.heading, this.body);
  final String heading;
  final String body;
}

const _termsSections = [
  _LegalSection(
    '1. Acceptance of terms',
    'By using PDFly you agree to these terms. If you do not agree, please do not use the app. These terms apply to the local build of PDFly distributed through the app store.',
  ),
  _LegalSection(
    '2. Your content stays yours',
    'PDFly processes documents entirely on your device. We do not claim ownership of any file you import, create or convert. You are responsible for having the rights required to edit and share your documents.',
  ),
  _LegalSection(
    '3. Acceptable use',
    'Do not use PDFly to unlock or modify documents you are not authorized to access. PDF passwords must be ones you know or are permitted to use. Do not use the app to create unlawful or harmful material.',
  ),
  _LegalSection(
    '4. Processing results',
    'Conversions and repairs are provided on a best-effort basis. Layout of complex Office documents, signatures, forms and scanned pages may differ from the original. Always keep a backup of important files and review outputs before relying on them.',
  ),
  _LegalSection(
    '5. No warranty',
    'PDFly is provided "as is" without warranties of any kind, express or implied, including fitness for a particular purpose. To the maximum extent permitted by law, the developer is not liable for lost data or damages arising from use of the app.',
  ),
  _LegalSection(
    '6. Premium, subscriptions and billing',
    'PDFly Pro is available as an auto-renewing monthly or yearly subscription purchased through the Apple App Store or Google Play Store. The price and billing period are shown in the store before you confirm. Payment is charged to your store account at confirmation, and the subscription renews automatically unless canceled at least 24 hours before the end of the current period. You can manage or cancel it in your App Store or Google Play account settings; deleting the app does not cancel the subscription. Refunds are handled by the store under its policies. Some advanced tools are marked Pro and require an active subscription or a rewarded video for a single use. Free tools include 3 tasks per day; after the daily limit, completing a rewarded video unlocks one additional single use, subject to ad availability. Rewarded videos do not activate a Pro subscription or remove ads.',
  ),
  _LegalSection(
    '7. Advertising',
    'The free version of PDFly displays banner and interstitial ads and offers optional rewarded video ads through Google AdMob. Ads help keep the free tools available. You can remove banner ads and task limits and unlock all Pro tools by subscribing to Pro. Free users can also watch an optional rewarded video to use a Pro tool once or to unlock one additional single use after the daily task limit; it does not activate Pro or remove ads. Ad availability is not guaranteed.',
  ),
  _LegalSection(
    '8. Changes',
    'Features and these terms may be updated in future releases. Continued use after an update means you accept the revised terms. The current version is always available on this screen.',
  ),
];

const _privacySections = [
  _LegalSection(
    'On-device processing',
    'PDFly converts, edits, compresses, protects and scans documents locally on your device. Your files are not uploaded to any server, and no PDFly account is required. Advertising and in-app purchases use network connections as described below.',
  ),
  _LegalSection(
    'Files and permissions',
    'Documents you import are copied into the app\'s private storage (Downloads) and tool outputs are saved to Processed files. Access to the camera and photo library is requested only when you scan or import pages. Files shared through the system share sheet leave the app only when you choose to share them.',
  ),
  _LegalSection(
    'OCR and scanning',
    'Text recognition and document edge detection use Apple\'s Vision framework on-device. Preferred OCR languages and appearance settings are stored locally in app preferences.',
  ),
  _LegalSection(
    'Storage and deletion',
    'Files moved to Bin stay in app storage until you restore them, delete them permanently, empty Bin or delete the app. Deleting PDFly removes all imported and processed documents from the device.',
  ),
  _LegalSection(
    'Advertising',
    'The free version uses Google AdMob to show banner, interstitial and optional rewarded video ads. AdMob may collect device and advertising identifiers, IP address, approximate location, ad interactions and diagnostic data to deliver, measure and secure ads, as described in Google\'s privacy policy (https://policies.google.com/privacy). Rewarded videos are only shown when you choose to watch one. Active Pro subscribers do not see banner or interstitial ads.',
  ),
  _LegalSection(
    'Purchases and subscriptions',
    'Subscriptions are processed by Apple through the App Store or by Google through Google Play. PDFly does not receive or store your card details. The app receives product information, purchase and restore status, and subscription renewal or expiry status so it can unlock and manage Pro on your device. A store account is required to subscribe; no PDFly account is needed.',
  ),
  _LegalSection(
    'Third-party services',
    'Apart from Google AdMob and the App Store or Google Play billing services described above, this build does not connect to cloud storage providers, sign-in providers or analytics services. If more services are added later, this policy will be updated before they are enabled.',
  ),
];

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isPrivacy = kind == 'privacy';
    final sections = isPrivacy ? _privacySections : _termsSections;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: Text(
                      isPrivacy ? 'Privacy policy' : 'Terms and conditions',
                      style: context.texts.titleLarge?.copyWith(fontSize: 18),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isPrivacy
                              ? Icons.lock_outline_rounded
                              : Icons.description_outlined,
                          color: c.primary,
                          size: 26,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isPrivacy
                                    ? 'Your documents stay on this device'
                                    : 'PDFly Terms of Use',
                                style: context.texts.titleMedium,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Version 1.0 - Last updated December 2026',
                                style: context.texts.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (final section in sections) ...[
                    Text(section.heading, style: context.texts.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      section.body,
                      style: context.texts.bodyMedium?.copyWith(
                        color: c.textSecondary,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
