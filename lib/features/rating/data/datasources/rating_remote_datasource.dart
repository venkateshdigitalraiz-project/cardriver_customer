import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/storage/app_auth_storage.dart';
import '../models/rating_model.dart';

abstract class RatingRemoteDataSource {
  Future<bool> submitRating(RatingModel ratingModel);
}

class RatingRemoteDataSourceImpl implements RatingRemoteDataSource {
  final Dio dio;

  RatingRemoteDataSourceImpl({required this.dio});

  Future<Map<String, String>> _resolveAuthHeaders() async {
    final token = await AppAuthStorage.getOrCollectToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Cookie': 'user_token=$token',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  String? _extractErrorMessage(dynamic data) {
    if (data is Map && data['message'] != null) {
      return data['message'].toString();
    }
    if (data is String && data.trim().isNotEmpty) {
      return data.trim();
    }
    return null;
  }

  @override
  Future<bool> submitRating(RatingModel ratingModel) async {
    try {
      final headers = await _resolveAuthHeaders();
      final body = ratingModel.toJson();

      final List<String> endpoints = [
        ApiEndpoints.driverBookingReview,
        '${ApiEndpoints.baseUrl}/user/bookings/review',
        '${ApiEndpoints.driverBooking}/review',
        '${ApiEndpoints.driverBooking}/rate',
      ];

      String? lastErrorMessage;
      for (final endpoint in endpoints) {
        debugPrint('⭐ Rating API Request -> POST $endpoint with body: $body');
        try {
          final response = await dio.post(
            endpoint,
            data: body,
            options: Options(headers: headers),
          );

          if (response.statusCode == 200 || response.statusCode == 201) {
            debugPrint('⭐ Rating submitted successfully via $endpoint');
            return true;
          }
        } on DioException catch (dioErr) {
          final statusCode = dioErr.response?.statusCode;
          lastErrorMessage =
              _extractErrorMessage(dioErr.response?.data) ?? dioErr.message;
          if (statusCode == 404 || statusCode == 405) {
            debugPrint(
              '⚠️ Endpoint $endpoint returned $statusCode, trying next...',
            );
            continue;
          }
          throw ServerFailure(lastErrorMessage ?? 'Failed to submit rating');
        }
      }

      throw ServerFailure(lastErrorMessage ?? 'Failed to submit rating');
    } on Failure {
      rethrow;
    } catch (e) {
      debugPrint('❌ Rating submission error: $e');
      throw ServerFailure(e.toString());
    }
  }
}

