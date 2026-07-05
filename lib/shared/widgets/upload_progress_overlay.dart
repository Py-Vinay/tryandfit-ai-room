import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';

/// Dimmed full-screen overlay with a spinner and a status message, shown
/// while a photo is being picked/compressed/saved so a picker screen
/// never looks unresponsive during that gap. Message updates as the
/// operation moves through its steps (e.g. "Preparing your photo…" then
/// "Saving…") rather than a fake numeric percentage, since none of these
/// steps expose real byte-level progress.
class UploadProgressOverlay extends StatelessWidget {
  const UploadProgressOverlay({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 260),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.xl,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.borderStrong),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.accentLight,
                    backgroundColor: AppColors.surface,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
