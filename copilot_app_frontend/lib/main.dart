import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/config/app_config.dart';
import 'core/di/injection_container.dart' as di;
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_cubit.dart';
import 'features/auth/presentation/bloc/auth_state.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await di.init();
  if (AppConfig.enableLogging || AppConfig.isDevelopment) {
    debugPrint('Sapience API: ${AppConfig.apiBaseUrl}');
  }
  runApp(const SapienceApp());
}

class SapienceApp extends StatefulWidget {
  const SapienceApp({super.key});

  @override
  State<SapienceApp> createState() => _SapienceAppState();
}

class _SapienceAppState extends State<SapienceApp> {
  late final AuthCubit _authCubit;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _authCubit = di.sl<AuthCubit>()..checkAuthStatus();
    _router = AppRouter.createRouter(_authCubit);
    
    // Set up token expiration callback
    ApiClient.onTokenExpired = () {
      // Force logout when token expires
      _authCubit.logout();
    };
  }

  @override
  void dispose() {
    ApiClient.onTokenExpired = null;
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _authCubit,
      child: MaterialApp.router(
        routerConfig: _router,
        title: 'Blinksmart | Powered by CoPilot Al',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        builder: (context, child) {
          return BlocListener<AuthCubit, AuthState>(
            listener: (context, state) {
              if (state is AuthError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
    );
  }
}
