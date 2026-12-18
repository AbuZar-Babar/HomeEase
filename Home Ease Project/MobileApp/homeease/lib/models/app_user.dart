class AppUser {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final String password;
  final String role; // 'Household', 'Worker', 'Admin'
  final String accountStatus;
  final String? avatarUrl;
  final DateTime createdAt;

  AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.password,
    required this.role,
    required this.accountStatus,
    this.avatarUrl,
    required this.createdAt,
  });

  AppUser copyWith({
    String? id,
    String? fullName,
    String? email,
    String? phone,
    String? password,
    String? role,
    String? accountStatus,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    DateTime? createdAt,
  }) {
    return AppUser(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      password: password ?? this.password,
      role: role ?? this.role,
      accountStatus: accountStatus ?? this.accountStatus,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
