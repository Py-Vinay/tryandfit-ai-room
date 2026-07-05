import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/models/tryon_result.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/providers/tryon_session_provider.dart';
import '../../../shared/services/firestore_service.dart';
import '../../../shared/services/gemini_service.dart';
import '../../../shared/utils/image_utils.dart';

class ProcessingScreen extends ConsumerStatefulWidget {
  const ProcessingScreen({super.key});

  @override
  ConsumerState<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends ConsumerState<ProcessingScreen> {
  int _activeStep = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _runUploadFlow();
  }

  Future<void> _runUploadFlow() async {
    final session = ref.read(tryOnSessionProvider);
    final storage = ref.read(storageServiceProvider);
    final gemini = ref.read(geminiServiceProvider);
    final sessionId = DateTime.now().millisecondsSinceEpoch.toString();
    const photoCounter = 1;
    const userImageName = 'user_photo_$photoCounter';
    const outfitImageName = 'outfit_photo_$photoCounter';

    try {
      // Step 0 — upload user photo. Prefer already-in-memory bytes (set
      // when the photo came from a default photo or a saved outfit's
      // base64) over re-reading a picked file's local path — see
      // TryOnSessionState.userPhotoBytes.
      setState(() => _activeStep = 0);
      final userBytes = session.userPhotoBytes ??
          await XFile(session.userPhotoPath!).readAsBytes();
      final userPhotoUrl = await storage.uploadBytes(
        bytes: userBytes,
        filename: userImageName,
        sessionId: sessionId,
      );

      if (!mounted) return;
      setState(() => _activeStep = 1);

      // Step 1 — upload outfit photo if camera/gallery source
      String? outfitPhotoUrl;
      Uint8List? outfitBytes;
      String? fetchedOutfitMimeType;
      if (session.outfitSource == OutfitSource.camera ||
          session.outfitSource == OutfitSource.gallery) {
        outfitBytes = session.outfitPhotoBytes ??
            await XFile(session.outfitPhotoPath!).readAsBytes();
        outfitPhotoUrl = await storage.uploadBytes(
          bytes: outfitBytes,
          filename: outfitImageName,
          sessionId: sessionId,
        );
      } else if (session.outfitSource == OutfitSource.catalog &&
          (session.selectedOutfit?.imageUrl.isNotEmpty ?? false)) {
        outfitPhotoUrl = session.selectedOutfit!.imageUrl;
        // Catalog outfits can now have a real product photo (added via
        // the Developer screen) — fetch it so Gemini gets the actual
        // swap prompt with a reference image, instead of silently
        // falling back to the much weaker text-only description path
        // (the only option back when catalog entries were placeholder-
        // only with no real photo — that fallback is why a real photo's
        // exact color/collar style wasn't being reproduced). If the
        // fetch fails for any reason (dead link, CORS on that specific
        // host, network hiccup), fall back to the description path
        // rather than failing the whole generation.
        try {
          final response = await http.get(Uri.parse(outfitPhotoUrl));
          if (response.statusCode == 200) {
            outfitBytes = response.bodyBytes;
            // Strip any "; charset=..." suffix some CDNs add — Gemini's
            // InlineDataPart wants a bare mime type like "image/jpeg".
            fetchedOutfitMimeType = response.headers['content-type']?.split(';').first.trim();
          } else {
            debugPrint('[ProcessingScreen] catalog image fetch returned ${response.statusCode}');
          }
        } catch (e) {
          debugPrint('[ProcessingScreen] catalog image fetch failed: $e');
        }
      }

      if (!mounted) return;
      setState(() => _activeStep = 2);

      // Store uploaded URLs in session
      ref.read(tryOnSessionProvider.notifier).setUploadedUrls(
            sessionId: sessionId,
            userPhotoUrl: userPhotoUrl,
            outfitPhotoUrl: outfitPhotoUrl,
          );

      final userPhotoThumbnailBase64 = generateThumbnailBase64(userBytes);

      // Save initial Firestore record (status: pending)
      final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
      String? docId;
      if (uid != null) {
        final outfitName = session.selectedOutfit?.name ??
            (session.aiDescription != null ? 'AI described look' : null);
        docId = await ref.read(firestoreServiceProvider).saveTryOnResult(
              uid: uid,
              sessionId: sessionId,
              userPhotoUrl: userPhotoUrl,
              userPhotoThumbnailBase64: userPhotoThumbnailBase64,
              outfitSource: session.outfitSource!,
              outfitPhotoUrl: outfitPhotoUrl,
              outfitId: session.selectedOutfit?.id,
              outfitName: outfitName,
            );
        ref.read(tryOnSessionProvider.notifier).setResultDocId(docId);
      }

      // Step 2 — call Gemini to generate the try-on.
      final resultBytes = await gemini.generateTryOn(
        userPhotoBytes: userBytes,
        userImageName: userImageName,
        userPhotoMimeType: session.userPhotoBytes != null
            ? 'image/jpeg'
            : session.userPhotoMimeType,
        outfitPhotoBytes: outfitBytes,
        outfitImageName: outfitBytes != null ? outfitImageName : null,
        outfitPhotoMimeType: fetchedOutfitMimeType ??
            (session.outfitPhotoBytes != null
                ? 'image/jpeg'
                : session.outfitPhotoMimeType),
        aiDescription: session.aiDescription,
        outfitSource: session.outfitSource,
        outfitName: session.selectedOutfit?.name,
      );

      if (!mounted) return;

      // Store bytes immediately so the result screen can display without CORS
      ref.read(tryOnSessionProvider.notifier).setResultImageBytes(resultBytes);

      // Upload the generated image and update Firestore
      final resultImageUrl = await storage.uploadGeneratedImage(
        bytes: resultBytes,
        sessionId: sessionId,
      );

      ref.read(tryOnSessionProvider.notifier).setResultImageUrl(resultImageUrl);

      if (uid != null && docId != null) {
        // Thumbnail of the actual generated look (new outfit), not the
        // original upload — this is what History/Saved Looks should show.
        final resultThumbnailBase64 = generateThumbnailBase64(resultBytes);
        await ref.read(firestoreServiceProvider).completeTryOn(
              docId,
              resultImageUrl,
              resultThumbnailBase64: resultThumbnailBase64,
            );
      }

      if (!mounted) return;
      context.go(AppRoutes.result);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message ?? 'Upload failed. Please try again.');
    } catch (e) {
      if (!mounted) return;
      final raw = e.toString();
      debugPrint('TryOn error: $raw');
      final codeMatch = RegExp(r'Gemini API error (\d+)').firstMatch(raw);
      final msg = codeMatch != null
          ? 'AI generation failed (HTTP ${codeMatch.group(1)}). See terminal.'
          : raw.length > 160
              ? '${raw.substring(0, 160)}…'
              : raw;
      setState(() => _errorMessage = msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) {
      return Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.of(context).size.height -
                    MediaQuery.of(context).padding.top -
                    MediaQuery.of(context).padding.bottom -
                    AppSpacing.xl * 2,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline,
                      size: 48, color: AppColors.error),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Generation failed',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() => _errorMessage = null);
                        _runUploadFlow();
                      },
                      child: const Text('Retry'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => context.go(AppRoutes.outfitSourcePicker),
                      child: const Text('Go back'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 72,
                  height: 72,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.accentLight,
                    backgroundColor: AppColors.surfaceElevated,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Creating your look...',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Uploading and preparing your photos.\nThis takes a few seconds.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xxl),
                _StepRow(
                  label: 'Uploading your photo',
                  state: _stateFor(0),
                ),
                const SizedBox(height: AppSpacing.sm),
                _StepRow(
                  label: 'Uploading outfit',
                  state: _stateFor(1),
                ),
                const SizedBox(height: AppSpacing.sm),
                _StepRow(
                  label: 'Generating your look',
                  state: _stateFor(2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _StepState _stateFor(int index) {
    if (index < _activeStep) return _StepState.done;
    if (index == _activeStep) return _StepState.active;
    return _StepState.pending;
  }
}

enum _StepState { pending, active, done }

class _StepRow extends StatelessWidget {
  const _StepRow({required this.label, required this.state});

  final String label;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final IconData icon;

    switch (state) {
      case _StepState.done:
        bg = AppColors.successSurface;
        fg = AppColors.success;
        icon = Icons.check;
        break;
      case _StepState.active:
        bg = AppColors.accentSurface;
        fg = AppColors.accentLavender;
        icon = Icons.auto_awesome;
        break;
      case _StepState.pending:
        bg = AppColors.surface;
        fg = AppColors.textTertiary;
        icon = Icons.radio_button_unchecked;
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: AppSpacing.md),
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: fg)),
        ],
      ),
    );
  }
}
