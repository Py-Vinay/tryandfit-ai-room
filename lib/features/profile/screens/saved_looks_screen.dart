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

final _savedLooksProvider =
    StreamProvider.family<List<TryOnResult>, String>((ref, uid) {
  return ref.read(firestoreServiceProvider).savedLooksStream(uid);
});

class SavedLooksScreen extends ConsumerWidget {
  const SavedLooksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.profile),
        ),
        title: const Text('Saved looks'),
      ),
      body: SafeArea(
        child: user == null
            ? const Center(child: Text('Sign in to see your saved looks'))
            : _SavedLooksList(uid: user.uid),
      ),
    );
  }
}

class _SavedLooksList extends ConsumerWidget {
  const _SavedLooksList({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedAsync = ref.watch(_savedLooksProvider(uid));

    return savedAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) {
        debugPrint('[SavedLooksScreen] stream error: $e\n$st');
        return Center(
          child: Text('Failed to load saved looks',
              style: Theme.of(context).textTheme.bodySmall),
        );
      },
      data: (results) {
        if (results.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.favorite_outline,
                    size: 48, color: AppColors.textTertiary),
                const SizedBox(height: AppSpacing.md),
                Text('No saved looks yet',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text('Tap the heart on a try-on to save it here',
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
              _SavedLookTile(result: results[index]),
        );
      },
    );
  }
}

class _SavedLookTile extends ConsumerWidget {
  const _SavedLookTile({required this.result});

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
              icon: const Icon(Icons.favorite,
                  color: AppColors.accentLavender, size: 20),
              onPressed: () => ref
                  .read(firestoreServiceProvider)
                  .setSaved(result.id, false),
            ),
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
