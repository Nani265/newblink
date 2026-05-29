import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';

import '../error/failures.dart';
import '../network/api_client.dart';

enum UploadType { vehicle, driver }

class UploadService {
  final ApiClient _apiClient;

  UploadService(this._apiClient);

  /// Upload image from bytes (for web)
  Future<Either<Failure, String>> uploadImage({
    required Uint8List imageBytes,
    required String fileName,
    required UploadType type,
  }) async {
    try {
      final endpoint = type == UploadType.vehicle
          ? '/upload/vehicle-image'
          : '/upload/driver-image';

      // Determine content type from file extension
      final extension = fileName.split('.').last.toLowerCase();
      String mimeType = 'image/jpeg';
      if (extension == 'png') {
        mimeType = 'image/png';
      } else if (extension == 'gif') {
        mimeType = 'image/gif';
      } else if (extension == 'webp') {
        mimeType = 'image/webp';
      }

      final formData = FormData.fromMap({
        'image': MultipartFile.fromBytes(
          imageBytes,
          filename: fileName,
          contentType: MediaType.parse(mimeType),
        ),
      });

      final response = await _apiClient.dio.post(
        endpoint,
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
        ),
      );

      if (response.data['success'] == true && response.data['image_url'] != null) {
        return Right(response.data['image_url'] as String);
      }

      return Left(ServerFailure(response.data['message'] ?? 'Upload failed'));
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'Upload failed'));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
