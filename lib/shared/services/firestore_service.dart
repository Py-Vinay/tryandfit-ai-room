import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../models/tryon_result.dart';
import '../models/credit_transaction.dart';
import '../models/my_outfit.dart';
import '../models/outfit.dart';
import '../models/outfit_category.dart';
import '../../core/constants/app_constants.dart';

class FirestoreService {
  final _db = FirebaseFirestore.instance;

  DocumentReference _userDoc(String uid) => _db.collection('users').doc(uid);
  CollectionReference get _history => _db.collection('tryOnHistory');
  CollectionReference get _ledger => _db.collection('creditLedger');
  CollectionReference get _myOutfits => _db.collection('myOutfits');
  CollectionReference get _catalog => _db.collection('outfitCatalog');
  CollectionReference get _users => _db.collection('users');
  DocumentReference get _analyticsConfig => _db.collection('appConfig').doc('analytics');

  Stream<UserModel?> userStream(String uid) {
    return _userDoc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      final data = Map<String, dynamic>.from(snap.data() as Map);
      _convertTimestamps(data);
      return UserModel.fromMap(data, uid);
    });
  }

  Future<void> createOrUpdateUser(fb_auth.User user) async {
    final ref = _userDoc(user.uid);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'email': user.email ?? '',
        'displayName': user.displayName ?? 'there',
        'photoUrl': user.photoURL,
        'credits': AppConfig.freeCreditsOnSignup,
        'createdAt': FieldValue.serverTimestamp(),
        'isSubscribed': false,
        'subscriptionExpiresAt': null,
      });
      await _ledger.add({
        'userId': user.uid,
        'type': 'signupBonus',
        'creditsDelta': AppConfig.freeCreditsOnSignup,
        'productId': null,
        'priceInSmallestUnit': null,
        'currencyCode': null,
        'relatedTryOnId': null,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.update({
        'displayName': user.displayName ?? '',
        'photoUrl': user.photoURL,
      });
    }
  }

  /// Atomically checks and decrements 1 credit.
  /// Returns false if balance is insufficient.
  /// Creates the user doc if it's missing (race on first sign-in).
  Future<bool> spendCredit(String uid) {
    return _db.runTransaction<bool>((txn) async {
      final ref = _userDoc(uid);
      final snap = await txn.get(ref);

      if (!snap.exists) {
        // Doc not yet created (race between createOrUpdateUser and first generation).
        // Create it now so txn.update doesn't throw NOT_FOUND.
        txn.set(ref, {
          'email': '',
          'displayName': '',
          'photoUrl': null,
          'credits': AppConfig.freeCreditsOnSignup - AppConfig.creditsPerGeneration,
          'createdAt': FieldValue.serverTimestamp(),
          'isSubscribed': false,
          'subscriptionExpiresAt': null,
        });
        return true;
      }

      final credits =
          (snap.data() as Map<String, dynamic>?)?['credits'] as int? ?? 0;
      if (credits < AppConfig.creditsPerGeneration) return false;
      txn.update(ref,
          {'credits': FieldValue.increment(-AppConfig.creditsPerGeneration)});
      return true;
    });
  }

  Future<void> addCredits(String uid, int amount, {String? productId}) async {
    await _userDoc(uid).update({'credits': FieldValue.increment(amount)});
    await _ledger.add({
      'userId': uid,
      'type': productId != null ? 'purchase' : 'signupBonus',
      'creditsDelta': amount,
      'productId': productId,
      'priceInSmallestUnit': null,
      'currencyCode': null,
      'relatedTryOnId': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> saveTryOnResult({
    required String uid,
    required String sessionId,
    required String userPhotoUrl,
    String? userPhotoThumbnailBase64,
    required OutfitSource outfitSource,
    String? outfitPhotoUrl,
    String? outfitId,
    String? outfitName,
    String? aiPromptUsed,
  }) async {
    final doc = await _history.add({
      'userId': uid,
      'sessionId': sessionId,
      'userPhotoUrl': userPhotoUrl,
      'userPhotoThumbnailBase64': userPhotoThumbnailBase64,
      'outfitSource': outfitSource.name,
      'outfitPhotoUrl': outfitPhotoUrl,
      'outfitId': outfitId,
      'outfitName': outfitName,
      'aiPromptUsed': aiPromptUsed,
      'status': TryOnStatus.pending.name,
      'resultImageUrl': null,
      'errorMessage': null,
      'creditsCost': AppConfig.creditsPerGeneration,
      'createdAt': FieldValue.serverTimestamp(),
      'completedAt': null,
      'isSaved': false,
    });
    return doc.id;
  }

  Future<void> completeTryOn(
    String docId,
    String resultImageUrl, {
    String? resultThumbnailBase64,
  }) async {
    await _history.doc(docId).update({
      'resultImageUrl': resultImageUrl,
      'resultThumbnailBase64': resultThumbnailBase64,
      'status': TryOnStatus.completed.name,
      'completedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setSaved(String docId, bool isSaved) async {
    await _history.doc(docId).update({'isSaved': isSaved});
  }

  Stream<List<TryOnResult>> tryOnHistoryStream(String uid) {
    return _history
        .where('userId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map((snap) => snap.docs.map((doc) {
              final data = Map<String, dynamic>.from(doc.data() as Map);
              _convertTimestamps(data);
              return TryOnResult.fromMap(data, doc.id);
            }).toList());
  }

  Stream<List<CreditTransaction>> creditLedgerStream(String uid) {
    return _ledger
        .where('userId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map((doc) {
              final data = Map<String, dynamic>.from(doc.data() as Map);
              _convertTimestamps(data);
              return CreditTransaction.fromMap(data, doc.id);
            }).toList());
  }

  /// Total number of try-on attempts for the profile screen's stat row.
  /// A plain (uncapped) snapshot listener rather than `tryOnHistoryStream`
  /// (which is `.limit(20)`) or a `.count()` aggregation query — the
  /// installed cloud_firestore version only supports one-time aggregate
  /// fetches, not live listeners, which meant the stat only updated on a
  /// full page refresh. This costs more bandwidth than a true aggregate
  /// count (fetches full docs just to count them) but is negligible at
  /// this app's scale and actually updates live.
  Stream<int> tryOnCountStream(String uid) {
    return _history
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  Stream<List<TryOnResult>> savedLooksStream(String uid) {
    return _history
        .where('userId', isEqualTo: uid)
        .where('isSaved', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((doc) {
              final data = Map<String, dynamic>.from(doc.data() as Map);
              _convertTimestamps(data);
              return TryOnResult.fromMap(data, doc.id);
            }).toList());
  }

  /// Same "live snapshot listener, not a one-time count" reasoning as
  /// [tryOnCountStream].
  Stream<int> savedLooksCountStream(String uid) {
    return _history
        .where('userId', isEqualTo: uid)
        .where('isSaved', isEqualTo: true)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  Future<void> setDefaultPhoto(String uid, String base64) async {
    await _userDoc(uid).update({'defaultPhotoBase64': base64});
  }

  Future<String> addMyOutfit({
    required String uid,
    required String name,
    required MyOutfitSource source,
    String? photoBase64,
    Map<String, String>? aiDescriptionMap,
  }) async {
    final doc = await _myOutfits.add({
      'userId': uid,
      'name': name,
      'source': source.name,
      'photoBase64': photoBase64,
      'aiDescriptionMap': aiDescriptionMap,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<void> deleteMyOutfit(String docId) async {
    await _myOutfits.doc(docId).delete();
  }

  Future<void> renameMyOutfit(String docId, String name) async {
    await _myOutfits.doc(docId).update({'name': name});
  }

  /// Live stream over the shared, admin-managed catalog — every signed-in
  /// user can read it, but only `AppConfig.developerEmail` can write to it
  /// (enforced in firestore.rules, not just the client-side menu gate).
  Stream<List<Outfit>> outfitCatalogStream() {
    return _catalog.orderBy('createdAt', descending: true).snapshots().map(
        (snap) => snap.docs
            .map((doc) => Outfit.fromMap(
                Map<String, dynamic>.from(doc.data() as Map), doc.id))
            .toList());
  }

  Future<void> addCatalogOutfit({
    required String name,
    required OutfitCategory category,
    required String imageUrl,
    String? affiliateLink,
  }) async {
    await _catalog.add({
      'name': name,
      'category': category.key,
      'imageUrl': imageUrl,
      'affiliateLink': affiliateLink,
      'tags': const [],
      'isFeatured': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateCatalogOutfit(
    String docId, {
    required String name,
    required OutfitCategory category,
    required String imageUrl,
    String? affiliateLink,
  }) async {
    await _catalog.doc(docId).update({
      'name': name,
      'category': category.key,
      'imageUrl': imageUrl,
      'affiliateLink': affiliateLink,
    });
  }

  Future<void> deleteCatalogOutfit(String docId) async {
    await _catalog.doc(docId).delete();
  }

  Stream<List<MyOutfit>> myOutfitsStream(String uid) {
    return _myOutfits
        .where('userId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((doc) {
              final data = Map<String, dynamic>.from(doc.data() as Map);
              _convertTimestamps(data);
              return MyOutfit.fromMap(data, doc.id);
            }).toList());
  }

  void _convertTimestamps(Map<String, dynamic> data) {
    for (final key in data.keys.toList()) {
      if (data[key] is Timestamp) {
        data[key] = (data[key] as Timestamp).toDate();
      }
    }
  }

  /// One-time fetches for the Developer Analytics screen — deliberately
  /// plain `.get()` calls (not live `.snapshots()`), since this is an
  /// admin-only screen checked occasionally, not something that needs to
  /// update in real time. Fetches the whole collection unfiltered, which
  /// is fine at this app's current scale but would need pagination or a
  /// real aggregation pipeline (e.g. Cloud Functions + BigQuery) if the
  /// history/user base ever grows large — not attempted here.
  Future<List<Map<String, dynamic>>> _fetchAll(CollectionReference ref) async {
    final snap = await ref.get();
    return snap.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data() as Map);
      _convertTimestamps(data);
      return data;
    }).toList();
  }

  Future<List<Map<String, dynamic>>> fetchAllTryOnHistoryForAnalytics() =>
      _fetchAll(_history);

  Future<List<Map<String, dynamic>>> fetchAllUsersForAnalytics() =>
      _fetchAll(_users);

  Future<List<Map<String, dynamic>>> fetchAllCreditLedgerForAnalytics() =>
      _fetchAll(_ledger);

  /// Admin-set estimate (see `appConfig/analytics` doc) for what one
  /// Gemini generation actually costs — the app has no real integration
  /// with Google Cloud's Billing API, so this is a manually-entered
  /// number multiplied by try-on count, not a real billed cost.
  Future<double?> getEstimatedCostPerGeneration() async {
    final snap = await _analyticsConfig.get();
    if (!snap.exists) return null;
    final data = snap.data() as Map<String, dynamic>?;
    return (data?['estimatedCostPerGenerationUsd'] as num?)?.toDouble();
  }

  Future<void> setEstimatedCostPerGeneration(double value) async {
    await _analyticsConfig.set({'estimatedCostPerGenerationUsd': value});
  }
}

final firestoreServiceProvider = Provider<FirestoreService>(
  (_) => FirestoreService(),
);
