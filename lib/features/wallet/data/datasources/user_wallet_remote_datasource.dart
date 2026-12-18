import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_logger.dart';
import '../../../../core/storage/app_auth_storage.dart';
import '../models/user_wallet_model.dart';

abstract class UserWalletRemoteDataSource {
  Future<UserWalletModel> getUserWallet({int page = 1, int limit = 10});
}

class UserWalletRemoteDataSourceImpl implements UserWalletRemoteDataSource {
  final Dio? dio;

  UserWalletRemoteDataSourceImpl({this.dio});

  @override
  Future<UserWalletModel> getUserWallet({int page = 1, int limit = 10}) async {
    final client = dio ?? createLoggedDio();
    final cookie = await AppAuthStorage.getOrCollectCookie();
    final token = cookie.contains('user_token=')
        ? cookie.split('user_token=').last.split(';').first
        : cookie;

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (cookie.isNotEmpty) 'Cookie': cookie,
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    debugPrint(
      '🚀 [UserWalletRemoteDataSource] GET ${ApiEndpoints.userWallet}?page=$page&limit=$limit',
    );

    final response = await client.get(
      ApiEndpoints.userWallet,
      queryParameters: {'page': page, 'limit': limit},
      options: Options(
        headers: headers,
        sendTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );

    if (response.statusCode == 200 && response.data != null) {
      dynamic data = response.data;
      if (data is String) {
        data = jsonDecode(data);
      }
      if (data is Map) {
        return UserWalletModel.fromJson(Map<String, dynamic>.from(data));
      }
    }

    throw Exception(
      'Unable to fetch wallet details (status: ${response.statusCode})',
    );
  }
}
