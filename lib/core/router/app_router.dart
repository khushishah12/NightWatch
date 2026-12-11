import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/features/authentication/presentation/forgot_password_screen.dart';
import 'package:nightwatch/features/authentication/presentation/login_screen.dart';
import 'package:nightwatch/features/authentication/presentation/registration_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/activity_history_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/add_loved_one_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/alerts_and_notifications_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/caregiver_dashboard_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/caregiver_settings_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/caregiver_winter_overview_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/connection_status_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/family_notification_settings_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/family_profile_setup_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/incident_details_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/loved_one_details_screen.dart';
import 'package:nightwatch/features/caregiver/presentation/loved_ones_list_screen.dart';
import 'package:nightwatch/features/elderly/presentation/connection_request_approval_screen.dart';
import 'package:nightwatch/features/elderly/presentation/daily_check_in_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_activity_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_alerts_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_dashboard_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_monitoring_paused_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_monitoring_status_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_profile_setup_screen.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_settings_screen.dart';
import 'package:nightwatch/features/elderly/presentation/emergency_contacts_screen.dart';
import 'package:nightwatch/features/elderly/presentation/emergency_sos_screen.dart';
import 'package:nightwatch/features/elderly/presentation/family_connections_screen.dart';
import 'package:nightwatch/features/elderly/presentation/medicine_alarm_screen.dart';
import 'package:nightwatch/features/elderly/presentation/welfare_check_prompt_screen.dart';
import 'package:nightwatch/features/elderly/presentation/winter_shield_screen.dart';
import 'package:nightwatch/features/elderly/presentation/winter_wellness_checkin_screen.dart';
import 'package:nightwatch/features/onboarding/presentation/onboarding_screen.dart';
import 'package:nightwatch/features/onboarding/presentation/permissions_privacy_screen.dart';
import 'package:nightwatch/features/onboarding/presentation/splash_screen.dart';
import 'package:nightwatch/features/role_selection/presentation/role_selection_screen.dart';
import 'package:nightwatch/features/shared/presentation/connectivity_status_screen.dart';
import 'package:nightwatch/features/shared/presentation/developer_data_export_screen.dart';
import 'package:nightwatch/features/shared/presentation/sensor_diagnostics_screen.dart';
import 'package:nightwatch/features/shared/widgets/nw_bottom_nav_shell.dart';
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
        RoutePaths.forgotPassword,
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

      // Allow permissions & forgotPassword while authenticated.
      if (location == RoutePaths.permissions ||
          location == RoutePaths.forgotPassword ||
          location == RoutePaths.offlineStatus ||
          location == RoutePaths.developerDataExport ||
          location == RoutePaths.developerSensorDiagnostics) {
        return null;
      }

      // Enforce role selection before entering role-scoped routes.
      if (role == null && location != RoutePaths.roleSelection) {
        return RoutePaths.roleSelection;
      }

      // Strictly prevent elderly users from entering caregiver-only routes
      // and caregivers from entering elderly-only sensor/control routes.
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
        path: RoutePaths.forgotPassword,
        name: RouteNames.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: RoutePaths.permissions,
        name: RouteNames.permissions,
        builder: (context, state) => const PermissionsPrivacyScreen(),
      ),
      GoRoute(
        path: RoutePaths.roleSelection,
        name: RouteNames.roleSelection,
        builder: (context, state) => const RoleSelectionScreen(),
      ),
      GoRoute(
        path: RoutePaths.offlineStatus,
        name: RouteNames.offlineStatus,
        builder: (context, state) => const ConnectivityStatusScreen(),
      ),
      GoRoute(
        path: RoutePaths.developerDataExport,
        name: RouteNames.developerDataExport,
        builder: (context, state) => const DeveloperDataExportScreen(),
      ),
      GoRoute(
        path: RoutePaths.developerSensorDiagnostics,
        name: RouteNames.developerSensorDiagnostics,
        builder: (context, state) => const SensorDiagnosticsScreen(),
      ),
      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        builder: (context, state) => const SplashScreen(),
      ),

      // Elderly role bottom navigation shell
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
            builder: (context, state) => const ElderlyActivityScreen(),
          ),
          GoRoute(
            path: RoutePaths.elderlyFamily,
            name: RouteNames.elderlyFamily,
            builder: (context, state) => const FamilyConnectionsScreen(),
          ),
          GoRoute(
            path: RoutePaths.elderlySettings,
            name: RouteNames.elderlySettings,
            builder: (context, state) => const ElderlySettingsScreen(),
          ),
        ],
      ),

      // Elderly full-screen flows
      GoRoute(
        path: RoutePaths.elderlyProfileSetup,
        name: RouteNames.elderlyProfileSetup,
        builder: (context, state) => const ElderlyProfileSetupScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyDailyCheckIn,
        name: RouteNames.elderlyDailyCheckIn,
        builder: (context, state) => const DailyCheckInScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyWelfareCheck,
        name: RouteNames.elderlyWelfareCheck,
        builder: (context, state) => const WelfareCheckPromptScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlySos,
        name: RouteNames.elderlySos,
        builder: (context, state) => const EmergencySosScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyEmergencyContacts,
        name: RouteNames.elderlyEmergencyContacts,
        builder: (context, state) => const EmergencyContactsScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyConnectionApproval,
        name: RouteNames.elderlyConnectionApproval,
        builder: (context, state) => const ConnectionRequestApprovalScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyMonitoringStatus,
        name: RouteNames.elderlyMonitoringStatus,
        builder: (context, state) => const ElderlyMonitoringStatusScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyMonitoringPaused,
        name: RouteNames.elderlyMonitoringPaused,
        builder: (context, state) => const ElderlyMonitoringPausedScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyWinterShield,
        name: RouteNames.elderlyWinterShield,
        builder: (context, state) => const WinterShieldScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyWinterCheckIn,
        name: RouteNames.elderlyWinterCheckIn,
        builder: (context, state) => const WinterWellnessCheckInScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyReminderAlarm,
        name: RouteNames.elderlyReminderAlarm,
        builder: (context, state) => const MedicineAlarmScreen(),
      ),
      GoRoute(
        path: RoutePaths.elderlyAlerts,
        name: RouteNames.elderlyAlerts,
        builder: (context, state) => const ElderlyAlertsScreen(),
      ),

      // Caregiver / Family role bottom navigation shell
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
            builder: (context, state) => const LovedOnesListScreen(),
          ),
          GoRoute(
            path: RoutePaths.caregiverAlerts,
            name: RouteNames.caregiverAlerts,
            builder: (context, state) => const AlertsAndNotificationsScreen(),
          ),
          GoRoute(
            path: RoutePaths.caregiverSettings,
            name: RouteNames.caregiverSettings,
            builder: (context, state) => const CaregiverSettingsScreen(),
          ),
        ],
      ),

      // Caregiver / Family full-screen flows
      GoRoute(
        path: RoutePaths.caregiverProfileSetup,
        name: RouteNames.caregiverProfileSetup,
        builder: (context, state) => const FamilyProfileSetupScreen(),
      ),
      GoRoute(
        path: RoutePaths.caregiverAddLovedOne,
        name: RouteNames.caregiverAddLovedOne,
        builder: (context, state) => const AddLovedOneScreen(),
      ),
      GoRoute(
        path: RoutePaths.caregiverConnectionStatus,
        name: RouteNames.caregiverConnectionStatus,
        builder: (context, state) => const ConnectionStatusScreen(),
      ),
      GoRoute(
        path: RoutePaths.caregiverLovedOneDetails,
        name: RouteNames.caregiverLovedOneDetails,
        builder: (context, state) => const LovedOneDetailsScreen(),
      ),
      GoRoute(
        path: RoutePaths.caregiverActivityHistory,
        name: RouteNames.caregiverActivityHistory,
        builder: (context, state) => const ActivityHistoryScreen(),
      ),
      GoRoute(
        path: RoutePaths.caregiverIncidentDetails,
        name: RouteNames.caregiverIncidentDetails,
        builder: (context, state) => const IncidentDetailsScreen(),
      ),
      GoRoute(
        path: RoutePaths.caregiverNotificationSettings,
        name: RouteNames.caregiverNotificationSettings,
        builder: (context, state) =>
            const FamilyNotificationSettingsScreen(),
      ),
      GoRoute(
        path: RoutePaths.caregiverWinterOverview,
        name: RouteNames.caregiverWinterOverview,
        builder: (context, state) => const CaregiverWinterOverviewScreen(),
      ),
    ],
  );
});
