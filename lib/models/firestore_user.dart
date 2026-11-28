// lib/models/firestore_user.dart
import 'package:cloud_firestore/cloud_firestore.dart';

/// User profile stored in Firestore at /users/{uid}
///
/// This doc is readable by every signed-in user, so it must never hold private
/// data such as the email address (that stays in Firebase Auth).
class FirestoreUser {
  final String uid;
  final String displayName;
  final String displayNameLower;
  final String? photoURL; // Firebase Storage URL
  final String? bio;
  final int? age;
  final String? gender;
  final DateTime createdAt;
  final DateTime lastUpdated;

  // Optional stats (can be computed or cached)
  final int walksJoined;
  final int walksHosted;
  final double totalKm;

  // Privacy settings
  final bool profilePublic;
  final bool monthlyDigestEnabled;
  final DateTime? monthlyDigestUpdatedAt;
  final bool hideFromLeaderboards;

  FirestoreUser({
    required this.uid,
    required this.displayName,
    String? displayNameLower,
    this.photoURL,
    this.bio,
    this.age,
    this.gender,
    required this.createdAt,
    required this.lastUpdated,
    this.walksJoined = 0,
    this.walksHosted = 0,
    this.totalKm = 0.0,
    this.profilePublic = true,
    this.monthlyDigestEnabled = false,
    this.monthlyDigestUpdatedAt,
    this.hideFromLeaderboards = false,
  }) : displayNameLower = (displayNameLower ?? displayName).toLowerCase();

  /// Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'displayName': displayName,
      'photoURL': photoURL,
      'displayNameLower': displayNameLower,
      'bio': bio,
      'age': age,
      'gender': gender,
      'createdAt': Timestamp.fromDate(createdAt),
      'lastUpdated': Timestamp.fromDate(lastUpdated),
      'walksJoined': walksJoined,
      'walksHosted': walksHosted,
      'totalKm': totalKm,
      'profilePublic': profilePublic,
      'monthlyDigestEnabled': monthlyDigestEnabled,
      'monthlyDigestUpdatedAt': monthlyDigestUpdatedAt != null
          ? Timestamp.fromDate(monthlyDigestUpdatedAt!)
          : null,
      'hideFromLeaderboards': hideFromLeaderboards,
    };
  }

  /// Create from Firestore document
  factory FirestoreUser.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FirestoreUser.fromMap(data);
  }

  /// Create from map
  factory FirestoreUser.fromMap(Map<String, dynamic> map) {
    return FirestoreUser(
      uid: map['uid'] as String? ?? '',
      displayName: map['displayName'] as String? ?? '',
      displayNameLower:
          (map['displayNameLower'] as String?) ??
          (map['displayName'] as String? ?? '').toLowerCase(),
      photoURL: map['photoURL'] as String?,
      bio: map['bio'] as String?,
      age: (map['age'] as num?)?.toInt(),
      gender: map['gender'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastUpdated:
          (map['lastUpdated'] as Timestamp?)?.toDate() ?? DateTime.now(),
      walksJoined: (map['walksJoined'] as num?)?.toInt() ?? 0,
      walksHosted: (map['walksHosted'] as num?)?.toInt() ?? 0,
      totalKm: (map['totalKm'] as num?)?.toDouble() ?? 0.0,
      profilePublic: map['profilePublic'] as bool? ?? true,
      monthlyDigestEnabled: map['monthlyDigestEnabled'] as bool? ?? false,
      monthlyDigestUpdatedAt: (map['monthlyDigestUpdatedAt'] as Timestamp?)
          ?.toDate(),
      hideFromLeaderboards: map['hideFromLeaderboards'] as bool? ?? false,
    );
  }

  /// Create a copy with modifications
  FirestoreUser copyWith({
    String? uid,
    String? displayName,
    String? displayNameLower,
    String? photoURL,
    String? bio,
    int? age,
    String? gender,
    DateTime? createdAt,
    DateTime? lastUpdated,
    int? walksJoined,
    int? walksHosted,
    double? totalKm,
    bool? profilePublic,
    bool? monthlyDigestEnabled,
    DateTime? monthlyDigestUpdatedAt,
    bool? hideFromLeaderboards,
  }) {
    return FirestoreUser(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      displayNameLower: displayNameLower ?? this.displayNameLower,
      photoURL: photoURL ?? this.photoURL,
      bio: bio ?? this.bio,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      createdAt: createdAt ?? this.createdAt,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      walksJoined: walksJoined ?? this.walksJoined,
      walksHosted: walksHosted ?? this.walksHosted,
      totalKm: totalKm ?? this.totalKm,
      profilePublic: profilePublic ?? this.profilePublic,
      monthlyDigestEnabled: monthlyDigestEnabled ?? this.monthlyDigestEnabled,
      monthlyDigestUpdatedAt:
          monthlyDigestUpdatedAt ?? this.monthlyDigestUpdatedAt,
      hideFromLeaderboards: hideFromLeaderboards ?? this.hideFromLeaderboards,
    );
  }
}
