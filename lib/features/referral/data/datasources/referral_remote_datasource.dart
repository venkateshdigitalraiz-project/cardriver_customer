import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/storage/app_auth_storage.dart';
import '../models/referral_model.dart';

abstract class ReferralRemoteDataSource {
  Future<ReferralModel> getReferralInfo();
}

class ReferralRemoteDataSourceImpl implements ReferralRemoteDataSource {
  final Dio dio;

  ReferralRemoteDataSourceImpl({required this.dio});

  Future<Map<String, String>> _resolveAuthHeaders() async {
    final token = await AppAuthStorage.getOrCollectToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Cookie': 'user_token=$token',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  @override
  Future<ReferralModel> getReferralInfo() async {
    final headers = await _resolveAuthHeaders();
    String custId = '';
    int? profileReferralCount;
    double? profileReferralEarnings;
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataStr = prefs.getString('user_data');
      if (userDataStr != null && userDataStr.isNotEmpty) {
        final map = jsonDecode(userDataStr);
        if (map is Map) {
          custId = map['custId']?.toString().trim() ?? '';
          final rawCount = map['referralCount'];
          if (rawCount is num) {
            profileReferralCount = rawCount.toInt();
          } else if (rawCount != null) {
            profileReferralCount = int.tryParse(rawCount.toString());
          }
          final rawEarnings = map['referralEarnings'];
          if (rawEarnings is num) {
            profileReferralEarnings = rawEarnings.toDouble();
          } else if (rawEarnings != null) {
            profileReferralEarnings = double.tryParse(rawEarnings.toString());
          }
        }
      }
    } catch (_) {}

    // Fetch latest custId, referralCount, referralEarnings from /api/user/profile
    try {
      debugPrint('👤 [ReferralRemoteDataSource] GET ${ApiEndpoints.profile}');
      final profileResponse = await dio.get(
        ApiEndpoints.profile,
        options: Options(headers: headers),
      );
      if (profileResponse.statusCode == 200 && profileResponse.data != null) {
        final raw = profileResponse.data;
        final decoded = raw is String ? jsonDecode(raw) : raw;
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          final dataMap = map['data'] is Map
              ? Map<String, dynamic>.from(map['data'] as Map)
              : map;
          final userMap = dataMap['user'] is Map
              ? Map<String, dynamic>.from(dataMap['user'] as Map)
              : dataMap;
          final fetchedCustId =
              (userMap['custId'] ?? dataMap['custId'] ?? map['custId'])
                  ?.toString()
                  .trim() ??
              '';
          if (fetchedCustId.isNotEmpty) {
            custId = fetchedCustId;
          }
          final rawCount =
              userMap['referralCount'] ??
              dataMap['referralCount'] ??
              map['referralCount'];
          if (rawCount is num) {
            profileReferralCount = rawCount.toInt();
          } else if (rawCount != null) {
            profileReferralCount = int.tryParse(rawCount.toString());
          }
          final rawEarnings =
              userMap['referralEarnings'] ??
              dataMap['referralEarnings'] ??
              map['referralEarnings'];
          if (rawEarnings is num) {
            profileReferralEarnings = rawEarnings.toDouble();
          } else if (rawEarnings != null) {
            profileReferralEarnings = double.tryParse(rawEarnings.toString());
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ [ReferralRemoteDataSource] Profile fetch notice: $e');
    }

    final fallbackCode = custId;

    try {
      final endpoint = '${ApiEndpoints.baseUrl}/user/referral';
      debugPrint('🎁 [ReferralRemoteDataSource] GET $endpoint');

      final response = await dio.get(
        endpoint,
        options: Options(headers: headers),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data is Map<String, dynamic>
            ? (response.data['data'] is Map<String, dynamic>
                ? response.data['data'] as Map<String, dynamic>
                : response.data as Map<String, dynamic>)
            : null;

        if (data != null) {
          final model = ReferralModel.fromJson(data, defaultCode: fallbackCode);
          return ReferralModel(
            referralCode: custId.isNotEmpty ? custId : model.referralCode,
            shareLink: model.shareLink,
            rewardPerReferral: model.rewardPerReferral,
            totalReferrals: profileReferralCount ?? model.totalReferrals,
            totalEarned: profileReferralEarnings ?? model.totalEarned,
            currency: model.currency,
            howItWorks: model.howItWorks,
          );
        }
      }
    } catch (e) {
      debugPrint('⚠️ [ReferralRemoteDataSource] API notice: $e');
    }

    return ReferralModel(
      referralCode: fallbackCode,
      shareLink: ApiEndpoints.referralShareLink(fallbackCode),
      rewardPerReferral: 100.0,
      totalReferrals: profileReferralCount ?? 0,
      totalEarned: profileReferralEarnings ?? 0.0,
      currency: '₹',
    );
  }
}

