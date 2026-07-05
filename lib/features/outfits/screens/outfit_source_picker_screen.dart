import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/my_outfit.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/services/firestore_service.dart';
import '../../../shared/utils/image_utils.dart';
import '../../../shared/widgets/source_card.dart';
import '../../../shared/widgets/upload_progress_overlay.dart';

/// Two ways to add a photo-based outfit to the personal collection
/// (camera or gallery), plus a text-only path via "Describe with AI".
/// Reached from the "+" button on the Outfit Collection screen — picking
/// a source here SAVES the outfit into the collection, it does not
/// generate a try-on (that only happens from a saved outfit's detail
/// screen via its "Try on" button).
class OutfitSourcePickerScreen extends ConsumerStatefulWidget {
  const OutfitSourcePickerScreen({super.key});

  @override
  ConsumerState<OutfitSourcePickerScreen> createState() => _OutfitSourcePickerScreenState();
}

class _OutfitSourcePickerScreenState extends ConsumerState<OutfitSourcePickerScreen> {
  bool _isPicking = false;
  String _statusMessage = '';

  Future<void> _pickOutfitPhoto(ImageSource source) async {
    setState(() {
      _isPicking = true;
      _statusMessage = 'Preparing your photo…';
    });
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: source, imageQuality: 90);
      if (file == null) return;
      if (!mounted) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final base64 = generateStorableImageBase64(bytes);
      if (base64 == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't read that photo. Please try another one.")),
        );
        return;
      }

      final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
      if (uid == null) return;

      setState(() => _statusMessage = 'Saving to your collection…');
      await ref.read(firestoreServiceProvider).addMyOutfit(
            uid: uid,
            name: 'My outfit',
            source: source == ImageSource.camera
                ? MyOutfitSource.camera
                : MyOutfitSource.gallery,
            photoBase64: base64,
          );

      if (mounted) context.go(AppRoutes.myOutfits);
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
          onPressed: () => context.go(AppRoutes.myOutfits),
        ),
        title: const Text('Add an outfit'),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Choose how you'd like to add this outfit to your collection",
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SourceCard(
                    icon: Icons.camera_alt_outlined,
                    title: 'Take a photo',
                    subtitle: 'Use your camera to capture an outfit',
                    enabled: !_isPicking,
                    onTap: () => _pickOutfitPhoto(ImageSource.camera),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SourceCard(
                    icon: Icons.photo_outlined,
                    title: 'Choose from gallery',
                    subtitle: 'Upload an existing photo',
                    enabled: !_isPicking,
                    onTap: () => _pickOutfitPhoto(ImageSource.gallery),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SourceCard(
                    icon: Icons.auto_awesome,
                    title: 'Describe with AI',
                    subtitle: 'No photo needed — just describe the look',
                    isHighlighted: true,
                    badge: 'New',
                    enabled: !_isPicking,
                    onTap: () => context.go(AppRoutes.aiDescribeOutfit),
                  ),
                ],
              ),
            ),
            if (_isPicking) UploadProgressOverlay(message: _statusMessage),
          ],
        ),
      ),
    );
  }
}
