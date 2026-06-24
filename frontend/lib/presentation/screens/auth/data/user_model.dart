class UserModel {
  final String id;
  final String name;
  final String email;
  final String role;
  final bool emailVerified;
  final bool onboardingCompleted;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.emailVerified,
    required this.onboardingCompleted,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] is Map
        ? Map<String, dynamic>.from(json['profile'] as Map)
        : const <String, dynamic>{};
    return UserModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (profile['name'] ?? json['name'] ?? 'FitGuard User').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'user').toString(),
      emailVerified:
          json['emailVerified'] == true || json['emailVerifiedAt'] != null,
      onboardingCompleted:
          json['onboardingCompleted'] == true ||
          json['onboardingCompletedAt'] != null,
    );
  }
}
