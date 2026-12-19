import 'safar_user_role.dart';

class SafarUserProfile {
  const SafarUserProfile({
    required this.uid,
    required this.role,
    required this.email,
    required this.displayName,
    required this.phone,
    required this.authProviders,
    required this.profileStatus,
    this.profileImageUrl,
  });

  final String uid;
  final SafarUserRole role;
  final String email;
  final String displayName;
  final String? phone;
  final List<String> authProviders;
  final String profileStatus;
  final String? profileImageUrl;

  bool get isComplete => profileStatus == 'complete';

  factory SafarUserProfile.fromMap(String uid, Map<String, dynamic> data) =>
      SafarUserProfile(
        uid: uid,
        role:
            SafarUserRole.fromValue(data['role']) ??
            (throw const FormatException('Unknown account role')),
        email: data['email'] as String? ?? '',
        displayName: data['displayName'] as String? ?? '',
        phone: data['phone'] as String?,
        authProviders: (data['authProviders'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(growable: false),
        profileStatus: data['profileStatus'] as String? ?? 'pending',
        profileImageUrl: data['profileImageUrl'] as String?,
      );
}
