import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/outfit.dart';
import '../../../shared/models/outfit_category.dart';
import '../../../shared/services/firestore_service.dart';
import 'analytics_screen.dart';

final _catalogStreamProvider = StreamProvider<List<Outfit>>((ref) {
  return ref.read(firestoreServiceProvider).outfitCatalogStream();
});

final _activeTabProvider = StateProvider<int>((ref) => 0);

/// Hidden admin-only screen (see `AppConfig.developerEmail`) — a "Catalog"
/// / "Analytics" tab switcher, matching the same pattern used on the
/// Outfits tab. Catalog: add/edit/delete real `outfitCatalog` entries
/// (photo URL + affiliate link) by hand, until a real affiliate feed
/// integration exists. Analytics: real usage metrics (see
/// `AnalyticsTab` for exactly what is/isn't real data).
class DeveloperScreen extends ConsumerWidget {
  const DeveloperScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTab = ref.watch(_activeTabProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Developer'),
        actions: [
          if (activeTab == 0)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Add catalog outfit',
              onPressed: () => context.push(AppRoutes.catalogEditor),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: _TabButton(
                      label: 'Catalog',
                      isActive: activeTab == 0,
                      onTap: () => ref.read(_activeTabProvider.notifier).state = 0,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _TabButton(
                      label: 'Analytics',
                      isActive: activeTab == 1,
                      onTap: () => ref.read(_activeTabProvider.notifier).state = 1,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: activeTab == 0 ? const _CatalogTabContent() : const AnalyticsTab(),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogTabContent extends ConsumerWidget {
  const _CatalogTabContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(_catalogStreamProvider);

    return catalog.when(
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

class _TabButton extends StatelessWidget {
  const _TabButton({required this.label, required this.isActive, required this.onTap});

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? AppColors.accent : Colors.transparent,
          border: Border.all(color: isActive ? AppColors.accent : AppColors.border),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: isActive ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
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
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      // ListTile paints its background/ink splashes onto the nearest
      // Material ancestor — wrapping it directly in a colored Container
      // (a plain DecoratedBox) hides those effects and Flutter throws an
      // assertion for it. This Material provides both the fill color and
      // a proper paint target for the ListTile's ink response.
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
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
      ),
    );
  }
}
