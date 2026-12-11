import 'dart:convert';

import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/models/user_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/services/auth_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';

/// Coordinates authentication operations and local session persistence.
class AuthRepository {
  AuthRepository({
    required this._authService,
    required this._storage,
  });

  final AuthService _authService;
  final LocalStorageService _storage;

  UserModel? loadSavedUser() {
    final rememberMe = _storage.getBool(
      AppConstants.keyRememberMe,
      defaultValue: true,
    );
    if (!rememberMe) return null;

    final rawJson = _storage.readSession<String>(
      AppConstants.keyCurrentUserJson,
    );
    if (rawJson == null || rawJson.isEmpty) return null;

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map<String, dynamic>) {
        return UserModel.fromMap(decoded);
      }
      if (decoded is Map) {
        return UserModel.fromMap(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  bool loadRememberMe() {
    return _storage.getBool(AppConstants.keyRememberMe, defaultValue: true);
  }

  bool isFreshAccount() {
    return _storage.getBool(AppConstants.keyIsFreshAccount, defaultValue: false);
  }

  Future<UserModel> signIn({
    required String phoneNumber,
    required String password,
    required bool rememberMe,
  }) async {
    final existingRole = UserRole.fromId(
      _storage.readSetting<String>(AppConstants.keySelectedRole),
    );
    final user = (await _authService.signIn(
      phoneNumber: phoneNumber,
      password: password,
    )).copyWith(role: existingRole);

    await _storage.setBool(AppConstants.keyIsFreshAccount, false);
    await _storage.setBool(AppConstants.keyRememberMe, rememberMe);
    if (rememberMe) {
      await _persistUser(user);
    } else {
      await _storage.clearSession();
    }
    return user;
  }

  Future<UserModel> register({
    required String fullName,
    required String phoneNumber,
    required String email,
    required String password,
  }) async {
    final user = await _authService.register(
      fullName: fullName,
      phoneNumber: phoneNumber,
      email: email,
      password: password,
    );
    await _storage.setBool(AppConstants.keyIsFreshAccount, true);
    await _storage.setBool(AppConstants.keyDemoModeEnabled, false);
    await _storage.setBool(AppConstants.keyRememberMe, true);
    await _persistUser(user);
    return user;
  }

  Future<void> updateUserRole(UserModel user, UserRole? role) async {
    final updated = role == null
        ? user.copyWith(clearRole: true)
        : user.copyWith(role: role);
    await _persistUser(updated);
  }

  Future<void> signOut() async {
    await _authService.signOut();
    await _storage.clearSession();
  }

  Future<void> _persistUser(UserModel user) async {
    await _storage.writeSession(
      AppConstants.keyCurrentUserJson,
      jsonEncode(user.toMap()),
    );
  }
}
