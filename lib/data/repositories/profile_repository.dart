import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../models/user.dart';

/// `PUT /api/customer/profile`, `PUT /api/customer/change-password`,
/// `DELETE /api/customer/deactivate`.
class ProfileRepository {
  ProfileRepository(this._client);

  final ApiClient _client;

  /// Update profile. Sent as multipart so the optional `avatar` file is
  /// accepted by the backend `UpdateProfileRequest` (`image` rule).
  Future<User> update({
    required String name,
    required String email,
    required String phone,
    String? avatarPath,
  }) async {
    final fields = <String, dynamic>{
      'name': name,
      'email': email,
      'phone': phone,
    };
    final files = avatarPath != null
        ? [
            MapEntry(
              'avatar',
              await MultipartFile.fromFile(
                avatarPath,
                filename: avatarPath.split('/').last.split('\\').last,
              ),
            ),
          ]
        : null;

    final data = await _client.putMultipart(
      '/customer/profile',
      fields: fields,
      files: files,
    );
    return User.fromJson(data as Map<String, dynamic>);
  }

  /// Change password. The backend revokes ALL tokens afterwards, so the app
  /// must discard its local session and redirect to login.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmation,
  }) async {
    await _client.put('/customer/change-password', data: {
      'current_password': currentPassword,
      'password': newPassword,
      'password_confirmation': confirmation,
    });
  }

  /// Deactivate the account (also revokes all tokens).
  Future<void> deactivate() async {
    await _client.delete('/customer/deactivate');
  }
}
