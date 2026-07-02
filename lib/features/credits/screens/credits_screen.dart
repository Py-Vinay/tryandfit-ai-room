import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/providers/credits_provider.dart';
import '../../../shared/providers/iap_provider.dart';
import '../../../shared/services/firestore_service.dart';
import '../../../shared/widgets/app_bottom_nav.dart';

class CreditsScreen extends ConsumerStatefulWidget {
  const CreditsScreen({super.key});

  @override
  ConsumerState<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends ConsumerState<CreditsScreen> {
  @override
  Widget build(BuildContext context) {
    final credits = ref.watch(creditsProvider);
    final iapAvailable =
        ref.watch(iapAvailableProvider).valueOrNull ?? false;
    final iapState = ref.watch(iapProvider);

    ref.listen<IapState>(iapProvider, (_, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            action: SnackBarAction(
              label: 'Dismiss',
              onPressed: () =>
                  ref.read(iapProvider.notifier).clearError(),
            ),
          ),
        );
      }
    });

    return Scaffold(
      bottomNavigationBar: const AppBottomNav(currentIndex: 2),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(AppSpacing.xl,
                    AppSpacing.lg, AppSpacing.xl, AppSpacing.xxxl),
                decoration: AppTheme.heroGradient
                    .copyWith(borderRadius: BorderRadius.zero),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your credits',
                        style:
                            Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$credits',
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontSize: 36),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text('remaining',
                            style:
                                Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      '1 credit = 1 AI try-on generation',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -24),
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.vertical(
                        top: Radius.circular(AppRadius.xl)),
                  ),
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Choose a pack',
                          style:
                              Theme.of(context).textTheme.labelSmall),
                      const SizedBox(height: AppSpacing.lg),
                      _PackCard(
                        title: 'Starter — 10 credits',
                        subtitle: 'Perfect to get started',
                        price: '₹99',
                        perCredit: '₹9.9/credit',
                        loading: iapState
                            .isPendingFor(AppConfig.packStarterId),
                        onTap: iapState.isPurchasing
                            ? null
                            : () => _handlePurchase(
                                context,
                                iapAvailable,
                                AppConfig.packStarterId,
                                10,
                                '₹99',
                              ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _PackCard(
                        title: 'Pro — 50 credits',
                        subtitle: 'Save 40% vs starter',
                        price: '₹349',
                        perCredit: '₹6.9/credit',
                        isPopular: true,
                        loading:
                            iapState.isPendingFor(AppConfig.packProId),
                        onTap: iapState.isPurchasing
                            ? null
                            : () => _handlePurchase(
                                context,
                                iapAvailable,
                                AppConfig.packProId,
                                50,
                                '₹349',
                              ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _PackCard(
                        title: 'Power — 150 credits',
                        subtitle: 'Best value, never run out',
                        price: '₹799',
                        perCredit: '₹5.3/credit',
                        loading: iapState
                            .isPendingFor(AppConfig.packPowerId),
                        onTap: iapState.isPurchasing
                            ? null
                            : () => _handlePurchase(
                                context,
                                iapAvailable,
                                AppConfig.packPowerId,
                                150,
                                '₹799',
                              ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text('Or subscribe',
                          style:
                              Theme.of(context).textTheme.labelSmall),
                      const SizedBox(height: AppSpacing.lg),
                      _SubscriptionCard(
                        loading: iapState.isPendingFor(
                            AppConfig.subUnlimitedMonthlyId),
                        onTap: iapState.isPurchasing
                            ? null
                            : () => _handlePurchase(
                                context,
                                iapAvailable,
                                AppConfig.subUnlimitedMonthlyId,
                                999,
                                '₹299/mo',
                              ),
                      ),
                      if (!iapAvailable) ...[
                        const SizedBox(height: AppSpacing.xl),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.warningSurface,
                            borderRadius:
                                BorderRadius.circular(AppRadius.md),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline,
                                  size: 16, color: AppColors.warning),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  'Test mode — purchases add credits locally. Real payments activate on Android/iOS.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                          color: AppColors.warning),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handlePurchase(
    BuildContext context,
    bool iapAvailable,
    String productId,
    int creditAmount,
    String displayPrice,
  ) async {
    if (iapAvailable) {
      ref.read(iapProvider.notifier).buy(productId);
    } else {
      // Web / development placeholder — write directly to Firestore
      final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
      if (uid != null) {
        await ref
            .read(firestoreServiceProvider)
            .addCredits(uid, creditAmount, productId: productId);
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Added $creditAmount credits for $displayPrice (test mode)')),
        );
      }
    }
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({
    required this.title,
    required this.subtitle,
    required this.price,
    required this.perCredit,
    required this.onTap,
    this.isPopular = false,
    this.loading = false,
  });

  final String title;
  final String subtitle;
  final String price;
  final String perCredit;
  final VoidCallback? onTap;
  final bool isPopular;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null && !loading ? 0.5 : 1,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(
                  color: isPopular
                      ? AppColors.accentLight
                      : AppColors.border,
                  width: isPopular ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(subtitle,
                            style:
                                Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              price,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                      color: AppColors.accentLavender),
                            ),
                            Text(
                              perCredit,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                ],
              ),
            ),
            if (isPopular)
              Positioned(
                top: -10,
                left: AppSpacing.lg,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: const Text(
                    'Most popular',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({required this.onTap, this.loading = false});

  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: AppTheme.heroGradient.copyWith(
          border: Border.all(color: AppColors.borderStrong),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Unlimited plan',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: AppColors.accentLavender),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Unlimited try-ons every month',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '₹299',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: AppColors.accentLavender),
                      ),
                      Text(
                        '/month',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}
