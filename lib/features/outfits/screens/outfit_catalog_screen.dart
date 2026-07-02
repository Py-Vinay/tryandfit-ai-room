import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/outfit.dart';
import '../../../shared/models/outfit_category.dart';
import '../../../shared/providers/tryon_session_provider.dart';
import '../../../shared/utils/generation_guard.dart';

final _selectedCategoryFilterProvider = StateProvider<OutfitCategory?>((ref) => null);
final _selectedOutfitProvider = StateProvider<Outfit?>((ref) => null);

/// TODO(backend): replace with a Firestore stream over the
/// `outfitCatalog` collection. Hardcoded here so the screen is fully
/// reviewable/navigable before that collection exists.
const _placeholderOutfits = [
  Outfit(id: '1', name: 'Business formal', imageUrl: '', category: OutfitCategory.jacketCoat, tags: ['Navy blazer set']),
  Outfit(id: '2', name: 'Summer dress', imageUrl: '', category: OutfitCategory.topWear, tags: ['Floral midi']),
  Outfit(id: '3', name: 'Smart casual', imageUrl: '', category: OutfitCategory.topWear, tags: ['Chinos + polo']),
  Outfit(id: '4', name: 'Sportwear', imageUrl: '', category: OutfitCategory.bottomWear, tags: ['Track suit']),
  Outfit(id: '5', name: 'Evening gown', imageUrl: '', category: OutfitCategory.topWear, tags: ['Red formal']),
  Outfit(id: '6', name: 'Winter layer', imageUrl: '', category: OutfitCategory.jacketCoat, tags: ['Turtleneck']),
];

class OutfitCatalogScreen extends ConsumerWidget {
  const OutfitCatalogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeCategory = ref.watch(_selectedCategoryFilterProvider);
    final selected = ref.watch(_selectedOutfitProvider);

    final filtered = activeCategory == null
        ? _placeholderOutfits
        : _placeholderOutfits.where((o) => o.category == activeCategory).toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.outfitSourcePicker),
        ),
        title: const Text('Choose an outfit'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                children: [
                  _CategoryTab(
                    label: 'All',
                    isActive: activeCategory == null,
                    onTap: () => ref.read(_selectedCategoryFilterProvider.notifier).state = null,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  ...OutfitCategory.values.map((category) {
                    return Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: _CategoryTab(
                        label: category.label,
                        isActive: activeCategory == category,
                        onTap: () => ref.read(_selectedCategoryFilterProvider.notifier).state = category,
                      ),
                    );
                  }),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(AppSpacing.lg),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: AppSpacing.md,
                  crossAxisSpacing: AppSpacing.md,
                  childAspectRatio: 0.78,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final outfit = filtered[index];
                  final isSelected = selected?.id == outfit.id;
                  return _OutfitTile(
                    outfit: outfit,
                    isSelected: isSelected,
                    onTap: () => ref.read(_selectedOutfitProvider.notifier).state = outfit,
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: selected == null
                      ? null
                      : () async {
                          if (!await spendCreditOrShowDialog(context, ref)) return;
                          ref.read(tryOnSessionProvider.notifier).selectCatalogOutfit(selected);
                          if (context.mounted) context.go(AppRoutes.processing);
                        },
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: Text(
                    'Generate try-on (${AppConfig.creditsPerGeneration} credit)',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTab extends StatelessWidget {
  const _CategoryTab({required this.label, required this.isActive, required this.onTap});

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? AppColors.accent : Colors.transparent,
          border: Border.all(color: isActive ? AppColors.accent : AppColors.border),
          borderRadius: BorderRadius.circular(AppRadius.pill),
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

class _OutfitTile extends StatelessWidget {
  const _OutfitTile({required this.outfit, required this.isSelected, required this.onTap});

  final Outfit outfit;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: isSelected ? AppColors.accentLight : AppColors.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.accentSurface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg - 1)),
                ),
                child: Stack(
                  children: [
                    const Center(
                      child: Icon(Icons.checkroom, size: 36, color: AppColors.accentLavender),
                    ),
                    if (isSelected)
                      Positioned(
                        top: AppSpacing.sm,
                        right: AppSpacing.sm,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(
                            color: AppColors.accent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check, size: 14, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    outfit.name,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  if (outfit.tags.isNotEmpty)
                    Text(
                      outfit.tags.first,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
