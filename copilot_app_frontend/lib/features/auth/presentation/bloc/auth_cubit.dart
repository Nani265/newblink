import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/alert_service.dart';
import '../../../../core/services/browser_notification_service.dart';
import '../../data/models/user_model.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository _authRepository;
  final AlertService _alertService;
  final BrowserNotificationService _browserNotificationService;
  UserModel? _currentUser;

  AuthCubit(
    this._authRepository,
    this._alertService,
    this._browserNotificationService,
  ) : super(AuthInitial());

  UserModel? get currentUser => _currentUser;

  Future<void> checkAuthStatus() async {
    emit(AuthLoading());
    
    if (_authRepository.isLoggedIn) {
      // Try to restore user from cache
      final cachedUser = await _authRepository.getCachedUser();
      if (cachedUser != null) {
        _currentUser = cachedUser;
        emit(AuthAuthenticated(cachedUser));
        return;
      }
    }
    emit(AuthUnauthenticated());
  }

  Future<void> login(String email, String password, {bool rememberMe = false}) async {
    emit(AuthLoading());

    final result = await _authRepository.login(email, password, rememberMe: rememberMe);

    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (authResponse) {
        _currentUser = authResponse.user;
        emit(AuthAuthenticated(authResponse.user));
        // Reload notifications for the new user
        _alertService.loadEventsFromBackend();
      },
    );
  }

  Future<void> signup({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    String role = 'user',
  }) async {
    emit(AuthLoading());

    final result = await _authRepository.signup(
      firstName: firstName,
      lastName: lastName,
      email: email,
      password: password,
      role: role,
    );

    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (authResponse) {
        _currentUser = authResponse.user;
        emit(AuthAuthenticated(authResponse.user));
      },
    );
  }

  Future<void> logout() async {
    emit(AuthLoading());

    // Clear notifications before logout
    _alertService.clearAll();
    _browserNotificationService.clearNotifiedAlerts();

    final result = await _authRepository.logout();

    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (_) {
        _currentUser = null;
        emit(AuthUnauthenticated());
      },
    );
  }

  Future<void> forgotPassword(String email) async {
    emit(AuthLoading());

    final result = await _authRepository.forgotPassword(email);

    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (_) => emit(AuthUnauthenticated()),
    );
  }

  /// Refresh current user data from the backend
  /// This is useful when user's role or other data has been changed by admin
  /// Returns the old role if it changed, null otherwise
  Future<String?> refreshCurrentUser() async {
    if (state is! AuthAuthenticated) return null;

    final oldRole = _currentUser?.role;
    final result = await _authRepository.getCurrentUser();

    return result.fold(
      (failure) {
        // If refresh fails, keep current state (don't log out)
        return null;
      },
      (user) {
        _currentUser = user;
        emit(AuthAuthenticated(user));
        // Return old role if it changed
        if (oldRole != null && oldRole != user.role) {
          return oldRole;
        }
        return null;
      },
    );
  }
}
