import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/router/app_routes.dart';
import '../providers/auth_provider.dart';
import '../providers/credits_provider.dart';
import '../services/firestore_service.dart';

/// Spends 1 credit and returns true if successful.
/// For signed-in users: runs an atomic Firestore transaction.
/// For guests: checks the local count only (not persisted).
/// Shows an out-of-credits dialog and returns false if insufficient.
Future<bool> spendCreditOrShowDialog(
    BuildContext context, WidgetRef ref) async {
  final uid = ref.read(firebaseAuthProvider).currentUser?.uid;

  if (uid == null) {
    // Guest — check local derived count, no Firestore deduction
    if (ref.read(creditsProvider) < AppConfig.creditsPerGeneration) {
      _showOutOfCreditsDialog(context);
      return false;
    }
    return true;
  }

  try {
    final spent =
        await ref.read(firestoreServiceProvider).spendCredit(uid);
    if (!spent && context.mounted) _showOutOfCreditsDialog(context);
    return spent;
  } on FirebaseException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not verify credits. Please try again.')),
      );
    }
    return false;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not verify credits. Please try again.')),
      );
    }
    return false;
  }
}

void _showOutOfCreditsDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF1C182A),
      title: const Text('Out of credits'),
      content: const Text(
        'You need 1 credit to generate a try-on. Buy more to continue.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            context.go(AppRoutes.credits);
          },
          child: const Text('Buy credits'),
        ),
      ],
    ),
  );
}
