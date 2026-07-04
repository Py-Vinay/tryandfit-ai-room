import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/credit_transaction.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/services/firestore_service.dart';

final _ledgerProvider =
    StreamProvider.family<List<CreditTransaction>, String>((ref, uid) {
  return ref.read(firestoreServiceProvider).creditLedgerStream(uid);
});

class PurchaseHistoryScreen extends ConsumerWidget {
  const PurchaseHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.profile),
        ),
        title: const Text('Purchase history'),
      ),
      body: SafeArea(
        child: user == null
            ? const Center(child: Text('Sign in to see your purchase history'))
            : _LedgerList(uid: user.uid),
      ),
    );
  }
}

class _LedgerList extends ConsumerWidget {
  const _LedgerList({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledgerAsync = ref.watch(_ledgerProvider(uid));

    return ledgerAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) {
        debugPrint('[PurchaseHistoryScreen] stream error: $e\n$st');
        return Center(
          child: Text('Failed to load purchase history',
              style: Theme.of(context).textTheme.bodySmall),
        );
      },
      data: (transactions) {
        if (transactions.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.receipt_long_outlined,
                    size: 48, color: AppColors.textTertiary),
                const SizedBox(height: AppSpacing.md),
                Text('No transactions yet',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text('Credit purchases and usage will appear here',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: transactions.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) =>
              _LedgerTile(transaction: transactions[index]),
        );
      },
    );
  }
}

class _LedgerTile extends StatelessWidget {
  const _LedgerTile({required this.transaction});

  final CreditTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final isPositive = transaction.creditsDelta >= 0;
    final sign = isPositive ? '+' : '';
    final deltaColor = isPositive ? AppColors.success : AppColors.textPrimary;
    final price = _formatPrice(transaction);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accentSurface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            alignment: Alignment.center,
            child: Icon(_iconFor(transaction.type),
                color: AppColors.accentLavender, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_labelFor(transaction.type),
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(_formatDate(transaction.createdAt),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sign${transaction.creditsDelta} credits',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: deltaColor, fontWeight: FontWeight.w600),
              ),
              if (price != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(price, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _labelFor(TransactionType type) {
    switch (type) {
      case TransactionType.purchase:
        return 'Credit purchase';
      case TransactionType.subscriptionGrant:
        return 'Subscription credits';
      case TransactionType.generationSpend:
        return 'Try-on generation';
      case TransactionType.refund:
        return 'Refund';
      case TransactionType.signupBonus:
        return 'Welcome bonus';
    }
  }

  IconData _iconFor(TransactionType type) {
    switch (type) {
      case TransactionType.purchase:
        return Icons.shopping_bag_outlined;
      case TransactionType.subscriptionGrant:
        return Icons.workspace_premium_outlined;
      case TransactionType.generationSpend:
        return Icons.checkroom;
      case TransactionType.refund:
        return Icons.replay_outlined;
      case TransactionType.signupBonus:
        return Icons.card_giftcard_outlined;
    }
  }

  /// Null for entries with no real price data — every current
  /// `addCredits()` call writes `priceInSmallestUnit`/`currencyCode` as
  /// null since real IAP receipt data isn't wired up yet (see known gaps).
  String? _formatPrice(CreditTransaction t) {
    if (t.priceInSmallestUnit == null || t.currencyCode == null) return null;
    final amount = t.priceInSmallestUnit! / 100;
    return '${t.currencyCode} ${amount.toStringAsFixed(2)}';
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return DateFormat('h:mm a').format(dt);
    if (diff.inDays < 2) return 'Yesterday, ${DateFormat('h:mm a').format(dt)}';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return DateFormat('MMM d').format(dt);
  }
}
