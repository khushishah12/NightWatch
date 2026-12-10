import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';

class RoleNotifier extends Notifier<UserRole?> {
  @override
  UserRole? build() {
    final settingsRepo = ref.watch(settingsRepositoryProvider);
    final authUserRole = ref.watch(currentUserProvider)?.role;
    return authUserRole ?? settingsRepo.loadSelectedRole();
  }

  Future<void> selectRole(UserRole role) async {
    state = role;
    await ref.read(settingsRepositoryProvider).saveSelectedRole(role);
    await ref.read(authProvider.notifier).syncRole(role);
  }

  Future<void> clearRole() async {
    state = null;
    await ref.read(settingsRepositoryProvider).saveSelectedRole(null);
    await ref.read(authProvider.notifier).syncRole(null);
  }
}

final selectedRoleProvider = NotifierProvider<RoleNotifier, UserRole?>(
  RoleNotifier.new,
);
