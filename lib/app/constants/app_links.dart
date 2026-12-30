import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/widgets/feedback.dart';

/// Public legal and support pages used by the app and store listings.
abstract final class AppLinks {
  static final privacyPolicy = Uri.parse(
    'https://hpdeveloper01.blogspot.com/2023/10/ios-app-privacy-policy.html',
  );
  static final termsOfService = Uri.parse(
    'https://hpdeveloper01.blogspot.com/2024/07/ios-app-terms-of-service.html',
  );
  static final supportCenter = Uri.parse(
    'https://hpdeveloper01.blogspot.com/2026/08/app-support-center.html',
  );

  static Future<void> open(
    BuildContext context,
    Uri uri, {
    required String name,
  }) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) {
      showAppSnack(
        context,
        'Could not open $name. Please try again.',
        error: true,
      );
    }
  }
}
