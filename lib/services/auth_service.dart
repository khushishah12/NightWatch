import 'package:nightwatch/models/user_model.dart';
import 'package:uuid/uuid.dart';

/// Authentication service interface separating auth mechanics from repositories.
///
/// AWS Cognito / backend integration is intentionally excluded in Phase 1;
/// [LocalAuthService] provides local session creation for app foundation testing.
abstract class AuthService {
  Future<UserModel> signIn({
    required String phoneNumber,
    required String password,
  });

  Future<UserModel> register({
    required String fullName,
    required String phoneNumber,
    required String email,
    required String password,
  });

  Future<void> signOut();
}

class LocalAuthService implements AuthService {
  LocalAuthService({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  @override
  Future<UserModel> signIn({
    required String phoneNumber,
    required String password,
  }) async {
    // Phase 1 local foundation: create an authenticated local profile.
    return UserModel(
      id: _uuid.v4(),
      fullName: 'Arthur Miller',
      phoneNumber: phoneNumber.trim(),
      email: 'arthur.miller@nightwatch.local',
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<UserModel> register({
    required String fullName,
    required String phoneNumber,
    required String email,
    required String password,
  }) async {
    return UserModel(
      id: _uuid.v4(),
      fullName: fullName.trim(),
      phoneNumber: phoneNumber.trim(),
      email: email.trim(),
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<void> signOut() async {
    // No remote token revocation in Phase 1.
  }
}
