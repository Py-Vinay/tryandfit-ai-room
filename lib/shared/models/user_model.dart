/// Mirrors a document in the `users` Firestore collection.
/// One document per authenticated user, keyed by Firebase Auth uid.
class UserModel {
  const UserModel({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl,
    required this.credits,
    required this.createdAt,
    this.isSubscribed = false,
    this.subscriptionExpiresAt,
  });

  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;
  final int credits;
  final DateTime createdAt;

  /// True while an active "unlimited" subscription covers this user —
  /// when true, the credits screens should show "unlimited" instead of
  /// a number, and generation should skip the credit-deduction check.
  final bool isSubscribed;
  final DateTime? subscriptionExpiresAt;

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'there',
      photoUrl: map['photoUrl'] as String?,
      credits: map['credits'] as int? ?? 0,
      createdAt: _parseDate(map['createdAt']) ?? DateTime.now(),
      isSubscribed: map['isSubscribed'] as bool? ?? false,
      subscriptionExpiresAt: _parseDate(map['subscriptionExpiresAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'credits': credits,
      'createdAt': createdAt.toIso8601String(),
      'isSubscribed': isSubscribed,
      'subscriptionExpiresAt': subscriptionExpiresAt?.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? displayName,
    String? photoUrl,
    int? credits,
    bool? isSubscribed,
    DateTime? subscriptionExpiresAt,
  }) {
    return UserModel(
      uid: uid,
      email: email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      credits: credits ?? this.credits,
      createdAt: createdAt,
      isSubscribed: isSubscribed ?? this.isSubscribed,
      subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
    );
  }

  /// Firestore can hand back a Timestamp, an ISO string, or null
  /// depending on the read path (REST emulator vs native SDK), so this
  /// accepts anything reasonable rather than assuming one shape.
  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    // Firestore Timestamp has a toDate() method but importing
    // cloud_firestore here would couple this pure model to the SDK,
    // so callers reading directly from a DocumentSnapshot should
    // convert Timestamp -> DateTime before calling fromMap.
    return null;
  }
}
