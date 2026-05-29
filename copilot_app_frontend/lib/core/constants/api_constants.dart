import '../config/app_config.dart';

class ApiConstants {
  /// Base URL from environment configuration
  static String get baseUrl => AppConfig.apiBaseUrl;

  // Auth endpoints
  static const String login = '/auth/login';
  static const String signup = '/auth/signup';
  static const String logout = '/auth/logout';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';

  // Vehicle endpoints
  static const String createVehicle = '/create-vehicle';
  static const String getVehicles = '/get-vehicles';
  static const String getVehicle = '/get-vehicle'; // + /:id
  static const String editVehicle = '/edit-vehicle'; // + /:id
  static const String deleteVehicle = '/delete-vehicle'; // + /:id
  static const String getTrackVehicle = '/get-track-vehicle'; // + /:id
  static const String getGraphVehicle = '/get-graph-vehicle'; // + /:id

  // Driver endpoints
  static const String createDriver = '/create-driver';
  static const String getDrivers = '/get-drivers';
  static const String getDriver = '/get-driver'; // + /:id
  static const String getDriverDetail = '/get-driver-detail'; // + /:id
  static const String editDriver = '/edit-driver'; // + /:id
  static const String deleteDriver = '/delete-driver'; // + /:id
  static const String transferDriver = '/transfer-driver'; // + /:id
  static const String driverPerformance =
      '/driver-performance'; // + /:vehicle_id
  static const String driverLiveStatus = '/driver-live-status'; // + /:id
  static const String batchDriverStatus = '/batch-driver-status'; // ?ids=1,2,3
  static const String driverFeed = '/driver-feed'; // + /:id
  static const String driverFeedDateSummary =
      '/driver-feed'; // + /:id/date-summary

  // Dashboard endpoints
  static const String adminDashboard = '/admin-dashboard';
  static const String fleetDashboard = '/fleet-dashboard';

  // Events endpoints
  static const String fleetEvents = '/fleet-events';

  // Upload endpoints
  static const String uploadVehicleImage = '/upload/vehicle-image';
  static const String uploadDriverImage = '/upload/driver-image';

  // Trip/Route endpoints
  static const String trips = '/trips'; // GET /trips?date=week&limit=50
  static const String vehicleLiveLocation =
      '/live-location/vehicle'; // + /:vehicle_id
  static const String batchVehicleStatus =
      '/batch-vehicle-status'; // ?ids=1,2,3
  static const String tripLogs = '/trip-logs'; // + /:id
  static const String vehicleHistory = '/vehicle-history'; // + /:id
  static const String getRouteByDate = '/get-route-by-date';
  static const String getRouteLast10Days = '/get-route-last-date-10';

  // APS Stats endpoints
  static const String apsStats = '/aps-stats';

  // Events/Alerts endpoints
  static const String events = '/events';

  // Notifications endpoints
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static const String notificationsReadAll = '/notifications/read-all';

  // Device endpoints
  static const String createDevice = '/create-device';
  static const String getDevices = '/get-device';
  static const String searchDevices = '/search-device';
  static const String assignDevice = '/assign-device';
  static const String unassignDevice = '/unassign-device'; // + /:id

  // User endpoints
  static const String searchUsers = '/search-users';
  static const String getFleetOwners = '/get-fleet-owners';
}
