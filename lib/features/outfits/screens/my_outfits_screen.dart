import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/my_outfit.dart';
import '../../../shared/models/outfit.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/services/firestore_service.dart';
import '../../../shared/widgets/app_bottom_nav.dart';
import 'outfit_detail_screen.dart';

final _activeTabProvider = StateProvider<int>((ref) => 0);

final _myOutfitsStreamProvider =
    StreamProvider.family<List<MyOutfit>, String>((ref, uid) {
  return ref.read(firestoreServiceProvider).myOutfitsStream(uid);
});

final _catalogStreamProvider = StreamProvider<List<Outfit>>((ref) {
  return ref.read(firestoreServiceProvider).outfitCatalogStream();
});

/// Personal outfit collection — a "My outfits" / "Catalog" tab switcher,
/// per product decision (option B of 3 layout mockups shown to the
/// user). Tapping any outfit in either tab opens its detail screen,
/// which is the only place a try-on can be started from (see
/// OutfitDetailScreen) — there is no "generate" action here, by design.
class MyOutfitsScreen extends ConsumerWidget {
  const MyOutfitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTab = ref.watch(_activeTabProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;

    final myOutfits = uid == null
        ? const <MyOutfit>[]
        : ref.watch(_myOutfitsStreamProvider(uid)).valueOrNull ?? const <MyOutfit>[];
    final catalogState = ref.watch(_catalogStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Outfit Collection'),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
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
                      label: 'My outfits',
                      isActive: activeTab == 0,
                      onTap: () => ref.read(_activeTabProvider.notifier).state = 0,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _TabButton(
                      label: 'Catalog',
                      isActive: activeTab == 1,
                      onTap: () => ref.read(_activeTabProvider.notifier).state = 1,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: activeTab == 0
                  ? GridView.builder(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: AppSpacing.md,
                        crossAxisSpacing: AppSpacing.md,
                        childAspectRatio: 0.78,
                      ),
                      itemCount: myOutfits.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return _AddOutfitTile(
                            onTap: () => context.go(AppRoutes.outfitSourcePicker),
                          );
                        }
                        final myOutfit = myOutfits[index - 1];
                        return _MyOutfitTile(
                          myOutfit: myOutfit,
                          onTap: () => context.push(
                            AppRoutes.outfitDetail,
                            extra: OutfitDetailArgs.personal(myOutfit),
                          ),
                          onLongPress: () => _showOutfitOptions(context, ref, myOutfit),
                        );
                      },
                    )
                  : catalogState.when(
                      data: (catalogOutfits) => catalogOutfits.isEmpty
                          ? const Center(child: Text('No catalog outfits yet'))
                          : GridView.builder(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: AppSpacing.md,
                                crossAxisSpacing: AppSpacing.md,
                                childAspectRatio: 0.78,
                              ),
                              itemCount: catalogOutfits.length,
                              itemBuilder: (context, index) {
                                final outfit = catalogOutfits[index];
                                return _CatalogTile(
                                  outfit: outfit,
                                  onTap: () => context.push(
                                    AppRoutes.outfitDetail,
                                    extra: OutfitDetailArgs.catalog(outfit),
                                  ),
                                );
                              },
                            ),
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Center(child: Text('Failed to load catalog: $e')),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showOutfitOptions(
    BuildContext context,
    WidgetRef ref,
    MyOutfit myOutfit,
  ) async {
    final action = await showModalBottomSheet<_OutfitAction>(
      context: context,
      backgroundColor: const Color(0xFF1C182A),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: AppColors.accentLavender),
              title: const Text('Rename'),
              onTap: () => Navigator.of(ctx).pop(_OutfitAction.rename),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.error),
              title: const Text('Remove from collection'),
              onTap: () => Navigator.of(ctx).pop(_OutfitAction.delete),
            ),
          ],
        ),
      ),
    );

    if (!context.mounted) return;
    if (action == _OutfitAction.rename) {
      await _renameOutfit(context, ref, myOutfit);
    } else if (action == _OutfitAction.delete) {
      await _confirmDelete(context, ref, myOutfit);
    }
  }

  Future<void> _renameOutfit(
    BuildContext context,
    WidgetRef ref,
    MyOutfit myOutfit,
  ) async {
    final controller = TextEditingController(text: myOutfit.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C182A),
        title: const Text('Rename outfit'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final value = controller.text.trim();
              Navigator.of(ctx).pop(value.isEmpty ? myOutfit.name : value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newName != null && newName != myOutfit.name) {
      await ref.read(firestoreServiceProvider).renameMyOutfit(myOutfit.id, newName);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    MyOutfit myOutfit,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C182A),
        title: const Text('Remove outfit'),
        content: Text('Remove "${myOutfit.name}" from your collection?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(firestoreServiceProvider).deleteMyOutfit(myOutfit.id);
    }
  }
}

enum _OutfitAction { rename, delete }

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

class _AddOutfitTile extends StatelessWidget {
  const _AddOutfitTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.borderStrong),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: const Center(
          child: Icon(Icons.add, color: AppColors.accentLavender, size: 28),
        ),
      ),
    );
  }
}

class _CatalogTile extends StatelessWidget {
  const _CatalogTile({required this.outfit, required this.onTap});

  final Outfit outfit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg - 1)),
                child: Container(
                  width: double.infinity,
                  color: AppColors.accentSurface,
                  child: outfit.imageUrl.isEmpty
                      ? const Center(
                          child: Icon(Icons.checkroom, size: 36, color: AppColors.accentLavender),
                        )
                      : Image.network(
                          outfit.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Center(
                            child: Icon(Icons.checkroom, size: 36, color: AppColors.accentLavender),
                          ),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(
                outfit.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyOutfitTile extends StatelessWidget {
  const _MyOutfitTile({
    required this.myOutfit,
    required this.onTap,
    required this.onLongPress,
  });

  final MyOutfit myOutfit;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.accentLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg - 1)),
                child: Container(
                  width: double.infinity,
                  color: AppColors.accentSurface,
                  child: myOutfit.photoBase64 != null
                      ? Image.memory(base64Decode(myOutfit.photoBase64!), fit: BoxFit.cover)
                      : const Center(
                          child: Icon(Icons.auto_awesome, size: 36, color: AppColors.accentLavender),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(
                myOutfit.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
