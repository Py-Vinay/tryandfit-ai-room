import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/providers/credits_provider.dart';
import '../../../shared/providers/tryon_session_provider.dart';
import '../../../shared/widgets/app_bottom_nav.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final credits = ref.watch(creditsProvider);
    final user = ref.watch(authStateProvider).valueOrNull;
    final firstName = user?.displayName?.split(' ').first ?? 'there';
    final greeting = _greeting();

    return Scaffold(
      bottomNavigationBar: const AppBottomNav(currentIndex: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting, $firstName',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'What would you like\nto try on today',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              _CreditsPill(credits: credits),
              const SizedBox(height: AppSpacing.xl),
              _HeroCta(
                onTap: () {
                  // Starting a fresh try-on always resets any leftover
                  // session state from a previous abandoned attempt.
                  ref.read(tryOnSessionProvider.notifier).reset();
                  context.go(AppRoutes.camera);
                },
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text('Recent try-ons', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: AppSpacing.md),
              const _RecentTryOnsRow(),
              const SizedBox(height: AppSpacing.xxl),
              Text('Trending outfits', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: AppSpacing.md),
              const _TrendingChipsRow(),
            ],
          ),
        ),
      ),
    );
  }
}

String _greeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

class _CreditsPill extends StatelessWidget {
  const _CreditsPill({required this.credits});

  final int credits;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.go(AppRoutes.credits),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          border: Border.all(color: AppColors.borderStrong),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.bolt, size: 14, color: AppColors.accentLavender),
            const SizedBox(width: AppSpacing.xs),
            Text(
              '$credits credits remaining',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.accentLavender,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCta extends StatelessWidget {
  const _HeroCta({required this.onTap});

  final VoidCallback onTap;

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
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.accent, AppColors.accentLight],
                ),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 22),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('New try-on', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Take a photo to get started',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward, color: AppColors.accentLavender, size: 18),
          ],
        ),
      ),
    );
  }
}

class _RecentTryOnsRow extends StatelessWidget {
  const _RecentTryOnsRow();

  @override
  Widget build(BuildContext context) {
    // TODO(backend): replace with a Firestore query over tryOnHistory
    // for the current user, ordered by createdAt desc, limit 4-6. The
    // empty/dashed "New" tile stays as the last item in either case.
    final placeholders = ['Formal', 'Casual', 'Sport'];

    return SizedBox(
      height: 98,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: placeholders.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          if (index == placeholders.length) {
            return GestureDetector(
              onTap: () => context.go(AppRoutes.camera),
              child: Container(
                width: 78,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.borderStrong, style: BorderStyle.solid),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Center(
                  child: Icon(Icons.add, color: AppColors.textTertiary),
                ),
              ),
            );
          }
          return Container(
            width: 78,
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Center(
              child: Text(
                placeholders[index],
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TrendingChipsRow extends StatelessWidget {
  const _TrendingChipsRow();

  @override
  Widget build(BuildContext context) {
    const chips = ['Formals', 'Party', 'Casual', 'Sport'];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final isFirst = index == 0;
          return GestureDetector(
            onTap: () => context.go(AppRoutes.outfitCatalog),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              decoration: BoxDecoration(
                color: isFirst ? AppColors.accentSurface : AppColors.surface,
                border: Border.all(
                  color: isFirst ? AppColors.borderStrong : AppColors.border,
                ),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              alignment: Alignment.center,
              child: Text(
                chips[index],
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isFirst ? AppColors.accentLavender : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          );
        },
      ),
    );
  }
}
