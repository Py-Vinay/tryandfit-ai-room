import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/providers/tryon_session_provider.dart';
import '../../../shared/utils/image_utils.dart';
import '../../../shared/widgets/source_card.dart';
import '../../../shared/widgets/upload_progress_overlay.dart';

/// Captures the USER's own photo for a fresh try-on session — reached
/// from Home's "New try-on" button. Uses the same card-list look as the
/// Add an Outfit screen for visual consistency between the two "pick a
/// photo source" moments in the app. The photo becomes this session's
/// photo via `setFreshUserPhoto`, which marks it as just-provided so the
/// very next Try On tap (on whichever outfit is picked next) uses it
/// directly with no re-prompt — see TryOnSessionState.justCapturedUserPhoto.
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  bool _isCapturing = false;
  String _statusMessage = '';

  Future<void> _capture(ImageSource source) async {
    setState(() {
      _isCapturing = true;
      _statusMessage = 'Preparing your photo…';
    });
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: source, imageQuality: 90);
      if (file == null) return;

      final rawBytes = await file.readAsBytes();
      if (!mounted) return;
      final base64Photo = generateStorableImageBase64(rawBytes);
      if (base64Photo == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't read that photo. Please try another one.")),
        );
        return;
      }

      ref.read(tryOnSessionProvider.notifier).setFreshUserPhoto(base64Decode(base64Photo));

      if (mounted) context.go(AppRoutes.myOutfits);
    } catch (e) {
      debugPrint('[CameraScreen] _capture failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Something went wrong: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.home),
        ),
        title: const Text('Add your photo'),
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
                    'Choose how you\'d like to add your photo for this try-on',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SourceCard(
                    icon: Icons.camera_alt_outlined,
                    title: 'Take a photo',
                    subtitle: 'Stand straight with your full body visible',
                    enabled: !_isCapturing,
                    onTap: () => _capture(ImageSource.camera),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SourceCard(
                    icon: Icons.photo_outlined,
                    title: 'Choose from gallery',
                    subtitle: 'Upload an existing photo of yourself',
                    enabled: !_isCapturing,
                    onTap: () => _capture(ImageSource.gallery),
                  ),
                ],
              ),
            ),
            if (_isCapturing) UploadProgressOverlay(message: _statusMessage),
          ],
        ),
      ),
    );
  }
}
