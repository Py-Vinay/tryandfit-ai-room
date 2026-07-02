import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/tryon_result.dart';
import '../../../shared/providers/tryon_session_provider.dart';
import '../../../shared/utils/generation_guard.dart';

/// Three ways to provide the OUTFIT half of a try-on, per product
/// decision: photograph real clothes (camera or gallery), or skip a
/// photo entirely and describe the look in text for AI to generate.
/// This sits alongside the existing catalog rather than replacing it —
/// catalog access is reached via the "browse outfits" link at the
/// bottom, not as a 4th equal-weight card, since it's a secondary path
/// for users who don't have a specific look in mind.
class OutfitSourcePickerScreen extends ConsumerStatefulWidget {
  const OutfitSourcePickerScreen({super.key});

  @override
  ConsumerState<OutfitSourcePickerScreen> createState() => _OutfitSourcePickerScreenState();
}

class _OutfitSourcePickerScreenState extends ConsumerState<OutfitSourcePickerScreen> {
  bool _isPicking = false;

  Future<void> _pickOutfitPhoto(ImageSource source) async {
    setState(() => _isPicking = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: source, imageQuality: 90);
      if (file == null) return;
      if (!mounted) return;
      if (!await spendCreditOrShowDialog(context, ref)) return;
      final outfitSource = source == ImageSource.camera
          ? OutfitSource.camera
          : OutfitSource.gallery;
      ref.read(tryOnSessionProvider.notifier).setOutfitPhoto(file.path, outfitSource, file.mimeType);
      if (mounted) context.go(AppRoutes.processing);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Something went wrong. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.camera),
        ),
        title: const Text('Add an outfit'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Choose how you'd like to add the outfit for your try-on",
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xl),
              _SourceCard(
                icon: Icons.camera_alt_outlined,
                title: 'Take a photo',
                subtitle: 'Use your camera to capture an outfit',
                enabled: !_isPicking,
                onTap: () => _pickOutfitPhoto(ImageSource.camera),
              ),
              const SizedBox(height: AppSpacing.md),
              _SourceCard(
                icon: Icons.photo_outlined,
                title: 'Choose from gallery',
                subtitle: 'Upload an existing photo',
                enabled: !_isPicking,
                onTap: () => _pickOutfitPhoto(ImageSource.gallery),
              ),
              const SizedBox(height: AppSpacing.md),
              _SourceCard(
                icon: Icons.auto_awesome,
                title: 'Describe with AI',
                subtitle: 'No photo needed — just describe the look',
                isHighlighted: true,
                badge: 'New',
                enabled: !_isPicking,
                onTap: () => context.go(AppRoutes.aiDescribeOutfit),
              ),
              const SizedBox(height: AppSpacing.xl),
              Center(
                child: TextButton(
                  onPressed: () => context.go(AppRoutes.outfitCatalog),
                  child: const Text('Or browse our outfit catalog'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isHighlighted = false,
    this.badge,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isHighlighted;
  final String? badge;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: isHighlighted
              ? AppTheme.heroGradient.copyWith(
                  border: Border.all(color: AppColors.borderStrong),
                )
              : BoxDecoration(
                  color: AppColors.surface,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: isHighlighted
                      ? const LinearGradient(
                          colors: [AppColors.accent, AppColors.accentLight],
                        )
                      : null,
                  color: isHighlighted ? null : AppColors.accentSurface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  icon,
                  color: isHighlighted ? Colors.white : AppColors.accentLavender,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(title, style: Theme.of(context).textTheme.titleMedium),
                        if (badge != null) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentSurface,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              badge!.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: AppColors.accentLavender,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}
