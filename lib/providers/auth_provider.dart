import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/models/auth_state.dart';
import 'package:nightwatch/models/user_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/auth_repository.dart';
import 'package:nightwatch/services/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  return LocalAuthService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    authService: ref.watch(authServiceProvider),
    storage: ref.watch(localStorageServiceProvider),
  );
});

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    final repo = ref.watch(authRepositoryProvider);
    final savedUser = repo.loadSavedUser();
    final rememberMe = repo.loadRememberMe();
    if (savedUser != null) {
      return AuthState(
        status: AuthStatus.authenticated,
        user: savedUser,
        rememberMe: rememberMe,
      );
    }
    return AuthState(
      status: AuthStatus.unauthenticated,
      rememberMe: rememberMe,
    );
  }

  Future<bool> signIn({
    required String phoneNumber,
    required String password,
    required bool rememberMe,
  }) async {
    state = state.copyWith(
      status: AuthStatus.loading,
      clearError: true,
      rememberMe: rememberMe,
    );
    try {
      final repo = ref.read(authRepositoryProvider);
      final user = await repo.signIn(
        phoneNumber: phoneNumber,
        password: password,
        rememberMe: rememberMe,
      );
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        rememberMe: rememberMe,
      );
      return true;
    } catch (error) {
      state = AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Unable to sign in right now. Please try again.',
        rememberMe: rememberMe,
      );
      return false;
    }
  }

  Future<bool> register({
    required String fullName,
    required String phoneNumber,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      final repo = ref.read(authRepositoryProvider);
      final user = await repo.register(
        fullName: fullName,
        phoneNumber: phoneNumber,
        email: email,
        password: password,
      );
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        rememberMe: true,
      );
      return true;
    } catch (_) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Unable to create your account. Please try again.',
      );
      return false;
    }
  }

  Future<void> syncRole(UserRole? role) async {
    final user = state.user;
    if (user == null) return;
    final updated = role == null
        ? user.copyWith(clearRole: true)
        : user.copyWith(role: role);
    state = state.copyWith(user: updated);
    await ref.read(authRepositoryProvider).updateUserRole(user, role);
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = AuthState(
      status: AuthStatus.unauthenticated,
      rememberMe: state.rememberMe,
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

/// Convenience provider exposing the currently authenticated user, if any.
final currentUserProvider = Provider<UserModel?>((ref) {
  return ref.watch(authProvider).user;
});

/// True when the active session came from a freshly registered account
/// (which starts with zero pre-seeded demo family members).
final isFreshAccountProvider = Provider<bool>((ref) {
  ref.watch(authProvider);
  return ref.read(authRepositoryProvider).isFreshAccount();
});
