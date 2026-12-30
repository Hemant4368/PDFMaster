import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/constants/app_links.dart';
import '../../../app/state/pro_provider.dart';
import '../../../app/state/providers.dart';
import '../../../app/state/subscription_provider.dart';
import '../../../app/theme/app_theme.dart';
import '../../../services/subscription_service.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/feedback.dart';

class PremiumScreen extends ConsumerStatefulWidget {
  const PremiumScreen({super.key});

  @override
  ConsumerState<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends ConsumerState<PremiumScreen> {
  Future<void> _subscribe() async {
    final result = await ref.read(subscriptionProvider.notifier).purchase();
    if (!mounted) return;
    _showResult(result);
  }

  Future<void> _restore() async {
    final result = await ref
        .read(subscriptionProvider.notifier)
        .restorePurchases();
    if (!mounted) return;
    _showResult(result);
  }

  Future<void> _manage() async {
    final result = await ref
        .read(subscriptionProvider.notifier)
        .openManageSubscriptions();
    if (!mounted) return;
    _showResult(result);
  }

  void _showResult(SubscriptionActionResult result) {
    final message = result.message;
    if (message == null || message.isEmpty) return;
    showAppSnack(
      context,
      message,
      success: result.isSuccess,
      error: result.isError,
    );
  }

  String? _savingsBadge(SubscriptionState subscription) {
    final monthly = subscription.offerFor(SubscriptionPeriod.monthly);
    final yearly = subscription.offerFor(SubscriptionPeriod.yearly);
    if (monthly == null || yearly == null) return null;
    if (monthly.rawPrice <= 0 || yearly.rawPrice <= 0) return null;
    final fullYear = monthly.rawPrice * 12;
    if (yearly.rawPrice >= fullYear) return null;
    final percent = ((1 - yearly.rawPrice / fullYear) * 100).round();
    if (percent < 1) return null;
    return 'Save $percent%';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final library = ref.watch(libraryProvider);
    final pro = ref.watch(proProvider);
    final subscription = ref.watch(subscriptionProvider);
    final subscribed = pro.isSubscriptionActive;
    final selectedOffer = subscription.selectedOffer;
    final savings = _savingsBadge(subscription);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: Text(
                      'PDFly Premium',
                      style: context.texts.titleLarge?.copyWith(fontSize: 18),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: c.border),
                    ),
                    child: Text(
                      subscribed ? 'Pro subscriber' : 'Free plan',
                      style: context.texts.labelSmall?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                children: [
                  _HeroCard(pro: pro, isSubscribed: subscribed),
                  const SizedBox(height: 18),
                  if (subscribed)
                    _ActiveSubscriptionCard(
                      pro: pro,
                      managing: false,
                      onManage: _manage,
                    )
                  else ...[
                    Text('Choose your plan', style: context.texts.titleMedium),
                    const SizedBox(height: 10),
                    _buildCatalog(context, subscription, savings),
                    if (subscription.catalogStatus ==
                        SubscriptionCatalogStatus.ready) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton(
                          onPressed: subscription.canPurchase
                              ? _subscribe
                              : null,
                          child: subscription.purchasing
                              ? const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Text('Processing purchase...'),
                                  ],
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.workspace_premium_rounded,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        selectedOffer == null
                                            ? 'Subscribe to Pro'
                                            : 'Subscribe · ${selectedOffer.price} / ${selectedOffer.period.periodLabel}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton.icon(
                        onPressed:
                            subscription.purchasing || subscription.restoring
                            ? null
                            : _restore,
                        icon: subscription.restoring
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.restore_rounded, size: 18),
                        label: Text(
                          subscription.restoring
                              ? 'Restoring purchases...'
                              : 'Restore purchases',
                        ),
                      ),
                    ),
                    _SubscriptionFinePrint(
                      onTerms: () => AppLinks.open(
                        context,
                        AppLinks.termsOfService,
                        name: 'Terms of Use',
                      ),
                      onPrivacy: () => AppLinks.open(
                        context,
                        AppLinks.privacyPolicy,
                        name: 'Privacy Policy',
                      ),
                    ),
                  ],
                  if (subscribed) ...[
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton.icon(
                        onPressed:
                            subscription.purchasing || subscription.restoring
                            ? null
                            : _restore,
                        icon: subscription.restoring
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.restore_rounded, size: 18),
                        label: Text(
                          subscription.restoring
                              ? 'Restoring purchases...'
                              : 'Restore purchases',
                        ),
                      ),
                    ),
                    _SubscriptionFinePrint(
                      onTerms: () => AppLinks.open(
                        context,
                        AppLinks.termsOfService,
                        name: 'Terms of Use',
                      ),
                      onPrivacy: () => AppLinks.open(
                        context,
                        AppLinks.privacyPolicy,
                        name: 'Privacy Policy',
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Text('What Pro unlocks', style: context.texts.titleMedium),
                  const SizedBox(height: 10),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: const Column(
                      children: [
                        _PlanFeature(
                          icon: Icons.all_inclusive_rounded,
                          title: 'Unlimited daily tasks',
                          subtitle: 'No 3-task free counter',
                        ),
                        _PlanFeature(
                          icon: Icons.block_rounded,
                          title: 'No banner ads',
                          subtitle: 'Clean workspace while browsing files',
                        ),
                        _PlanFeature(
                          icon: Icons.layers_rounded,
                          title: 'Pro tools unlocked',
                          subtitle:
                              'Edit, OCR, Office conversion, Sign, Protect & Unlock',
                        ),
                        _PlanFeature(
                          icon: Icons.lock_open_rounded,
                          title: 'Local and private',
                          subtitle: 'Everything still runs on this device',
                          isLast: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text('Compare', style: context.texts.titleMedium),
                  const SizedBox(height: 10),
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        const _CompareRow(
                          label: 'Daily tasks',
                          free: '3/day + video pass',
                          premium: 'Unlimited',
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        const _CompareRow(
                          label: 'Pro tools',
                          free: 'Video pass per use',
                          premium: 'Included',
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        const _CompareRow(
                          label: 'Banner ads',
                          free: 'Shown',
                          premium: 'Hidden',
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        const _CompareRow(
                          label: 'Where files are processed',
                          free: 'On this device',
                          premium: 'On this device',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    subscribed
                        ? 'Subscription active: Pro tools and unlimited tasks are unlocked.'
                        : 'Today\'s usage: ${library.freeTasks} of 3 free tasks remaining. Pro tools need a subscription or a short video for one use. After 3 free tasks, any tool can be unlocked once by video.',
                    style: context.texts.bodySmall?.copyWith(fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  SecondaryButton(
                    label: 'Continue using PDFly',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCatalog(
    BuildContext context,
    SubscriptionState subscription,
    String? savings,
  ) {
    final c = context.colors;
    switch (subscription.catalogStatus) {
      case SubscriptionCatalogStatus.loading:
        return AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
          child: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Loading plans from the store...',
                  style: context.texts.bodyMedium?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        );
      case SubscriptionCatalogStatus.unavailable:
        return AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(Icons.cloud_off_rounded, color: c.textTertiary, size: 30),
              const SizedBox(height: 8),
              Text(
                subscription.catalogMessage ??
                    'Subscription plans are not available right now.',
                textAlign: TextAlign.center,
                style: context.texts.bodySmall?.copyWith(
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () =>
                    ref.read(subscriptionProvider.notifier).loadOffers(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
            ],
          ),
        );
      case SubscriptionCatalogStatus.ready:
        final ordered = [
          ...subscription.offers.where(
            (offer) => offer.period == SubscriptionPeriod.yearly,
          ),
          ...subscription.offers.where(
            (offer) => offer.period == SubscriptionPeriod.monthly,
          ),
        ];
        return Column(
          children: [
            for (var i = 0; i < ordered.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _PlanCard(
                offer: ordered[i],
                selected: ordered[i].period == subscription.selectedPeriod,
                badge: ordered[i].period == SubscriptionPeriod.yearly
                    ? (savings ?? 'Best value')
                    : null,
                onTap: () => ref
                    .read(subscriptionProvider.notifier)
                    .selectPeriod(ordered[i].period),
              ),
            ],
          ],
        );
    }
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.pro, required this.isSubscribed});

  final ProState pro;
  final bool isSubscribed;

  String _subscriptionDescription(BuildContext context) {
    final expires = pro.subscriptionExpiresAt;
    final renewing = pro.subscriptionAutoRenewing;
    if (expires == null) {
      return renewing
          ? 'Your subscription is active and renews automatically. '
                'Manage or cancel anytime in your store account.'
          : 'Your subscription is active with auto-renew turned off. '
                'Manage it anytime in your store account.';
    }
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(expires.toLocal());
    return renewing
        ? 'Your subscription renews on $date. '
              'Manage or cancel anytime in your store account.'
        : 'Your subscription is active until $date. '
              'Auto-renew is off; manage it in your store account.';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = isSubscribed
        ? 'PDFly Pro subscription'
        : 'Unlock every PDF tool';
    final subtitle = isSubscribed
        ? _subscriptionDescription(context)
        : 'Unlimited daily tasks, no banner ads and every Pro tool. '
              'Choose a plan below to unlock Pro.';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.premiumStart, c.premiumEnd],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.55),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.workspace_premium_rounded,
              size: 38,
              color: Color(0xFFB07800),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: Color(0xFF2B2100),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF2B2100).withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.offer,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final SubscriptionOffer offer;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected
          ? c.primarySoft.withValues(alpha: context.isDark ? 0.20 : 1)
          : c.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? c.primary : c.border,
              width: selected ? 1.8 : 1,
            ),
          ),
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? c.primary : c.textTertiary,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          offer.title,
                          style: context.texts.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.primary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              badge!,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      offer.period.billingDescription,
                      style: context.texts.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    offer.price,
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 19,
                    ),
                  ),
                  Text(
                    'per ${offer.period.periodLabel}',
                    style: context.texts.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveSubscriptionCard extends StatelessWidget {
  const _ActiveSubscriptionCard({
    required this.pro,
    required this.managing,
    required this.onManage,
  });

  final ProState pro;
  final bool managing;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final period = pro.subscriptionProductId == null
        ? null
        : SubscriptionProductIds.periodFor(pro.subscriptionProductId!);
    final planName = period == null
        ? 'PDFly Pro'
        : 'PDFly Pro · ${period.title}';
    final status = pro.subscriptionAutoRenewing
        ? 'Active · renews automatically'
        : 'Active · auto-renew off';

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: c.successSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.verified_rounded, color: c.success, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      planName,
                      style: context.texts.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status,
                      style: context.texts.bodySmall?.copyWith(
                        color: c.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: managing ? null : onManage,
              icon: const Icon(Icons.settings_outlined, size: 19),
              label: const Text('Manage subscription'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionFinePrint extends StatelessWidget {
  const _SubscriptionFinePrint({
    required this.onTerms,
    required this.onPrivacy,
  });

  final VoidCallback onTerms;
  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final linkStyle = context.texts.bodySmall?.copyWith(
      fontSize: 11.5,
      color: c.primary,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
      child: Column(
        children: [
          Text(
            'Payment is charged to your App Store or Google Play account at '
            'confirmation of purchase. Subscriptions renew automatically for '
            'the same period unless canceled at least 24 hours before the '
            'period ends. Manage or cancel anytime in your store account '
            'settings. Prices are shown in your local currency by the store.',
            textAlign: TextAlign.center,
            style: context.texts.bodySmall?.copyWith(
              fontSize: 11,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed: onTerms,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text('Terms of Use', style: linkStyle),
              ),
              Text('·', style: context.texts.bodySmall),
              TextButton(
                onPressed: onPrivacy,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text('Privacy Policy', style: linkStyle),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlanFeature extends StatelessWidget {
  const _PlanFeature({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isLast = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: c.primarySoft.withValues(
                    alpha: context.isDark ? 0.22 : 1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: c.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.texts.titleMedium),
                    const SizedBox(height: 2),
                    Text(subtitle, style: context.texts.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!isLast)
          Padding(
            padding: const EdgeInsets.only(left: 65),
            child: Divider(height: 1),
          ),
      ],
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.label,
    required this.free,
    required this.premium,
  });

  final String label;
  final String free;
  final String premium;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.texts.titleSmall?.copyWith(fontSize: 12.5)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                'Free: $free',
                style: context.texts.bodySmall?.copyWith(fontSize: 12.5),
              ),
            ),
            Expanded(
              child: Text(
                'Premium: $premium',
                style: context.texts.bodySmall?.copyWith(
                  fontSize: 12.5,
                  color: c.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
