import 'package:cloud_firestore/cloud_firestore.dart';

import 'safar_user_profile.dart';
import 'safar_user_role.dart';

class UserProfileRepository {
  UserProfileRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _firestore.collection('users').doc(uid);

  Future<SafarUserProfile?> load(String uid) async {
    final snapshot = await _userRef(uid).get();
    if (!snapshot.exists || snapshot.data() == null) return null;
    return SafarUserProfile.fromMap(uid, snapshot.data()!);
  }

  Future<Map<String, dynamic>?> loadBusiness(String uid) async {
    final snapshot = await _firestore
        .collection('businessProfiles')
        .doc(uid)
        .get();
    return snapshot.data();
  }

  /// Creates the recoverable pending user document before optional uploads.
  Future<void> ensurePendingProfile({
    required String uid,
    required SafarUserRole role,
    required String email,
    required String displayName,
    String? phone,
    required List<String> authProviders,
  }) async {
    final reference = _userRef(uid);
    final snapshot = await reference.get();
    if (snapshot.exists) {
      final oldRole = SafarUserRole.fromValue(snapshot.data()?['role']);
      if (oldRole != role) throw const ProfileRoleMismatchException();
      return;
    }
    final now = FieldValue.serverTimestamp();
    await reference.set({
      'uid': uid,
      'role': role.value,
      'email': email.trim(),
      'displayName': displayName.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'authProviders': authProviders,
      'profileStatus': 'pending',
      'createdAt': now,
      'updatedAt': now,
    });
  }

  Future<void> updateUserProfile(
    String uid, {
    String? displayName,
    String? phone,
    String? profileImageUrl,
  }) async {
    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
      if (displayName != null) 'displayName': displayName.trim(),
      if (phone != null) 'phone': phone.trim(),
      if (profileImageUrl != null) 'profileImageUrl': profileImageUrl,
    };
    if (displayName != null && displayName.trim().isEmpty) {
      throw ArgumentError.value(displayName, 'displayName');
    }
    await _userRef(uid).update(updates);
  }

  /// Called only after Firebase Auth reload confirms the verified email. Rules
  /// also require this value to match the email in the caller's fresh ID token.
  Future<void> syncVerifiedEmail(String uid, String email) =>
      _userRef(uid)
          .update({'email': email, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> updateBusinessProfile(
    String uid,
    SafarUserRole role,
    Map<String, dynamic> updates,
  ) async {
    if (!role.isBusiness) {
      throw ArgumentError.value(role, 'role', 'A business role is required.');
    }
    const permitted = {
      'ownerName',
      'ownerEmail',
      'ownerPhone',
      'businessName',
      'email',
      'phone',
      'address',
      'description',
      'operatingAreas',
      'fleetSize',
      'totalRooms',
      'coverImageRef',
      'amenities',
      'policies',
    };
    if (updates.keys.any((key) => !permitted.contains(key))) {
      throw ArgumentError('Unsupported business profile field.');
    }
    final businessRef = _firestore.collection('businessProfiles').doc(uid);
    final now = FieldValue.serverTimestamp();
    final batch = _firestore.batch();
    batch.update(businessRef, {...updates, 'updatedAt': now});
    if (role == SafarUserRole.guestHouse) {
      const publicFields = {
        'businessName',
        'email',
        'phone',
        'address',
        'description',
        'amenities',
        'policies',
        'coverImageRef',
      };
      final publicUpdates = <String, dynamic>{
        for (final entry in updates.entries)
          if (publicFields.contains(entry.key)) entry.key: entry.value,
        'updatedAt': now,
      };
      batch.update(
        _firestore.collection('publicGuestHouses').doc(uid),
        publicUpdates,
      );
    }
    await batch.commit();
  }

  Future<void> createProfile({
    required String uid,
    required SafarUserRole role,
    required String email,
    required String displayName,
    String? phone,
    required List<String> authProviders,
    Map<String, dynamic>? businessProfile,
  }) async {
    if (role.isBusiness && businessProfile == null) {
      throw ArgumentError.value(
        businessProfile,
        'businessProfile',
        'Business registrations require profile details.',
      );
    }
    final userRef = _userRef(uid);
    final businessRef = _firestore.collection('businessProfiles').doc(uid);
    final existing = await userRef.get();
    final existingBusiness = role.isBusiness ? await businessRef.get() : null;
    final publicGuestHouseRef = role == SafarUserRole.guestHouse
        ? _firestore.collection('publicGuestHouses').doc(uid)
        : null;
    final existingPublicGuestHouse = publicGuestHouseRef == null
        ? null
        : await publicGuestHouseRef.get();
    if (existing.exists) {
      final oldRole = SafarUserRole.fromValue(existing.data()?['role']);
      if (oldRole != role) throw const ProfileRoleMismatchException();
      if (existing.data()?['profileStatus'] == 'complete') {
        if (!role.isBusiness) return;
        if (existingBusiness?.exists == true) {
          if (role == SafarUserRole.guestHouse &&
              existingPublicGuestHouse?.exists != true) {
            final business = existingBusiness!.data()!;
            final now = FieldValue.serverTimestamp();
            await publicGuestHouseRef!.set(
              _publicGuestHouseData(
                uid,
                business,
                createdAt: business['createdAt'] ?? now,
                updatedAt: now,
              ),
            );
          }
          return;
        }
        final repairTime = FieldValue.serverTimestamp();
        final repairedBusiness = {
          ...businessProfile!,
          'ownerUid': uid,
          'businessType': role.value,
          'profileStatus': 'complete',
          'createdAt': repairTime,
          'updatedAt': repairTime,
        };
        if (role == SafarUserRole.guestHouse) {
          final batch = _firestore.batch();
          batch.set(businessRef, repairedBusiness, SetOptions(merge: true));
          batch.set(
            publicGuestHouseRef!,
            _publicGuestHouseData(
              uid,
              repairedBusiness,
              createdAt: repairTime,
              updatedAt: repairTime,
            ),
          );
          await batch.commit();
        } else {
          await businessRef.set(repairedBusiness, SetOptions(merge: true));
        }
        return;
      }
    }

    final now = FieldValue.serverTimestamp();
    await userRef.set({
      'uid': uid,
      'role': role.value,
      'email': email.trim(),
      'displayName': displayName.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'authProviders': authProviders,
      'profileStatus': 'pending',
      'updatedAt': now,
      if (!existing.exists) 'createdAt': now,
    }, SetOptions(merge: true));
    final batch = _firestore.batch();
    if (role.isBusiness && businessProfile != null) {
      batch.set(businessRef, {
        ...businessProfile,
        'ownerUid': uid,
        'businessType': role.value,
        'profileStatus': 'complete',
        'updatedAt': now,
        if (existingBusiness?.exists != true) 'createdAt': now,
      }, SetOptions(merge: true));
    }
    if (role == SafarUserRole.guestHouse && publicGuestHouseRef != null) {
      batch.set(
        publicGuestHouseRef,
        _publicGuestHouseData(
          uid,
          businessProfile!,
          createdAt: existingPublicGuestHouse?.data()?['createdAt'] ?? now,
          updatedAt: now,
        ),
        SetOptions(merge: true),
      );
    }
    batch.set(userRef, {
      'profileStatus': 'complete',
      'updatedAt': now,
    }, SetOptions(merge: true));
    await batch.commit();
  }

  Map<String, dynamic> _publicGuestHouseData(
    String uid,
    Map<String, dynamic> business, {
    required Object createdAt,
    required Object updatedAt,
  }) => {
    'ownerUid': uid,
    'profileStatus': 'complete',
    'businessName': business['businessName'] as String? ?? '',
    'email': business['email'] as String? ?? '',
    'phone': business['phone'] as String? ?? '',
    'address': business['address'] as String? ?? '',
    'description': business['description'] as String? ?? '',
    'amenities': business['amenities'] as String? ?? '',
    'policies': business['policies'] as String? ?? '',
    if (business['coverImageRef'] case final String coverRef)
      'coverImageRef': coverRef,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };
}

class ProfileRoleMismatchException implements Exception {
  const ProfileRoleMismatchException();
}
