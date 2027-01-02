import 'dart:convert';
import 'dart:developer';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_logger.dart';
import '../../../../core/storage/app_auth_storage.dart';
import '../models/ticket_model.dart';

abstract class TicketsRemoteDataSource {
  Future<List<TicketModel>> getTickets({
    int page = 1,
    int limit = 10,
    String? status,
    String? search,
  });

  Future<TicketModel> createSupportTicket({
    required String category,
    required String subject,
    required String message,
    String? bookingId,
    required String priority,
  });

  Future<List<TicketMessageModel>> getTicketMessages({
    required String ticketId,
  });

  Future<TicketMessageModel> replyToTicket({
    required String ticketId,
    required String message,
  });
}

class TicketsRemoteDataSourceImpl implements TicketsRemoteDataSource {
  static const String _kCachedTicketsKey = 'customer_support_tickets_v1';
  final http.Client _client;

  TicketsRemoteDataSourceImpl({http.Client? client})
      : _client = client ?? LoggingHttpClient();

  Future<List<TicketModel>> _readCachedTickets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCachedTicketsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => TicketModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _saveCachedTickets(List<TicketModel> tickets) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kCachedTicketsKey,
        jsonEncode(tickets.map((t) => t.toJson()).toList()),
      );
    } catch (_) {}
  }

  @override
  Future<List<TicketModel>> getTickets({
    int page = 1,
    int limit = 10,
    String? status,
    String? search,
  }) async {
    final token = await AppAuthStorage.getOrCollectToken();
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (status != null && status.trim().isNotEmpty && status != 'All')
        'status': status.trim(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final uri = Uri.parse(
      ApiEndpoints.driverSupport,
    ).replace(queryParameters: queryParams);

    log('🚀 [TicketsRemoteDataSource] GET $uri');

    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      log(
        '📥 [TicketsRemoteDataSource] GET status=${response.statusCode} body=${response.body}',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        List<dynamic> rawList = [];
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          final data = map['data'];
          if (data is List) {
            rawList = data;
          } else if (data is Map && data['tickets'] is List) {
            rawList = data['tickets'] as List;
          } else if (map['tickets'] is List) {
            rawList = map['tickets'] as List;
          }
        } else if (decoded is List) {
          rawList = decoded;
        }

        final tickets = rawList
            .whereType<Map>()
            .map((e) => TicketModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (page == 1 &&
            (status == null || status == 'All' || status.isEmpty) &&
            (search == null || search.isEmpty)) {
          await _saveCachedTickets(tickets);
        }
        return tickets;
      }
    } catch (e) {
      log('⚠️ [TicketsRemoteDataSource] GET fallback to cache: $e');
    }

    if (page == 1) {
      return await _readCachedTickets();
    }
    return [];
  }

  @override
  Future<TicketModel> createSupportTicket({
    required String category,
    required String subject,
    required String message,
    String? bookingId,
    required String priority,
  }) async {
    final token = await AppAuthStorage.getOrCollectToken();
    final uri = Uri.parse(ApiEndpoints.driverSupport);
    final cleanBookingId = bookingId?.trim();

    final payload = <String, dynamic>{
      'category': category,
      'subject': subject,
      'message': message,
      if (cleanBookingId != null && cleanBookingId.isNotEmpty)
        'bookingId': cleanBookingId,
      'priority': priority,
    };

    log('🚀 [TicketsRemoteDataSource] POST $uri | body=$payload');

    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 20));

    log(
      '📥 [TicketsRemoteDataSource] POST status=${response.statusCode} body=${response.body}',
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      TicketModel created;
      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        final ticketJson = map['data'] is Map
            ? Map<String, dynamic>.from(map['data'] as Map)
            : (map['ticket'] is Map
                  ? Map<String, dynamic>.from(map['ticket'] as Map)
                  : {
                      ...payload,
                      '_id': map['_id'] ??
                          DateTime.now().millisecondsSinceEpoch.toString(),
                      'status': map['status'] ?? 'Open',
                      'createdAt': DateTime.now().toIso8601String(),
                    });
        created = TicketModel.fromJson(ticketJson);
      } else {
        created = TicketModel.fromJson({
          ...payload,
          '_id': DateTime.now().millisecondsSinceEpoch.toString(),
          'status': 'Open',
          'createdAt': DateTime.now().toIso8601String(),
        });
      }

      final cached = await _readCachedTickets();
      await _saveCachedTickets([created, ...cached]);
      return created;
    }

    String msg = 'Failed to submit ticket (${response.statusCode})';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['message'] != null) {
        msg = decoded['message'].toString();
      }
    } catch (_) {}
    throw Exception(msg);
  }

  @override
  Future<List<TicketMessageModel>> getTicketMessages({
    required String ticketId,
  }) async {
    final token = await AppAuthStorage.getOrCollectToken();
    final uri = Uri.parse(
      ApiEndpoints.userSupportMessages,
    ).replace(queryParameters: {'ticketId': ticketId});
    log('🚀 [TicketsRemoteDataSource] GET $uri');

    final response = await _client
        .get(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 15));

    log(
      '📥 [TicketsRemoteDataSource] GET MESSAGES status=${response.statusCode} body=${response.body}',
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      List<dynamic> rawList = [];
      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        final data = map['data'];
        if (data is List) {
          rawList = data;
        } else if (data is Map && data['messages'] is List) {
          rawList = data['messages'] as List;
        } else if (map['messages'] is List) {
          rawList = map['messages'] as List;
        }
      } else if (decoded is List) {
        rawList = decoded;
      }

      return rawList
          .whereType<Map>()
          .map(
            (e) => TicketMessageModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    }

    if (response.statusCode == 404) {
      final cached = await _readCachedTickets();
      for (final t in cached) {
        if (t.id == ticketId || t.ticketNumber == ticketId) {
          return t.replies
              .map(
                (r) => TicketMessageModel(
                  id: r.id,
                  ticketId: r.ticketId,
                  ticketMongoId: r.ticketMongoId,
                  senderRole: r.senderRole,
                  senderName: r.senderName,
                  message: r.message,
                  createdAt: r.createdAt,
                ),
              )
              .toList();
        }
      }
      return [];
    }

    String msg = 'Failed to load messages (${response.statusCode})';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['message'] != null) {
        msg = decoded['message'].toString();
      }
    } catch (_) {}
    throw Exception(msg);
  }

  @override
  Future<TicketMessageModel> replyToTicket({
    required String ticketId,
    required String message,
  }) async {
    final token = await AppAuthStorage.getOrCollectToken();
    final uri = Uri.parse(ApiEndpoints.userSupportMessages);
    final payload = {'ticketId': ticketId, 'text': message};
    log('🚀 [TicketsRemoteDataSource] POST $uri | body=$payload');

    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 15));

    log(
      '📥 [TicketsRemoteDataSource] POST MESSAGE status=${response.statusCode} body=${response.body}',
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        final data = map['data'];
        if (data is Map) {
          final dataMap = Map<String, dynamic>.from(data);
          final inner = dataMap['message'] is Map
              ? Map<String, dynamic>.from(dataMap['message'] as Map)
              : dataMap;
          return TicketMessageModel.fromJson({
            'sender': 'customer',
            'ticketId': ticketId,
            ...inner,
            if (inner['text'] == null && inner['message'] == null)
              'text': message,
          });
        }
      }
      return TicketMessageModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        ticketId: ticketId,
        senderRole: 'customer',
        senderName: 'You',
        message: message,
        createdAt: DateTime.now(),
      );
    }

    String msg = 'Failed to send message (${response.statusCode})';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['message'] != null) {
        msg = decoded['message'].toString();
      }
    } catch (_) {}
    throw Exception(msg);
  }
}
