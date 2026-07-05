import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/ai_outfit_description.dart';
import '../../../shared/models/my_outfit.dart';
import '../../../shared/models/outfit.dart';
import '../../../shared/models/tryon_result.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/providers/tryon_session_provider.dart';
import '../../../shared/utils/generation_guard.dart';
import '../../../shared/utils/image_utils.dart';
import '../../../shared/widgets/upload_progress_overlay.dart';

/// Which kind of outfit this detail screen is showing — exactly one of
/// the two is set. Passed via go_router's `extra` rather than a shared
/// provider, since it's a one-shot navigation argument.
class OutfitDetailArgs {
  const OutfitDetailArgs.catalog(this.outfit) : myOutfit = null;
  const OutfitDetailArgs.personal(this.myOutfit) : outfit = null;

  final Outfit? outfit;
  final MyOutfit? myOutfit;
}

class OutfitDetailScreen extends ConsumerStatefulWidget {
  const OutfitDetailScreen({super.key, required this.args});

  final OutfitDetailArgs args;

  @override
  ConsumerState<OutfitDetailScreen> createState() => _OutfitDetailScreenState();
}

class _OutfitDetailScreenState extends ConsumerState<OutfitDetailScreen> {
  bool _isBusy = false;
  String _statusMessage = '';

  String get _name => widget.args.outfit?.name ?? widget.args.myOutfit!.name;

  /// Only catalog outfits can have an affiliate link (see the Developer
  /// screen) — personal outfits are never products, so no lookup there.
  String? get _affiliateLink => widget.args.outfit?.affiliateLink;

  Future<void> _openAffiliateLink(BuildContext context) async {
    final link = _affiliateLink;
    if (link == null || link.isEmpty) return;
    final launched = await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open that link')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Text(_name),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildPreview(context)),
                  const SizedBox(height: AppSpacing.xl),
                  if (_affiliateLink != null && _affiliateLink!.isNotEmpty) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _openAffiliateLink(context),
                        icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                        label: const Text('Buy this'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isBusy ? null : _startTryOn,
                      icon: const Icon(Icons.auto_awesome, size: 18),
                      label: const Text(
                        'Try on (${AppConfig.creditsPerGeneration} credit)',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_isBusy) UploadProgressOverlay(message: _statusMessage),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview(BuildContext context) {
    final myOutfit = widget.args.myOutfit;
    final catalogOutfit = widget.args.outfit;

    String? base64Photo;
    List<String>? descriptionLines;

    if (myOutfit != null) {
      base64Photo = myOutfit.photoBase64;
      if (myOutfit.aiDescriptionMap != null) {
        descriptionLines = myOutfit.aiDescriptionMap!.entries
            .map((e) => '${e.key}: ${e.value}')
            .toList();
      }
    }

    final catalogImageUrl = catalogOutfit?.imageUrl;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.accentSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: base64Photo != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Image.memory(
                base64Decode(base64Photo),
                fit: BoxFit.cover,
                width: double.infinity,
              ),
            )
          : catalogImageUrl != null && catalogImageUrl.isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: Image.network(
                    catalogImageUrl,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(Icons.broken_image_outlined,
                          size: 48, color: AppColors.accentLavender),
                    ),
                  ),
                )
              : Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.checkroom, size: 48, color: AppColors.accentLavender),
                    if (catalogOutfit != null && catalogOutfit.tags.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Text(catalogOutfit.tags.first, textAlign: TextAlign.center),
                    ],
                    if (descriptionLines != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      ...descriptionLines.map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Text(line, textAlign: TextAlign.center),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Future<void> _startTryOn() async {
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
    if (uid == null) return;

    // Only skip the photo prompt for the one attempt right after "New
    // try-on" (Home -> Camera) — that's the sole meaning of
    // justCapturedUserPhoto, a one-shot flag cleared the moment any
    // outfit is picked (see _withFreshOutfit). Arriving here any other
    // way (e.g. straight from the Outfits tab, or picking a second
    // outfit later in the same session) always asks.
    final existingSession = ref.read(tryOnSessionProvider);
    final useSessionPhotoDirectly = existingSession.justCapturedUserPhoto;

    _PhotoChoice? choice;
    if (!useSessionPhotoDirectly) {
      choice = await _askPhotoChoice();
      if (choice == null || !mounted) return;
    }

    setState(() {
      _isBusy = true;
      _statusMessage = 'Setting up your photo…';
    });
    try {
      Uint8List? userBytes;
      if (useSessionPhotoDirectly) {
        userBytes = existingSession.userPhotoBytes ??
            await XFile(existingSession.userPhotoPath!).readAsBytes();
      } else {
        final picker = ImagePicker();
        final source =
            choice == _PhotoChoice.takeNew ? ImageSource.camera : ImageSource.gallery;
        final file = await picker.pickImage(source: source, imageQuality: 90);
        if (file == null) return;
        setState(() => _statusMessage = 'Preparing your photo…');
        final rawBytes = await file.readAsBytes();
        final base64Photo = generateStorableImageBase64(rawBytes);
        if (base64Photo == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Couldn't read that photo. Please try another one.")),
            );
          }
          return;
        }
        userBytes = base64Decode(base64Photo);
      }

      if (!mounted) return;

      final sessionNotifier = ref.read(tryOnSessionProvider.notifier);
      sessionNotifier.setUserPhotoBytes(userBytes);

      final myOutfit = widget.args.myOutfit;
      final catalogOutfit = widget.args.outfit;
      if (catalogOutfit != null) {
        sessionNotifier.selectCatalogOutfit(catalogOutfit);
      } else if (myOutfit!.source == MyOutfitSource.aiDescribed) {
        sessionNotifier.updateAiDescription(
          AiOutfitDescription.fromMap(myOutfit.aiDescriptionMap ?? const {}),
        );
      } else {
        final outfitSource = myOutfit.source == MyOutfitSource.camera
            ? OutfitSource.camera
            : OutfitSource.gallery;
        sessionNotifier.setOutfitPhotoBytes(
          base64Decode(myOutfit.photoBase64!),
          outfitSource,
        );
      }

      if (!mounted) return;
      setState(() => _statusMessage = 'Starting your try-on…');
      if (!await spendCreditOrShowDialog(context, ref)) return;
      if (mounted) context.go(AppRoutes.processing);
    } catch (e) {
      debugPrint('[OutfitDetailScreen] _startTryOn failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Something went wrong: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<_PhotoChoice?> _askPhotoChoice() {
    return showModalBottomSheet<_PhotoChoice>(
      context: context,
      backgroundColor: const Color(0xFF1C182A),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Choose a photo of yourself for this try-on',
                  style: Theme.of(ctx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppColors.accentLavender),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(ctx).pop(_PhotoChoice.takeNew),
            ),
            ListTile(
              leading: const Icon(Icons.photo_outlined, color: AppColors.accentLavender),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(ctx).pop(_PhotoChoice.chooseGallery),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}

enum _PhotoChoice { takeNew, chooseGallery }
