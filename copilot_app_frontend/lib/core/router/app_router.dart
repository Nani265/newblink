import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth_cubit.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/installation/presentation/pages/installation_page.dart';
import 'fleet_owner_shell_page.dart';
import 'admin_shell_page.dart';

/// App routes
class AppRoutes {
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String vehicles = '/vehicles';
  static const String vehicleDetail = '/vehicles/:id';
  static const String apsStats = '/aps-stats';
  static const String tripReport = '/trip-report/:vehicleId';
  static const String driverTripReport = '/driver-trip-report/:driverId';
  static const String drivers = '/drivers';
  static const String driverDetail = '/drivers/:id';
  static const String walkthrough = '/walkthrough';
  static const String tripLogs = '/trip-logs';
  static const String settings = '/settings';
  static const String myDevices = '/my-devices';
  // Admin routes
  static const String fleets = '/fleets';
  static const String fleetDashboard = '/fleets/:id';
  static const String devices = '/devices';
  static const String manufacturing = '/manufacturing';
  static const String sales = '/sales';
  static const String installation = '/installation';
  static const String team = '/team';
  static const String piControl = '/pi-control';
  static const String faceRecognitionAlerts = '/face-recognition-alerts';
  static const String apiForwardingMonitor = '/api-forwarding-monitor';
}

/// Router configuration
class AppRouter {
  static final _rootNavigatorKey = GlobalKey<NavigatorState>();

  /// Get the default route for a user role
  static String _getDefaultRouteForRole(String role) {
    switch (role) {
      case 'manufacturer':
        return AppRoutes.manufacturing;
      case 'installation':
        return AppRoutes.installation;
      case 'sales':
        return AppRoutes.sales;
      case 'admin':
        return AppRoutes.fleets;
      case 'fleet_owner':
      default:
        return AppRoutes.dashboard;
    }
  }

  static GoRouter createRouter(AuthCubit authCubit) {
    return GoRouter(
      navigatorKey: _rootNavigatorKey,
      initialLocation: AppRoutes.dashboard,
      debugLogDiagnostics: true,
      refreshListenable: GoRouterRefreshStream(authCubit.stream),
      redirect: (context, state) {
        final authState = authCubit.state;
        final isLoggedIn = authState is AuthAuthenticated;
        final isLoading = authState is AuthInitial || authState is AuthLoading;
        final isLoggingIn = state.matchedLocation == AppRoutes.login;

        // While checking auth status, don't redirect - let the splash/loading show
        if (isLoading) {
          return null;
        }

        // If not logged in and not on login page, redirect to login
        if (!isLoggedIn && !isLoggingIn) {
          return AppRoutes.login;
        }

        // If logged in and on login page, redirect to appropriate dashboard based on role
        if (isLoggedIn && isLoggingIn) {
          final user = (authState as AuthAuthenticated).user;
          return _getDefaultRouteForRole(user.role);
        }

        // If logged in and on dashboard, redirect specialized roles to their page
        if (isLoggedIn && state.matchedLocation == AppRoutes.dashboard) {
          final user = (authState as AuthAuthenticated).user;
          if (user.hasSpecializedRole) {
            return _getDefaultRouteForRole(user.role);
          }
        }

        return null;
      },
      routes: [
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) => const LoginPage(),
        ),
        // Shell route for authenticated pages
        ShellRoute(
          builder: (context, state, child) {
            // Use BlocBuilder to reactively rebuild when auth state changes
            return BlocBuilder<AuthCubit, AuthState>(
              builder: (context, authState) {
                // Show loading screen while checking auth
                if (authState is AuthInitial || authState is AuthLoading) {
                  return const Scaffold(
                    body: Center(
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                
                if (authState is AuthAuthenticated) {
                  // Admin and specialized roles (manufacturer, installation, sales) use AdminShellPage
                  // AdminShellPage filters sidebar items based on user role
                  if (authState.user.isAdmin || authState.user.hasSpecializedRole) {
                    return AdminShellPage(
                      currentLocation: state.uri.toString(),
                      child: child,
                    );
                  }
                  // Fleet owners use FleetOwnerShellPage
                  return FleetOwnerShellPage(
                    currentLocation: state.uri.toString(),
                    child: child,
                  );
                }
                
                // Not authenticated - show loading while redirect happens
                return const Scaffold(
                  body: Center(
                    child: CircularProgressIndicator(),
                  ),
                );
              },
            );
          },
          routes: [
            GoRoute(
              path: AppRoutes.dashboard,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: DashboardPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.vehicles,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: VehiclesPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.vehicleDetail,
              pageBuilder: (context, state) {
                final vehicleId = state.pathParameters['id'];
                return NoTransitionPage(
                  child: VehicleDetailPageWrapper(vehicleId: vehicleId),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.tripLogs,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: TripLogsPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.apsStats,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: ApsStatsPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.tripReport,
              pageBuilder: (context, state) {
                final vehicleId = state.pathParameters['vehicleId'];
                final date = state.uri.queryParameters['date'];
                return NoTransitionPage(
                  child: TripReportPageWrapper(vehicleId: vehicleId, date: date),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.driverTripReport,
              pageBuilder: (context, state) {
                final driverId = state.pathParameters['driverId'];
                final date = state.uri.queryParameters['date'];
                return NoTransitionPage(
                  child: DriverTripReportPageWrapper(driverId: driverId, date: date),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.drivers,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: DriversPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.driverDetail,
              pageBuilder: (context, state) {
                final driverId = state.pathParameters['id'];
                return NoTransitionPage(
                  child: DriverDetailPageWrapper(driverId: driverId),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.walkthrough,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: WalkthroughPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.settings,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: SettingsPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.myDevices,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: MyDevicesPageWrapper(),
              ),
            ),
            // Admin routes
            GoRoute(
              path: AppRoutes.fleets,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: FleetsPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.fleetDashboard,
              pageBuilder: (context, state) {
                final fleetId = state.pathParameters['id'];
                return NoTransitionPage(
                  child: FleetDashboardPageWrapper(fleetId: fleetId),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.devices,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: DevicesPageWrapper(),
              ),
            ),
            // New admin routes
            GoRoute(
              path: AppRoutes.manufacturing,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: ManufacturingPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.sales,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: SalesPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.installation,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: InstallationPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.team,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: TeamPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.piControl,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: PiControlPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.faceRecognitionAlerts,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: FaceRecognitionAlertsPageWrapper(),
              ),
            ),
            GoRoute(
              path: AppRoutes.apiForwardingMonitor,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: ApiForwardingMonitorPageWrapper(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Stream to refresh router on auth state changes
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final dynamic _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

// Page wrappers - these will be filled in by the shell
class DashboardPageWrapper extends StatelessWidget {
  const DashboardPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class VehiclesPageWrapper extends StatelessWidget {
  const VehiclesPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class VehicleDetailPageWrapper extends StatelessWidget {
  final String? vehicleId;
  const VehicleDetailPageWrapper({super.key, this.vehicleId});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class ApsStatsPageWrapper extends StatelessWidget {
  const ApsStatsPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class DriversPageWrapper extends StatelessWidget {
  const DriversPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class DriverDetailPageWrapper extends StatelessWidget {
  final String? driverId;
  const DriverDetailPageWrapper({super.key, this.driverId});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class WalkthroughPageWrapper extends StatelessWidget {
  const WalkthroughPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class SettingsPageWrapper extends StatelessWidget {
  const SettingsPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class MyDevicesPageWrapper extends StatelessWidget {
  const MyDevicesPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class FleetsPageWrapper extends StatelessWidget {
  const FleetsPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class FleetDashboardPageWrapper extends StatelessWidget {
  final String? fleetId;
  const FleetDashboardPageWrapper({super.key, this.fleetId});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class DevicesPageWrapper extends StatelessWidget {
  const DevicesPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class ManufacturingPageWrapper extends StatelessWidget {
  const ManufacturingPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class SalesPageWrapper extends StatelessWidget {
  const SalesPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class InstallationPageWrapper extends StatelessWidget {
  const InstallationPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const InstallationPage();
}

class TeamPageWrapper extends StatelessWidget {
  const TeamPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class PiControlPageWrapper extends StatelessWidget {
  const PiControlPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class FaceRecognitionAlertsPageWrapper extends StatelessWidget {
  const FaceRecognitionAlertsPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class ApiForwardingMonitorPageWrapper extends StatelessWidget {
  const ApiForwardingMonitorPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class TripLogsPageWrapper extends StatelessWidget {
  const TripLogsPageWrapper({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class TripReportPageWrapper extends StatelessWidget {
  final String? vehicleId;
  final String? date;
  const TripReportPageWrapper({super.key, this.vehicleId, this.date});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class DriverTripReportPageWrapper extends StatelessWidget {
  final String? driverId;
  final String? date;
  const DriverTripReportPageWrapper({super.key, this.driverId, this.date});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
