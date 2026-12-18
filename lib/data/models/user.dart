import '../../core/formatters.dart';

/// Spatie role as serialized inside `user.primary_role`.
class Role {
  const Role({required this.id, required this.name, this.guardName});

  final int id;

  final String name;

  final String? guardName;

  factory Role.fromJson(Map<String, dynamic> json) => Role(
        id: json['id'] as int? ?? 0,
        name: json['name'] as String? ?? '',
        guardName: json['guard_name'] as String?,
      );
}

/// Authenticated user (from `/api/auth/*` responses).
class User {
  const User({
    required this.userId,
    required this.name,
    required this.email,
    required this.phone,
    this.avatar,
    this.roleId,
    this.isActive = true,
    this.primaryRole,
    this.loyaltyPoints = 0,
  });

  final int userId;

  final String name;

  final String email;

  final String phone;

  final String? avatar;

  final int? roleId;

  final bool isActive;

  final Role? primaryRole;

  final int loyaltyPoints;

  String get displayRole => primaryRole?.name ?? 'Customer';

  factory User.fromJson(Map<String, dynamic> json) {
    final role = json['primary_role'];
    return User(
      userId: json['user_id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      avatar: json['avatar'] as String?,
      roleId: json['role_id'] as int?,
      isActive: json['is_active'] as bool? ?? true,
      primaryRole: role is Map<String, dynamic>
          ? Role.fromJson(role)
          : null,
      loyaltyPoints: Fmt.count(
        json['loyalty_points'],
        label: 'user.loyalty_points',
      ),
    );
  }

  User copyWith({
    String? name,
    String? email,
    String? phone,
    String? avatar,
    bool clearAvatar = false,
  }) {
    return User(
      userId: userId,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatar: clearAvatar ? null : (avatar ?? this.avatar),
      roleId: roleId,
      isActive: isActive,
      primaryRole: primaryRole,
      loyaltyPoints: loyaltyPoints,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'name': name,
        'email': email,
        'phone': phone,
        'avatar': avatar,
        'role_id': roleId,
        'is_active': isActive,
        'loyalty_points': loyaltyPoints,
        'primary_role': primaryRole == null
            ? null
            : {
                'id': primaryRole!.id,
                'name': primaryRole!.name,
                'guard_name': primaryRole!.guardName,
              },
      };
}
