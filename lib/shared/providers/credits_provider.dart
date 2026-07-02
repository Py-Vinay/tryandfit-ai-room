import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import 'auth_provider.dart';

/// Current credit balance, streamed from the user's Firestore doc.
/// Falls back to freeCreditsOnSignup while the doc is loading or for guests.
final creditsProvider = Provider<int>((ref) {
  return ref.watch(userDocProvider).valueOrNull?.credits ??
      AppConfig.freeCreditsOnSignup;
});
