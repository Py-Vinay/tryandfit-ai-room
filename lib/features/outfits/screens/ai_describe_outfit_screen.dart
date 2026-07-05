import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/ai_outfit_description.dart';
import '../../../shared/models/my_outfit.dart';
import '../../../shared/models/outfit_category.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/services/firestore_service.dart';
import '../../../shared/widgets/category_input_field.dart';

/// Local-only state for the in-progress description, separate from
/// tryOnSessionProvider so every keystroke doesn't rebuild the whole
/// session-dependent widget tree — only pushed into the shared session
/// provider once the user taps Generate.
final _aiOutfitDraftProvider = StateProvider<AiOutfitDescription>(
  (ref) => AiOutfitDescription(),
);

/// All 8 categories are presented as equal — no required/optional
/// labeling — per product decision: the user can try a single item
/// (e.g. just Top wear) or describe a full head-to-toe look. The
/// generate action only needs >=1 non-blank field.
class AiDescribeOutfitScreen extends ConsumerWidget {
  const AiDescribeOutfitScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(_aiOutfitDraftProvider);
    final filledCount = draft.filledCount;
    final isReady = filledCount > 0;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.outfitSourcePicker),
        ),
        title: const Text('Describe your outfit'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.lg),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Fill in only what you want to try — one item or a full look, your choice.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                children: OutfitCategory.values.map((category) {
                  return CategoryInputField(
                    icon: category.icon,
                    categoryName: category.label,
                    placeholder: category.placeholder,
                    onChanged: (value) {
                      // AiOutfitDescription wraps a small mutable map by
                      // design (see model) — mutate it in place, then
                      // assign a shallow copy to state so Riverpod sees
                      // a new reference and rebuilds dependents.
                      draft.setText(category, value);
                      ref.read(_aiOutfitDraftProvider.notifier).state =
                          AiOutfitDescription(
                        entries: Map.of({
                          for (final c in draft.filledCategories) c: draft.textFor(c),
                        }),
                      );
                    },
                  );
                }).toList(),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.lg),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: isReady
                          ? () async {
                              final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
                              if (uid == null) return;
                              final name = draft.filledCategories
                                  .map((c) => c.label)
                                  .take(2)
                                  .join(' + ');
                              await ref.read(firestoreServiceProvider).addMyOutfit(
                                    uid: uid,
                                    name: name.isEmpty ? 'AI described look' : name,
                                    source: MyOutfitSource.aiDescribed,
                                    aiDescriptionMap: draft.toMap(),
                                  );
                              ref.read(_aiOutfitDraftProvider.notifier).state =
                                  AiOutfitDescription();
                              if (context.mounted) context.go(AppRoutes.myOutfits);
                            }
                          : null,
                      icon: const Icon(Icons.auto_awesome, size: 18),
                      label: const Text('Save outfit'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    isReady
                        ? '$filledCount ${filledCount == 1 ? "category" : "categories"} selected'
                        : 'Fill in at least one category to continue',
                    style: Theme.of(context).textTheme.bodySmall,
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
