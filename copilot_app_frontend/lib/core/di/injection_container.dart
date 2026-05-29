import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_client.dart';
import '../services/alert_service.dart';
import '../services/browser_notification_service.dart';
import '../services/upload_service.dart';
import '../services/websocket_service.dart';
import '../../features/auth/data/datasources/auth_local_datasource.dart';
import '../../features/auth/data/datasources/auth_remote_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/presentation/bloc/auth_cubit.dart';
import '../../features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../features/dashboard/domain/repositories/dashboard_repository.dart';
import '../../features/dashboard/presentation/bloc/dashboard_cubit.dart';
import '../../features/drivers/data/datasources/driver_remote_datasource.dart';
import '../../features/drivers/data/repositories/driver_repository_impl.dart';
import '../../features/drivers/domain/repositories/driver_repository.dart';
import '../../features/drivers/presentation/bloc/driver_detail_cubit.dart';
import '../../features/drivers/presentation/bloc/drivers_cubit.dart';
import '../../features/vehicles/data/datasources/vehicle_remote_datasource.dart';
import '../../features/vehicles/data/repositories/vehicle_repository_impl.dart';
import '../../features/vehicles/domain/repositories/vehicle_repository.dart';
import '../../features/vehicles/presentation/bloc/vehicle_detail_cubit.dart';
import '../../features/vehicles/presentation/bloc/vehicles_cubit.dart';
import '../../features/aps_stats/data/datasources/aps_stats_remote_datasource.dart';
import '../../features/aps_stats/data/repositories/aps_stats_repository_impl.dart';
import '../../features/aps_stats/domain/repositories/aps_stats_repository.dart';
import '../../features/aps_stats/presentation/bloc/aps_stats_cubit.dart';
import '../../features/devices/data/datasources/device_remote_datasource.dart';
import '../../features/devices/data/repositories/device_repository_impl.dart';
import '../../features/devices/domain/repositories/device_repository.dart';
import '../../features/devices/presentation/bloc/device_cubit.dart';
import '../../features/pi_control/data/datasources/pi_control_remote_datasource.dart';
import '../../features/pi_control/data/repositories/pi_control_repository_impl.dart';
import '../../features/pi_control/domain/repositories/pi_control_repository.dart';
import '../../features/pi_control/presentation/bloc/pi_control_cubit.dart';
import '../../features/trip_report/data/datasources/trip_report_remote_datasource.dart';
import '../../features/trip_report/data/repositories/trip_report_repository_impl.dart';
import '../../features/trip_report/domain/repositories/trip_report_repository.dart';
import '../../features/trip_report/presentation/bloc/trip_report_cubit.dart';
import '../../features/driver_trip_report/data/datasources/driver_trip_report_remote_datasource.dart';
import '../../features/driver_trip_report/data/repositories/driver_trip_report_repository_impl.dart';
import '../../features/driver_trip_report/domain/repositories/driver_trip_report_repository.dart';
import '../../features/driver_trip_report/presentation/bloc/driver_trip_report_cubit.dart';
import '../../features/trip_logs/data/datasources/trip_logs_remote_datasource.dart';
import '../../features/trip_logs/data/repositories/trip_logs_repository_impl.dart';
import '../../features/trip_logs/domain/repositories/trip_logs_repository.dart';
import '../../features/trip_logs/presentation/bloc/trip_logs_cubit.dart';
import '../../features/api_forwarding_monitor/data/datasources/api_forwarding_monitor_remote_datasource.dart';
import '../../features/api_forwarding_monitor/data/repositories/api_forwarding_monitor_repository_impl.dart';
import '../../features/api_forwarding_monitor/domain/repositories/api_forwarding_monitor_repository.dart';
import '../../features/api_forwarding_monitor/presentation/bloc/api_forwarding_monitor_cubit.dart';
import '../../features/installation/installed_vehicles/data/datasources/installed_vehicles_remote_datasource.dart';
import '../../features/installation/installed_vehicles/data/repositories/installed_vehicles_repository_impl.dart';
import '../../features/installation/installed_vehicles/domain/repositories/installed_vehicles_repository.dart';
import '../../features/installation/installed_vehicles/presentation/bloc/installed_vehicles_cubit.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // External
  final sharedPreferences = await SharedPreferences.getInstance();
  sl.registerLazySingleton(() => sharedPreferences);

  // Core
  final apiClient = ApiClient(sl());
  ApiClient.setInstance(apiClient);
  sl.registerLazySingleton(() => apiClient);
  sl.registerLazySingleton(() => UploadService(sl()));
  sl.registerLazySingleton(() => WebSocketService(sl()));
  sl.registerLazySingleton(() => AlertService(sl<WebSocketService>(), sl<ApiClient>()));
  sl.registerLazySingleton(() => BrowserNotificationService(sl<AlertService>()));

  // Auth
  sl.registerLazySingleton<AuthLocalDataSource>(
    () => AuthLocalDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(sl(), sl(), sl()),
  );
  sl.registerFactory(() => AuthCubit(sl(), sl<AlertService>(), sl<BrowserNotificationService>()));

  // Dashboard
  sl.registerLazySingleton<DashboardRemoteDataSource>(
    () => DashboardRemoteDataSourceImpl(dio: sl<ApiClient>().dio),
  );
  sl.registerLazySingleton<DashboardRepository>(
    () => DashboardRepositoryImpl(remoteDataSource: sl()),
  );
  sl.registerFactory(() => DashboardCubit(
    repository: sl(),
    webSocketService: sl(),
  ));

  // Vehicles
  sl.registerLazySingleton<VehicleRemoteDataSource>(
    () => VehicleRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<VehicleRepository>(
    () => VehicleRepositoryImpl(sl()),
  );
  sl.registerFactory(() => VehiclesCubit(sl()));
  sl.registerFactory(() => VehicleDetailCubit(sl(), sl<WebSocketService>()));

  // Drivers
  sl.registerLazySingleton<DriverRemoteDataSource>(
    () => DriverRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<DriverRepository>(
    () => DriverRepositoryImpl(sl()),
  );
  sl.registerFactory(() => DriversCubit(sl()));
  sl.registerFactory(() => DriverDetailCubit(sl()));

  // APS Stats
  sl.registerLazySingleton<ApsStatsRemoteDataSource>(
    () => ApsStatsRemoteDataSourceImpl(dio: sl<ApiClient>().dio),
  );
  sl.registerLazySingleton<ApsStatsRepository>(
    () => ApsStatsRepositoryImpl(remoteDataSource: sl()),
  );
  sl.registerFactory(() => ApsStatsCubit(repository: sl()));

  // Devices
  sl.registerLazySingleton<DeviceRemoteDataSource>(
    () => DeviceRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<DeviceRepository>(
    () => DeviceRepositoryImpl(sl()),
  );
  sl.registerFactory(() => DeviceCubit(sl()));

  // Pi Control
  sl.registerLazySingleton<PiControlRemoteDataSource>(
    () => PiControlRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<PiControlRepository>(
    () => PiControlRepositoryImpl(sl()),
  );
  sl.registerFactory(() => PiControlCubit(sl()));

  // Trip Report
  sl.registerLazySingleton<TripReportRemoteDataSource>(
    () => TripReportRemoteDataSourceImpl(dio: sl<ApiClient>().dio),
  );
  sl.registerLazySingleton<TripReportRepository>(
    () => TripReportRepositoryImpl(remoteDataSource: sl()),
  );
  sl.registerFactory(() => TripReportCubit(repository: sl()));

  // Driver Trip Report
  sl.registerLazySingleton<DriverTripReportRemoteDataSource>(
    () => DriverTripReportRemoteDataSourceImpl(dio: sl<ApiClient>().dio),
  );
  sl.registerLazySingleton<DriverTripReportRepository>(
    () => DriverTripReportRepositoryImpl(remoteDataSource: sl()),
  );
  sl.registerFactory(() => DriverTripReportCubit(repository: sl()));

  // Trip Logs
  sl.registerLazySingleton<TripLogsRemoteDataSource>(
    () => TripLogsRemoteDataSourceImpl(dio: sl<ApiClient>().dio),
  );
  sl.registerLazySingleton<TripLogsRepository>(
    () => TripLogsRepositoryImpl(remoteDataSource: sl()),
  );
  sl.registerFactory(() => TripLogsCubit(repository: sl()));

  // API Forwarding Monitor
  sl.registerLazySingleton<ApiForwardingMonitorRemoteDataSource>(
    () => ApiForwardingMonitorRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<ApiForwardingMonitorRepository>(
    () => ApiForwardingMonitorRepositoryImpl(remoteDataSource: sl()),
  );
  sl.registerFactory(
      () => ApiForwardingMonitorCubit(repository: sl()));

  // Installation — Installed Vehicles
  sl.registerLazySingleton<InstalledVehiclesRemoteDataSource>(
    () => InstalledVehiclesRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<InstalledVehiclesRepository>(
    () => InstalledVehiclesRepositoryImpl(sl()),
  );
  sl.registerFactory(() => InstalledVehiclesCubit(sl(), sl<WebSocketService>()));
}
