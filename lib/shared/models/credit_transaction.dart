/// A single entry in the `creditLedger` Firestore collection. Every
/// credit-affecting event gets one row — purchases add, generations
/// subtract — so a user's current balance is always reconstructable
/// from the sum of their ledger rather than trusted from a single
/// mutable counter alone. (The `users/{uid}.credits` field is still
/// kept as a fast-read cache, but this ledger is the source of truth
/// for support disputes and refund investigations.)
enum TransactionType { purchase, subscriptionGrant, generationSpend, refund, signupBonus }

class CreditTransaction {
  const CreditTransaction({
    required this.id,
    required this.userId,
    required this.type,
    required this.creditsDelta,
    this.productId,
    this.priceInSmallestUnit,
    this.currencyCode,
    this.relatedTryOnId,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final TransactionType type;

  /// Positive for additions (purchase, bonus), negative for spends.
  final int creditsDelta;

  /// Set for purchase/subscriptionGrant rows — must match a configured
  /// Google Play / App Store product ID, see AppConfig.allProductIds.
  final String? productId;

  /// Stored in the smallest currency unit (e.g. paise for INR, cents
  /// for USD) to avoid floating point rounding in financial records.
  final int? priceInSmallestUnit;
  final String? currencyCode;

  /// Set for generationSpend rows — links back to the TryOnResult that
  /// consumed the credit.
  final String? relatedTryOnId;

  final DateTime createdAt;

  factory CreditTransaction.fromMap(Map<String, dynamic> map, String id) {
    return CreditTransaction(
      id: id,
      userId: map['userId'] as String? ?? '',
      type: TransactionType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => TransactionType.generationSpend,
      ),
      creditsDelta: map['creditsDelta'] as int? ?? 0,
      productId: map['productId'] as String?,
      priceInSmallestUnit: map['priceInSmallestUnit'] as int?,
      currencyCode: map['currencyCode'] as String?,
      relatedTryOnId: map['relatedTryOnId'] as String?,
      createdAt: _parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }

  /// Firestore `Timestamp` values arrive here already converted to
  /// `DateTime` by `FirestoreService._convertTimestamps` — same bug/fix
  /// as `TryOnResult._parseDate`, see that for details.
  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'type': type.name,
      'creditsDelta': creditsDelta,
      'productId': productId,
      'priceInSmallestUnit': priceInSmallestUnit,
      'currencyCode': currencyCode,
      'relatedTryOnId': relatedTryOnId,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}
