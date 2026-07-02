import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/providers/tryon_session_provider.dart';

/// Captures the USER's own photo (the body the outfit gets applied
/// to) — distinct from the outfit photo captured later in the flow
/// if the person picks the "Take a photo" outfit source. Using
/// image_picker rather than the lower-level `camera` package for the
/// MVP: it gives both camera + gallery access with native permission
/// dialogs handled for us, at the cost of not having a custom in-app
/// viewfinder overlay. See pubspec dependency notes.
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  bool _isCapturing = false;

  Future<void> _capture(ImageSource source) async {
    setState(() => _isCapturing = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: source, imageQuality: 90);
      if (file == null) return;
      ref.read(tryOnSessionProvider.notifier).setUserPhoto(file.path, file.mimeType);
      if (mounted) context.go(AppRoutes.outfitSourcePicker);
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceSunken,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceSunken,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.home),
        ),
        title: const Text('Take your photo'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 150,
                      height: 240,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: AppColors.accentLight.withValues(alpha: 0.5),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(70),
                      ),
                      child: Icon(
                        Icons.person_outline,
                        size: 64,
                        color: AppColors.accentLight.withValues(alpha: 0.4),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl),
                      child: Text(
                        'Stand straight with your full body visible, centered in the guide',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.xl,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _SideButton(
                    icon: Icons.photo_outlined,
                    label: 'Gallery',
                    onTap: _isCapturing ? null : () => _capture(ImageSource.gallery),
                  ),
                  GestureDetector(
                    onTap: _isCapturing ? null : () => _capture(ImageSource.camera),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: AppColors.border, width: 4),
                      ),
                      child: _isCapturing
                          ? const Padding(
                              padding: EdgeInsets.all(20),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.accent,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const _SideButton(
                    icon: Icons.cameraswitch_outlined,
                    label: 'Flip',
                    onTap: null,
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

class _SideButton extends StatelessWidget {
  const _SideButton({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          onPressed: onTap,
          icon: Icon(icon),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surfaceElevated,
            fixedSize: const Size(48, 48),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
