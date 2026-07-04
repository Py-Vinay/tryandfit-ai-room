import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/tryon_result.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/services/firestore_service.dart';
import '../../../shared/utils/image_utils.dart';
import '../../../shared/widgets/tryon_thumbnail.dart';

final _historyProvider =
    StreamProvider.family<List<TryOnResult>, String>((ref, uid) {
  return ref.read(firestoreServiceProvider).tryOnHistoryStream(uid);
});

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.profile),
        ),
        title: const Text('Try-on history'),
      ),
      body: SafeArea(
        child: user == null
            ? const Center(child: Text('Sign in to see your history'))
            : _HistoryList(uid: user.uid),
      ),
    );
  }
}

class _HistoryList extends ConsumerWidget {
  const _HistoryList({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(_historyProvider(uid));

    return historyAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) {
        debugPrint('[HistoryScreen] stream error: $e\n$st');
        return Center(
          child: Text('Failed to load history',
              style: Theme.of(context).textTheme.bodySmall),
        );
      },
      data: (results) {
        if (results.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.history,
                    size: 48, color: AppColors.textTertiary),
                const SizedBox(height: AppSpacing.md),
                Text('No try-ons yet',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text('Your generated looks will appear here',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: results.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) =>
              _HistoryTile(result: results[index]),
        );
      },
    );
  }
}

class _HistoryTile extends ConsumerWidget {
  const _HistoryTile({required this.result});

  final TryOnResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = result.outfitName ?? _sourceLabel(result.outfitSource);
    final time = _formatDate(result.createdAt);

    return GestureDetector(
      onTap: () => viewOrDownloadImage(context, result.resultImageUrl),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.accentSurface,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: TryOnThumbnail(result: result),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(time,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                result.isSaved ? Icons.favorite : Icons.favorite_border,
                color: result.isSaved
                    ? AppColors.accentLavender
                    : AppColors.textTertiary,
                size: 20,
              ),
              onPressed: () => ref
                  .read(firestoreServiceProvider)
                  .setSaved(result.id, !result.isSaved),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }

  String _sourceLabel(OutfitSource source) {
    switch (source) {
      case OutfitSource.camera:
        return 'Camera outfit';
      case OutfitSource.gallery:
        return 'Gallery outfit';
      case OutfitSource.aiDescribed:
        return 'AI described look';
      case OutfitSource.catalog:
        return 'Catalog outfit';
    }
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
