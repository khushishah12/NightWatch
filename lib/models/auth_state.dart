import 'package:nightwatch/models/user_model.dart';

/// Authentication lifecycle status.
enum AuthStatus { initial, loading, unauthenticated, authenticated }

/// Immutable authentication state managed by Riverpod.
class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
    this.rememberMe = true,
  });

  const AuthState.initial()
    : status = AuthStatus.initial,
      user = null,
      errorMessage = null,
      rememberMe = true;

  final AuthStatus status;
  final UserModel? user;
  final String? errorMessage;
  final bool rememberMe;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    bool clearUser = false,
    String? errorMessage,
    bool clearError = false,
    bool? rememberMe,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      rememberMe: rememberMe ?? this.rememberMe,
    );
  }
}
