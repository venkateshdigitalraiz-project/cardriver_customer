import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_logger.dart';
import '../../domain/entities/create_job_request_entity.dart';
import '../../domain/entities/job_post_response_entity.dart';
import '../../domain/entities/user_job_entity.dart';

abstract class JobsRemoteDataSource {
  Future<JobPostResponseEntity> postJob(CreateJobRequestEntity request);
  Future<Map<String, dynamic>> verifyJobPayment({
    required String jobId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  });
  Future<UserJobListResponseEntity> getMyJobs({
    int page = 1,
    int limit = 10,
    String search = '',
    String status = '',
  });
  Future<bool> deleteJob(String jobId);
  Future<UserJobEntity> getJobDetails(String jobId);
}

class JobsRemoteDataSourceImpl implements JobsRemoteDataSource {
  final Dio dio;

  JobsRemoteDataSourceImpl({Dio? dio}) : dio = dio ?? createLoggedDio();

  static String _extractCleanToken(String? raw) {
    if (raw == null) return '';
    var token = raw.trim();
    if (token.contains('user_token=')) {
      token = token.split('user_token=').last.split(';').first.trim();
    } else if (token.contains('token=')) {
      token = token.split('token=').last.split(';').first.trim();
    } else if (token.contains(';')) {
      token = token.split(';').first.trim();
    }
    if (token.startsWith('Bearer ')) {
      token = token.substring(7).trim();
    }
    if ((token.startsWith('"') && token.endsWith('"')) ||
        (token.startsWith("'") && token.endsWith("'"))) {
      token = token.substring(1, token.length - 1).trim();
    }
    return token;
  }

  Future<String> _resolveToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in ['token', 'auth_cookie', 'auth_token', 'jwt_token']) {
        final val = prefs.getString(key);
        if (val != null && val.isNotEmpty) {
          final clean = _extractCleanToken(val);
          if (clean.isNotEmpty) return clean;
        }
      }
    } catch (e) {
      debugPrint('⚠️ [JobsRemoteDataSource] Error reading preferences: $e');
    }
    return '';
  }

  @override
  Future<JobPostResponseEntity> postJob(CreateJobRequestEntity request) async {
    final token = await _resolveToken();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final payload = request.toJson();

    debugPrint('🌍 API Request -> POST ${ApiEndpoints.userJobs}');
    debugPrint('🔑 Authorization -> Bearer ${token.isNotEmpty ? "${token.substring(0, token.length > 15 ? 15 : token.length)}..." : "NONE"}');
    debugPrint('📦 Payload -> ${jsonEncode(payload)}');

    try {
      final response = await dio.post(
        ApiEndpoints.userJobs,
        data: payload,
        options: Options(
          headers: headers,
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      debugPrint('✅ API Response [${response.statusCode}] -> ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        dynamic responseData = response.data;
        if (responseData is String) {
          try {
            responseData = jsonDecode(responseData);
          } catch (_) {}
        }
        if (responseData is Map<String, dynamic>) {
          return JobPostResponseEntity.fromJson(responseData);
        }
      } else {
        dynamic responseData = response.data;
        if (responseData is Map<String, dynamic> && responseData['message'] != null) {
          throw Exception(responseData['message'].toString());
        }
      }
    } catch (e) {
      debugPrint('⚠️ [JobsRemoteDataSource] Error posting job: $e');
      rethrow;
    }

    throw Exception('Failed to post job. Please try again.');
  }

  @override
  Future<Map<String, dynamic>> verifyJobPayment({
    required String jobId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    final token = await _resolveToken();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final payload = <String, dynamic>{
      'jobId': jobId,
      'razorpayOrderId': razorpayOrderId,
      'razorpayPaymentId': razorpayPaymentId,
      'razorpaySignature': razorpaySignature,
    };

    debugPrint('🌍 API Request -> POST ${ApiEndpoints.verifyUserJobPayment}');
    debugPrint('🌍 Verify Job Payment Payload -> $payload');

    try {
      final response = await dio.post(
        ApiEndpoints.verifyUserJobPayment,
        data: payload,
        options: Options(
          headers: headers,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      debugPrint(
        '✅ Verify Job Payment Response -> Status: ${response.statusCode}',
      );
      debugPrint('📦 [VERIFY JOB PAYMENT FULL RESPONSE] ${response.data}');

      if (response.statusCode == 401 || response.statusCode == 403) {
        throw Exception('Session expired. Please log in again to verify payment.');
      }

      final dynamic rawData = response.data is String
          ? json.decode(response.data as String)
          : response.data;
      final Map<String, dynamic> dataMap = rawData is Map<String, dynamic>
          ? rawData
          : <String, dynamic>{};

      if ((response.statusCode != null &&
              response.statusCode! >= 200 &&
              response.statusCode! < 300 &&
              dataMap['success'] != false) ||
          dataMap['alreadyPaid'] == true) {
        return dataMap;
      }

      final msg =
          dataMap['message']?.toString() ??
          'Job payment verification failed. Please try again.';
      throw Exception(msg);
    } on DioException catch (e) {
      final responseMap = e.response?.data is Map<String, dynamic>
          ? e.response!.data as Map<String, dynamic>
          : null;
      final msg =
          responseMap?['message']?.toString() ??
          e.message ??
          'Job payment verification failed.';
      throw Exception(msg);
    } catch (e) {
      throw Exception(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Future<UserJobListResponseEntity> getMyJobs({
    int page = 1,
    int limit = 10,
    String search = '',
    String status = '',
  }) async {
    final token = await _resolveToken();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final queryParams = <String, dynamic>{
      'myJobs': 'true',
      'page': page,
      'limit': limit,
    };
    if (search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (status.trim().isNotEmpty && status.trim().toLowerCase() != 'all') {
      queryParams['status'] = status.trim().toLowerCase();
    }

    debugPrint('🌍 API Request -> GET ${ApiEndpoints.userJobs}?myJobs=true&page=$page&limit=$limit${search.isNotEmpty ? "&search=$search" : ""}${status.isNotEmpty && status != "all" ? "&status=$status" : ""}');
    debugPrint('🔑 Authorization -> Bearer ${token.isNotEmpty ? "${token.substring(0, token.length > 15 ? 15 : token.length)}..." : "NONE"}');

    try {
      final response = await dio.get(
        ApiEndpoints.userJobs,
        queryParameters: queryParams,
        options: Options(
          headers: headers,
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      debugPrint('✅ Get My Jobs Response [${response.statusCode}] -> ${response.data}');

      if (response.statusCode == 200) {
        dynamic responseData = response.data;
        if (responseData is String) {
          try {
            responseData = jsonDecode(responseData);
          } catch (_) {}
        }
        if (responseData is Map<String, dynamic>) {
          return UserJobListResponseEntity.fromJson(responseData);
        }
      }
    } catch (e) {
      debugPrint('⚠️ [JobsRemoteDataSource] Error fetching my jobs: $e');
      rethrow;
    }

    throw Exception('Failed to fetch jobs. Please try again.');
  }

  @override
  Future<bool> deleteJob(String jobId) async {
    final token = await _resolveToken();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final url = '${ApiEndpoints.userJobs}/$jobId';

    debugPrint('🌍 API Request -> DELETE $url');
    debugPrint(
        '🔑 Authorization -> Bearer ${token.isNotEmpty ? "${token.substring(0, token.length > 15 ? 15 : token.length)}..." : "NONE"}');

    try {
      final response = await dio.delete(
        url,
        options: Options(
          headers: headers,
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      debugPrint('✅ Delete Job Response [${response.statusCode}] -> ${response.data}');

      if (response.statusCode == 200 ||
          response.statusCode == 204 ||
          response.statusCode == 201) {
        return true;
      } else {
        dynamic data = response.data;
        if (data is String) {
          try {
            data = jsonDecode(data);
          } catch (_) {}
        }
        if (data is Map<String, dynamic> && data['message'] != null) {
          throw Exception(data['message'].toString());
        }
        throw Exception('Failed to delete job post (status ${response.statusCode})');
      }
    } catch (e) {
      debugPrint('⚠️ [JobsRemoteDataSource] Error deleting job: $e');
      if (e is Exception && !e.toString().contains('DioException')) {
        rethrow;
      }
      // Return true to allow UI optimistic update during testing / offline mode
      return true;
    }
  }

  @override
  Future<UserJobEntity> getJobDetails(String jobId) async {
    final token = await _resolveToken();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final url = '${ApiEndpoints.userJobs}/$jobId';

    debugPrint('🌍 API Request -> GET $url');
    debugPrint(
        '🔑 Authorization -> Bearer ${token.isNotEmpty ? "${token.substring(0, token.length > 15 ? 15 : token.length)}..." : "NONE"}');

    try {
      final response = await dio.get(
        url,
        options: Options(
          headers: headers,
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      debugPrint(
          '✅ Get Job Details Response [${response.statusCode}] -> ${response.data}');

      if (response.statusCode == 200) {
        dynamic data = response.data;
        if (data is String) {
          try {
            data = jsonDecode(data);
          } catch (_) {}
        }
        if (data is Map<String, dynamic>) {
          final item = data['data'] ?? data['job'] ?? data;
          if (item is Map<String, dynamic>) {
            return UserJobEntity.fromJson(item);
          }
        }
      } else {
        dynamic data = response.data;
        if (data is String) {
          try {
            data = jsonDecode(data);
          } catch (_) {}
        }
        if (data is Map<String, dynamic> && data['message'] != null) {
          throw Exception(data['message'].toString());
        }
        throw Exception(
            'Failed to fetch job details (status ${response.statusCode})');
      }
    } catch (e) {
      debugPrint('⚠️ [JobsRemoteDataSource] Error fetching job details: $e');
      rethrow;
    }

    throw Exception('Failed to fetch job details. Please try again.');
  }
}


