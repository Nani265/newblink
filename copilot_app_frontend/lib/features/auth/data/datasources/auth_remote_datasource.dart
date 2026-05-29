import '../../../../core/constants/api_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../models/user_model.dart';

abstract class AuthRemoteDataSource {
  Future<AuthResponseModel> login(String email, String password, {bool rememberMe = false});
  Future<AuthResponseModel> signup({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String role,
  });
  Future<void> logout();
  Future<void> forgotPassword(String email);
  Future<void> resetPassword(String email, String token, String newPassword);
  Future<UserModel> getCurrentUser();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final ApiClient _apiClient;

  AuthRemoteDataSourceImpl(this._apiClient);

  @override
  Future<AuthResponseModel> login(String email, String password, {bool rememberMe = false}) async {
    final response = await _apiClient.post(
      ApiConstants.login,
      data: {
        'email': email,
        'password': password,
      },
    );

    if (response['success'] == true && response['data'] != null) {
      final authResponse = AuthResponseModel.fromJson(response['data']);
      // Only persist token if rememberMe is true
      if (rememberMe) {
        await _apiClient.saveToken(authResponse.accessToken);
      } else {
        // Set token in memory only (for current session)
        _apiClient.setSessionToken(authResponse.accessToken);
      }
      return authResponse;
    }

    throw ServerException(message: response['message'] ?? 'Login failed');
  }

  @override
  Future<AuthResponseModel> signup({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String role,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.signup,
      data: {
        'first_name': firstName,
        'last_name': lastName,
        'email': email,
        'password': password,
        'role': role,
      },
    );

    if (response['success'] == true && response['data'] != null) {
      final authResponse = AuthResponseModel.fromJson(response['data']);
      await _apiClient.saveToken(authResponse.accessToken);
      return authResponse;
    }

    throw ServerException(message: response['message'] ?? 'Signup failed');
  }

  @override
  Future<void> logout() async {
    try {
      await _apiClient.post(ApiConstants.logout);
    } finally {
      await _apiClient.clearToken();
    }
  }

  @override
  Future<void> forgotPassword(String email) async {
    final response = await _apiClient.post(
      ApiConstants.forgotPassword,
      data: {'email': email},
    );

    if (response['success'] != true) {
      throw ServerException(message: response['message'] ?? 'Failed to send reset email');
    }
  }

  @override
  Future<void> resetPassword(String email, String token, String newPassword) async {
    final response = await _apiClient.post(
      ApiConstants.resetPassword,
      data: {
        'email': email,
        'token': token,
        'new_password': newPassword,
      },
    );

    if (response['success'] != true) {
      throw ServerException(message: response['message'] ?? 'Failed to reset password');
    }
  }

  @override
  Future<UserModel> getCurrentUser() async {
    final response = await _apiClient.get('/auth/me');

    if (response['success'] == true && response['data'] != null) {
      return UserModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Failed to get current user');
  }
}
