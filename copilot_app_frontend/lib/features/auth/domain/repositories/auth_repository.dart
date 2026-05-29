import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../data/models/user_model.dart';

abstract class AuthRepository {
  Future<Either<Failure, AuthResponseModel>> login(String email, String password, {bool rememberMe = false});
  Future<Either<Failure, AuthResponseModel>> signup({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String role,
  });
  Future<Either<Failure, void>> logout();
  Future<Either<Failure, void>> forgotPassword(String email);
  Future<Either<Failure, void>> resetPassword(String email, String token, String newPassword);
  Future<Either<Failure, UserModel>> getCurrentUser();
  Future<UserModel?> getCachedUser();
  bool get isLoggedIn;
}
