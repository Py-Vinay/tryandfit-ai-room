import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/outfit_category.dart';
import '../../../shared/models/tryon_result.dart';
import '../../../shared/providers/tryon_session_provider.dart';
import '../../../shared/services/firestore_service.dart';
import '../../../shared/utils/image_utils.dart';

class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({super.key});

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  bool _isSaved = false;

  Future<void> _toggleSaved() async {
    final docId = ref.read(tryOnSessionProvider).resultDocId;
    if (docId == null) return;
    final next = !_isSaved;
    setState(() => _isSaved = next);
    await ref.read(firestoreServiceProvider).setSaved(docId, next);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(tryOnSessionProvider);
    final label = _labelFor(session);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.home_outlined),
          onPressed: () {
            ref.read(tryOnSessionProvider.notifier).reset();
            context.go(AppRoutes.home);
          },
        ),
        title: const Text('Your result'),
        actions: [
          IconButton(
            icon: Icon(_isSaved ? Icons.favorite : Icons.favorite_border,
                color: _isSaved ? AppColors.accentLavender : null),
            onPressed: session.resultDocId == null ? null : _toggleSaved,
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () {},
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: AppTheme.heroGradient
                    .copyWith(borderRadius: BorderRadius.zero),
                child: Center(
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 200,
                        height: 280,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: AppColors.borderStrong),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: session.resultImageBytes != null
                            ? _BytesPhoto(bytes: session.resultImageBytes!)
                            : session.resultImageUrl != null
                                ? _PhotoView(path: session.resultImageUrl!)
                                : session.userPhotoPath != null
                                    ? _PhotoView(path: session.userPhotoPath!)
                                    : const Center(
                                        child: Icon(Icons.checkroom,
                                            size: 64,
                                            color: AppColors.accentLavender),
                                      ),
                      ),
                      Positioned(
                        bottom: -14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            borderRadius:
                                BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            label,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Looking sharp!',
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '$label · Generated just now',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              context.go(AppRoutes.outfitSourcePicker),
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Try another'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => viewOrDownloadImage(
                              context, session.resultImageUrl),
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: const Text('Save photo'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ref.read(tryOnSessionProvider.notifier).reset();
                        context.go(AppRoutes.camera);
                      },
                      icon: const Icon(Icons.camera_alt_outlined, size: 16),
                      label: const Text('New try-on'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.accentLavender,
                        side: const BorderSide(color: AppColors.borderStrong),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _labelFor(TryOnSessionState session) {
    if (session.outfitSource == OutfitSource.catalog &&
        session.selectedOutfit != null) {
      return session.selectedOutfit!.name;
    }
    if (session.outfitSource == OutfitSource.aiDescribed &&
        session.aiDescription != null &&
        session.aiDescription!.hasAnyEntry) {
      return session.aiDescription!.filledCategories
          .take(2)
          .map((c) => c.label)
          .join(' + ');
    }
    if (session.outfitSource == OutfitSource.camera) return 'Camera outfit';
    if (session.outfitSource == OutfitSource.gallery) return 'Gallery outfit';
    return 'Your custom look';
  }
}

/// Displays a photo directly from raw bytes — avoids CORS on Flutter Web.
class _BytesPhoto extends StatelessWidget {
  const _BytesPhoto({required this.bytes});
  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      width: double.infinity,
      errorBuilder: (_, __, ___) => const _PhotoError(),
    );
  }
}

/// Displays a photo from a local file path (mobile) or blob URL (web).
class _PhotoView extends StatelessWidget {
  const _PhotoView({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Image.network(path, fit: BoxFit.cover, width: double.infinity,
          errorBuilder: (_, __, ___) => const _PhotoError());
    }
    return Image.file(File(path), fit: BoxFit.cover, width: double.infinity,
        errorBuilder: (_, __, ___) => const _PhotoError());
  }
}

class _PhotoError extends StatelessWidget {
  const _PhotoError();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.broken_image_outlined,
          size: 48, color: AppColors.textTertiary),
    );
  }
}
