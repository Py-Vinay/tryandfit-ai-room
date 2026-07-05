import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/outfit.dart';
import '../../../shared/models/outfit_category.dart';
import '../../../shared/services/firestore_service.dart';

final _catalogStreamProvider = StreamProvider<List<Outfit>>((ref) {
  return ref.read(firestoreServiceProvider).outfitCatalogStream();
});

/// Hidden admin-only screen (see `AppConfig.developerEmail`) for managing
/// the shared `outfitCatalog` collection — add/edit/delete real product
/// entries (photo URL + affiliate link) by hand, until a real affiliate
/// feed integration exists.
class DeveloperScreen extends ConsumerWidget {
  const DeveloperScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(_catalogStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Developer — Catalog'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add catalog outfit',
            onPressed: () => context.push(AppRoutes.catalogEditor),
          ),
        ],
      ),
      body: SafeArea(
        child: catalog.when(
          data: (outfits) => outfits.isEmpty
              ? const Center(child: Text('No catalog outfits yet — tap + to add one'))
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: outfits.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final outfit = outfits[index];
                    return _CatalogRow(
                      outfit: outfit,
                      onTap: () => context.push(AppRoutes.catalogEditor, extra: outfit),
                      onDelete: () => _confirmDelete(context, ref, outfit),
                    );
                  },
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Failed to load catalog: $e')),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, Outfit outfit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C182A),
        title: const Text('Delete catalog outfit'),
        content: Text('Delete "${outfit.name}" from the catalog? This removes it for all users.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(firestoreServiceProvider).deleteCatalogOutfit(outfit.id);
    }
  }
}

class _CatalogRow extends StatelessWidget {
  const _CatalogRow({required this.outfit, required this.onTap, required this.onDelete});

  final Outfit outfit;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: ListTile(
        onTap: onTap,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: SizedBox(
            width: 44,
            height: 44,
            child: outfit.imageUrl.isEmpty
                ? const ColoredBox(
                    color: AppColors.accentSurface,
                    child: Icon(Icons.checkroom, color: AppColors.accentLavender, size: 20),
                  )
                : Image.network(
                    outfit.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const ColoredBox(
                      color: AppColors.accentSurface,
                      child: Icon(Icons.broken_image_outlined, color: AppColors.accentLavender, size: 20),
                    ),
                  ),
          ),
        ),
        title: Text(outfit.name),
        subtitle: Text(
          outfit.affiliateLink != null && outfit.affiliateLink!.isNotEmpty
              ? '${outfit.category.label} · has affiliate link'
              : outfit.category.label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: AppColors.error),
          onPressed: onDelete,
        ),
      ),
    );
  }
}
