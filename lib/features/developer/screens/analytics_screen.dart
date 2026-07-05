import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/services/firestore_service.dart';

class _AnalyticsData {
  _AnalyticsData({
    required this.totalTryOns,
    required this.completedTryOns,
    required this.totalSignups,
    required this.totalCreditsGivenAway,
    required this.tryOnsByDay,
    required this.signupsByDay,
    required this.topOutfits,
    required this.estimatedCostPerGeneration,
  });

  final int totalTryOns;
  final int completedTryOns;
  final int totalSignups;
  final int totalCreditsGivenAway;

  /// Keyed by 'yyyy-MM-dd', most recent first, last 7 days only.
  final List<MapEntry<String, int>> tryOnsByDay;
  final List<MapEntry<String, int>> signupsByDay;

  /// Outfit name -> try-on count, most-tried first.
  final List<MapEntry<String, int>> topOutfits;

  final double? estimatedCostPerGeneration;

  double? get estimatedTotalCost => estimatedCostPerGeneration == null
      ? null
      : estimatedCostPerGeneration! * totalTryOns;
}

final _analyticsProvider = FutureProvider.autoDispose<_AnalyticsData>((ref) async {
  final service = ref.read(firestoreServiceProvider);
  final results = await Future.wait([
    service.fetchAllTryOnHistoryForAnalytics(),
    service.fetchAllUsersForAnalytics(),
    service.fetchAllCreditLedgerForAnalytics(),
  ]);
  final history = results[0];
  final users = results[1];
  final ledger = results[2];
  final estimatedCost = await service.getEstimatedCostPerGeneration();

  final dayFormat = DateFormat('yyyy-MM-dd');

  final tryOnsByDayMap = <String, int>{};
  final outfitCounts = <String, int>{};
  var completedCount = 0;
  for (final entry in history) {
    final createdAt = entry['createdAt'];
    if (createdAt is DateTime) {
      final key = dayFormat.format(createdAt);
      tryOnsByDayMap[key] = (tryOnsByDayMap[key] ?? 0) + 1;
    }
    if (entry['status'] == 'completed') completedCount++;
    final outfitName = entry['outfitName'] as String?;
    if (outfitName != null && outfitName.isNotEmpty) {
      outfitCounts[outfitName] = (outfitCounts[outfitName] ?? 0) + 1;
    }
  }

  final signupsByDayMap = <String, int>{};
  for (final entry in users) {
    final createdAt = entry['createdAt'];
    if (createdAt is DateTime) {
      final key = dayFormat.format(createdAt);
      signupsByDayMap[key] = (signupsByDayMap[key] ?? 0) + 1;
    }
  }

  var creditsGivenAway = 0;
  for (final entry in ledger) {
    final delta = entry['creditsDelta'] as int? ?? 0;
    if (delta > 0) creditsGivenAway += delta;
  }

  final tryOnsByDay = tryOnsByDayMap.entries.toList()
    ..sort((a, b) => b.key.compareTo(a.key));
  final signupsByDay = signupsByDayMap.entries.toList()
    ..sort((a, b) => b.key.compareTo(a.key));
  final topOutfits = outfitCounts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return _AnalyticsData(
    totalTryOns: history.length,
    completedTryOns: completedCount,
    totalSignups: users.length,
    totalCreditsGivenAway: creditsGivenAway,
    tryOnsByDay: tryOnsByDay.take(7).toList(),
    signupsByDay: signupsByDay.take(7).toList(),
    topOutfits: topOutfits.take(10).toList(),
    estimatedCostPerGeneration: estimatedCost,
  );
});

/// Usage analytics content for the Developer screen's "Analytics" tab —
/// everything here is computed from real Firestore data (try-ons,
/// signups, credits given away), except the estimated cost figure, which
/// is a manually-set number multiplied by try-on count (the app has no
/// real integration with Google Cloud's Billing API). Revenue/margin/
/// profit are deliberately not shown — in-app purchases are still a
/// no-op placeholder, so there is no real revenue yet.
///
/// Kept deliberately simple: plain Containers throughout (no ListTile,
/// no GridView) since both caused real Flutter Web rendering bugs during
/// development — a ListTile inside a colored Container hides its own ink
/// effects and throws an assertion, and a GridView nested inside a
/// ListView triggered layout assertions. Editing the estimated cost goes
/// through a plain dialog with its own short-lived controller rather
/// than a persistent inline TextField, which avoids needing to
/// synchronize a controller's text with async provider data during
/// build (an earlier version did this and caused a blank-screen bug).
class AnalyticsTab extends ConsumerWidget {
  const AnalyticsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsState = ref.watch(_analyticsProvider);

    return analyticsState.when(
      data: (data) => _buildContent(context, ref, data),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Failed to load analytics: $e')),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, _AnalyticsData data) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(_analyticsProvider),
          ),
        ),
        const _SectionHeader('Usage'),
        Row(
          children: [
            Expanded(
              child: _StatCard(label: 'Total try-ons', value: '${data.totalTryOns}'),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _StatCard(label: 'Completed', value: '${data.completedTryOns}'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _StatCard(label: 'Total signups', value: '${data.totalSignups}'),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _StatCard(
                  label: 'Credits given away', value: '${data.totalCreditsGivenAway}'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxl),
        const _SectionHeader('Estimated API cost'),
        _EstimatedCostCard(
          estimatedCostPerGeneration: data.estimatedCostPerGeneration,
          estimatedTotalCost: data.estimatedTotalCost,
          totalTryOns: data.totalTryOns,
          onEdit: () => _showEditCostDialog(context, ref, data.estimatedCostPerGeneration),
        ),
        const SizedBox(height: AppSpacing.xxl),
        const _SectionHeader('Try-ons by day (last 7)'),
        _DayCountList(entries: data.tryOnsByDay, emptyLabel: 'No try-ons yet'),
        const SizedBox(height: AppSpacing.xxl),
        const _SectionHeader('Signups by day (last 7)'),
        _DayCountList(entries: data.signupsByDay, emptyLabel: 'No signups yet'),
        const SizedBox(height: AppSpacing.xxl),
        const _SectionHeader('Most tried-on outfits'),
        if (data.topOutfits.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Text('No outfits tried yet'),
          )
        else
          ...data.topOutfits.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: _RankedRow(label: entry.key, count: entry.value),
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }

  Future<void> _showEditCostDialog(
    BuildContext context,
    WidgetRef ref,
    double? currentValue,
  ) async {
    final controller = TextEditingController(
      text: currentValue != null ? currentValue.toStringAsFixed(4) : '',
    );
    final newValue = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C182A),
        title: const Text('Estimated cost per generation'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: 'USD, e.g. 0.02'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              Navigator.of(ctx).pop(value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newValue != null && newValue >= 0) {
      await ref.read(firestoreServiceProvider).setEstimatedCostPerGeneration(newValue);
      ref.invalidate(_analyticsProvider);
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Text(label, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: AppColors.accentLavender),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _EstimatedCostCard extends StatelessWidget {
  const _EstimatedCostCard({
    required this.estimatedCostPerGeneration,
    required this.estimatedTotalCost,
    required this.totalTryOns,
    required this.onEdit,
  });

  final double? estimatedCostPerGeneration;
  final double? estimatedTotalCost;
  final int totalTryOns;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Not real billing data — this is your own estimate of what one '
            'generation costs, multiplied by the try-on count above.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                estimatedCostPerGeneration != null
                    ? '\$${estimatedCostPerGeneration!.toStringAsFixed(4)} / generation'
                    : 'Not set',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.accentLavender,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              TextButton(onPressed: onEdit, child: const Text('Edit')),
            ],
          ),
          if (estimatedTotalCost != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Estimated total: \$${estimatedTotalCost!.toStringAsFixed(2)} across $totalTryOns try-ons',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _DayCountList extends StatelessWidget {
  const _DayCountList({required this.entries, required this.emptyLabel});

  final List<MapEntry<String, int>> entries;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(emptyLabel),
      );
    }
    return Column(
      children: entries.map((entry) {
        final date = DateTime.tryParse(entry.key);
        final label = date != null ? DateFormat('MMM d, yyyy').format(date) : entry.key;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: _RankedRow(label: label, count: entry.value),
        );
      }).toList(),
    );
  }
}

class _RankedRow extends StatelessWidget {
  const _RankedRow({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label)),
          Text(
            '$count',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.accentLavender,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
