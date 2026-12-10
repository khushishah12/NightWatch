import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/features/authentication/presentation/login_screen.dart';
import 'package:nightwatch/features/authentication/presentation/registration_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/caregiver_dashboard_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/caregiver_settings_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_dashboard_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_settings_screen.dart';
import 'package:nightwatch/features/onboarding/presentation/onboarding_screen.dart';
import 'package:nightwatch/features/onboarding/presentation/splash_screen.dart';
import 'package:nightwatch/features/role_selection/presentation/role_selection_screen.dart';
import 'package:nightwatch/features/shared/widgets/nw_bottom_nav_shell.dart';
import 'package:nightwatch/features/shared/widgets/nw_placeholder_view.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/role_provider.dart';

/// Notifies [GoRouter] when authentication or role providers update.
class _RouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();

  ref.listen(authProvider, (previous, next) {
    refreshNotifier.trigger();
  });
  ref.listen(selectedRoleProvider, (previous, next) {
    refreshNotifier.trigger();
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: RoutePaths.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final authState = ref.read(authProvider);
      final role = ref.read(selectedRoleProvider);

      const publicRoutes = {
        RoutePaths.splash,
        RoutePaths.onboarding,
        RoutePaths.login,
        RoutePaths.register,
      };

      if (location == RoutePaths.splash) {
        return null;
      }

      if (!authState.isAuthenticated) {
        return publicRoutes.contains(location) ? null : RoutePaths.login;
      }

      // Redirect /settings to the active role's settings route.
      if (location == RoutePaths.settings) {
        if (role == UserRole.elderly) return RoutePaths.elderlySettings;
        if (role == UserRole.family) return RoutePaths.caregiverSettings;
        return RoutePaths.roleSelection;
      }

      // Authenticated users trying to access login/register go to role or home.
      if (location == RoutePaths.login || location == RoutePaths.register) {
        if (role == UserRole.elderly) return RoutePaths.elderlyDashboard;
        if (role == UserRole.family) return RoutePaths.caregiverDashboard;
        return RoutePaths.roleSelection;
      }

      // Enforce role selection before entering role-scoped routes.
      if (role == null && location != RoutePaths.roleSelection) {
        return RoutePaths.roleSelection;
      }

      // Prevent crossing into the wrong role's subtree.
      if (role == UserRole.elderly && location.startsWith('/caregiver')) {
        return RoutePaths.elderlyDashboard;
      }
      if (role == UserRole.family && location.startsWith('/elderly')) {
        return RoutePaths.caregiverDashboard;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: RoutePaths.onboarding,
        name: RouteNames.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RoutePaths.register,
        name: RouteNames.register,
        builder: (context, state) => const RegistrationScreen(),
      ),
      GoRoute(
        path: RoutePaths.roleSelection,
        name: RouteNames.roleSelection,
        builder: (context, state) => const RoleSelectionScreen(),
      ),
      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        builder: (context, state) => const SplashScreen(),
      ),

      // Elderly role shell
      ShellRoute(
        builder: (context, state, child) {
          return NwBottomNavShell(
            role: UserRole.elderly,
            currentPath: state.matchedLocation,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: RoutePaths.elderlyDashboard,
            name: RouteNames.elderlyDashboard,
            builder: (context, state) => const ElderlyDashboardScreen(),
          ),
          GoRoute(
            path: RoutePaths.elderlyActivity,
            name: RouteNames.elderlyActivity,
            builder: (context, state) => const NwPlaceholderView(
              title: 'Your Daily Routine',
              subtitle: 'Movement patterns and check-in history',
              icon: AppIcons.activity,
              description:
                  'Smartphone activity summaries and daily check-in history will be implemented in the upcoming monitoring phase.',
            ),
          ),
          GoRoute(
            path: RoutePaths.elderlyFamily,
            name: RouteNames.elderlyFamily,
            builder: (context, state) => const NwPlaceholderView(
              title: 'Your Family',
              subtitle: 'People approved to stay informed',
              icon: AppIcons.familyRestroom,
              description:
                  'Family connection codes, approval requests, and trusted caregiver contacts will be enabled in a later phase.',
            ),
          ),
          GoRoute(
            path: RoutePaths.elderlySettings,
            name: RouteNames.elderlySettings,
            builder: (context, state) => const ElderlySettingsScreen(),
          ),
        ],
      ),

      // Caregiver / Family role shell
      ShellRoute(
        builder: (context, state, child) {
          return NwBottomNavShell(
            role: UserRole.family,
            currentPath: state.matchedLocation,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: RoutePaths.caregiverDashboard,
            name: RouteNames.caregiverDashboard,
            builder: (context, state) => const CaregiverDashboardScreen(),
          ),
          GoRoute(
            path: RoutePaths.caregiverLovedOnes,
            name: RouteNames.caregiverLovedOnes,
            builder: (context, state) => const NwPlaceholderView(
              title: 'Loved Ones',
              subtitle: 'Connected elderly family members',
              icon: AppIcons.lovedOnesFilled,
              description:
                  'Detailed status cards, routine summaries, and linking workflows will be implemented in a later phase.',
            ),
          ),
          GoRoute(
            path: RoutePaths.caregiverAlerts,
            name: RouteNames.caregiverAlerts,
            builder: (context, state) => const NwPlaceholderView(
              title: 'Alerts & Notifications',
              subtitle: 'Safety events and welfare check updates',
              icon: AppIcons.notificationsActive,
              description:
                  'Local demo alert delivery and chronological incident timelines will be implemented in a later phase.',
            ),
          ),
          GoRoute(
            path: RoutePaths.caregiverSettings,
            name: RouteNames.caregiverSettings,
            builder: (context, state) => const CaregiverSettingsScreen(),
          ),
        ],
      ),
    ],
  );
});
