import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../network/api_endpoints.dart';
import '../storage/app_auth_storage.dart';

class TripCompletedSocketData extends Equatable {
  final String bookingId;
  final String message;
  final double? totalAmount;
  final double? actualDistance;
  final String? tripStartedAt;
  final String? tripCompletedAt;
  final String? driverId;
  final String? driverName;

  const TripCompletedSocketData({
    required this.bookingId,
    this.message = '',
    this.totalAmount,
    this.actualDistance,
    this.tripStartedAt,
    this.tripCompletedAt,
    this.driverId,
    this.driverName,
  });

  factory TripCompletedSocketData.fromSocketPayload(dynamic raw) {
    Map<String, dynamic> root = {};
    if (raw is Map) {
      root = Map<String, dynamic>.from(raw);
    }
    final data = root['data'] is Map
        ? Map<String, dynamic>.from(root['data'] as Map)
        : (root['booking'] is Map
              ? Map<String, dynamic>.from(root['booking'] as Map)
              : root);

    final driverObj = data['driver'] is Map
        ? Map<String, dynamic>.from(data['driver'] as Map)
        : (data['driverDetails'] is Map
              ? Map<String, dynamic>.from(data['driverDetails'] as Map)
              : null);

    double? parseNum(dynamic val) {
      if (val is num) return val.toDouble();
      if (val is String) return double.tryParse(val);
      return null;
    }

    return TripCompletedSocketData(
      bookingId:
          data['bookingId']?.toString() ??
          data['_id']?.toString() ??
          root['bookingId']?.toString() ??
          '',
      message:
          root['message']?.toString() ??
          data['message']?.toString() ??
          'Trip Completed Successfully!',
      totalAmount: parseNum(
        data['totalAmount'] ?? root['totalAmount'] ?? data['fare'],
      ),
      actualDistance: parseNum(
        data['actualDistance'] ?? root['actualDistance'] ?? data['distanceKm'],
      ),
      tripStartedAt:
          data['tripStartedAt']?.toString() ??
          root['tripStartedAt']?.toString(),
      tripCompletedAt:
          data['tripCompletedAt']?.toString() ??
          root['tripCompletedAt']?.toString(),
      driverId:
          data['driverId']?.toString() ??
          driverObj?['_id']?.toString() ??
          driverObj?['id']?.toString(),
      driverName:
          data['driverName']?.toString() ??
          driverObj?['name']?.toString() ??
          driverObj?['firstName']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
    bookingId,
    message,
    totalAmount,
    actualDistance,
    tripStartedAt,
    tripCompletedAt,
    driverId,
    driverName,
  ];
}

class BookingStatusUpdatedSocketData extends Equatable {
  final String bookingId;
  final String bookingStatus;
  final String? tripStartedAt;
  final double? totalAmount;

  const BookingStatusUpdatedSocketData({
    required this.bookingId,
    required this.bookingStatus,
    this.tripStartedAt,
    this.totalAmount,
  });

  factory BookingStatusUpdatedSocketData.fromSocketPayload(dynamic raw) {
    Map<String, dynamic> root = {};
    if (raw is Map) {
      root = Map<String, dynamic>.from(raw);
    }
    final data = root['data'] is Map
        ? Map<String, dynamic>.from(root['data'] as Map)
        : (root['booking'] is Map
              ? Map<String, dynamic>.from(root['booking'] as Map)
              : root);

    double? parseNum(dynamic val) {
      if (val is num) return val.toDouble();
      if (val is String) return double.tryParse(val);
      return null;
    }

    return BookingStatusUpdatedSocketData(
      bookingId:
          data['bookingId']?.toString() ??
          data['_id']?.toString() ??
          root['bookingId']?.toString() ??
          '',
      bookingStatus:
          (data['bookingStatus'] ??
                  data['status'] ??
                  root['bookingStatus'] ??
                  root['status'] ??
                  '')
              .toString(),
      tripStartedAt:
          data['tripStartedAt']?.toString() ??
          root['tripStartedAt']?.toString(),
      totalAmount: parseNum(
        data['totalAmount'] ?? root['totalAmount'] ?? data['fare'],
      ),
    );
  }

  @override
  List<Object?> get props => [
    bookingId,
    bookingStatus,
    tripStartedAt,
    totalAmount,
  ];
}

class CustomerSocketService {
  CustomerSocketService._internal();
  static final CustomerSocketService _instance =
      CustomerSocketService._internal();
  factory CustomerSocketService() => _instance;

  io.Socket? _socket;
  bool _isConnecting = false;
  String? _lastConnectedToken;

  final StreamController<TripCompletedSocketData> _tripCompletedController =
      StreamController<TripCompletedSocketData>.broadcast();

  final StreamController<BookingStatusUpdatedSocketData>
      _bookingStatusUpdatedController =
      StreamController<BookingStatusUpdatedSocketData>.broadcast();

  final StreamController<dynamic> _supportNewMessageController =
      StreamController<dynamic>.broadcast();

  Stream<TripCompletedSocketData> get onTripCompleted =>
      _tripCompletedController.stream;

  Stream<BookingStatusUpdatedSocketData> get onBookingStatusUpdated =>
      _bookingStatusUpdatedController.stream;

  Stream<dynamic> get onSupportNewMessage =>
      _supportNewMessageController.stream;

  bool get isConnected => _socket?.connected ?? false;

  Future<void> connect() async {
    final token = await AppAuthStorage.getOrCollectToken();
    if (token.isEmpty) {
      debugPrint(
        '🔌 [CustomerSocketService] No auth token yet — skipping socket connect.',
      );
      return;
    }
    connectWithToken(token);
  }

  String _sanitizeToken(String raw) {
    var t = raw.trim();
    if (t.contains('user_token=')) {
      t = t.split('user_token=').last.split(';').first.trim();
    } else if (t.contains(';')) {
      t = t.split(';').first.trim();
    }
    if (t.startsWith('Bearer ')) {
      t = t.substring(7).trim();
    }
    if ((t.startsWith('"') && t.endsWith('"')) ||
        (t.startsWith("'") && t.endsWith("'"))) {
      t = t.substring(1, t.length - 1).trim();
    }
    return t;
  }

  void connectWithToken(String token) {
    final cleanToken = _sanitizeToken(token);
    if (cleanToken.isEmpty) {
      debugPrint('⚠️ [CustomerSocketService] Empty token — skipping connect.');
      return;
    }

    if (_socket != null &&
        _socket!.connected &&
        _lastConnectedToken == cleanToken) {
      debugPrint(
        '⚡ [CustomerSocketService] Already connected (id=${_socket?.id})',
      );
      return;
    }
    if (_isConnecting) {
      debugPrint('⏳ [CustomerSocketService] Connection already in progress...');
      return;
    }

    _isConnecting = true;
    _lastConnectedToken = cleanToken;

    try {
      _socket?.dispose();
      _socket = null;

      final url = ApiEndpoints.serverBaseUrl;
      debugPrint('🔌 [CustomerSocketService] Connecting to $url...');

      final socket = io.io(
        url,
        io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .disableAutoConnect()
            .enableForceNew()
            .enableReconnection()
            .setReconnectionDelay(1000)
            .setReconnectionDelayMax(5000)
            .setReconnectionAttempts(999999)
            .setAuth({'token': cleanToken})
            .setQuery({'token': cleanToken})
            .setExtraHeaders({
              'Authorization': 'Bearer $cleanToken',
            })
            .build(),
      );

      socket.onConnect((_) {
        _isConnecting = false;
        debugPrint('✅ [CustomerSocketService] Connected (id=${socket.id})');
        try {
          socket.emit('user:online', {'token': cleanToken});
          socket.emit('join_user', {'token': cleanToken});
          socket.emit('register', {'role': 'customer', 'token': cleanToken});
        } catch (_) {}
      });

      socket.onAny((event, data) {
        debugPrint(
          '📡 [CustomerSocketService] Incoming event "$event": $data',
        );
      });

      socket.onConnectError((err) {
        _isConnecting = false;
        debugPrint('⚠️ [CustomerSocketService] Connect error: $err');
      });

      socket.onError((err) {
        debugPrint('❗ [CustomerSocketService] Socket error: $err');
      });

      socket.onReconnect((attempt) {
        debugPrint('🔄 [CustomerSocketService] Reconnected (attempt $attempt)');
      });

      socket.onReconnectAttempt((attempt) {
        debugPrint('🔁 [CustomerSocketService] Reconnect attempt #$attempt');
      });

      socket.onReconnectError((err) {
        debugPrint('❗ [CustomerSocketService] Reconnect error: $err');
      });

      socket.onDisconnect((reason) {
        _isConnecting = false;
        debugPrint('🔌 [CustomerSocketService] Disconnected: $reason');
      });

      for (final eventName in const [
        'trip_completed',
        'trip:completed',
        'booking:trip_completed',
      ]) {
        socket.on(eventName, (payload) {
          debugPrint(
            '🏁 [CustomerSocketService] Received "$eventName": $payload',
          );
          final parsed = TripCompletedSocketData.fromSocketPayload(payload);
          if (!_tripCompletedController.isClosed) {
            _tripCompletedController.add(parsed);
          }
        });
      }

      for (final statusEvent in const [
        'booking:status_updated',
        'ride:status_updated',
      ]) {
        socket.on(statusEvent, (payload) {
          debugPrint(
            '🔄 [CustomerSocketService] Received "$statusEvent": $payload',
          );
          final statusData = BookingStatusUpdatedSocketData.fromSocketPayload(
            payload,
          );
          if ((statusData.bookingId.isNotEmpty ||
                  statusData.bookingStatus.isNotEmpty) &&
              !_bookingStatusUpdatedController.isClosed) {
            _bookingStatusUpdatedController.add(statusData);
          }

          final status = statusData.bookingStatus.toLowerCase();
          if (status == 'trip_completed' || status == 'completed') {
            debugPrint(
              '🏁 [CustomerSocketService] Completed via "$statusEvent": $payload',
            );
            final parsed = TripCompletedSocketData.fromSocketPayload(payload);
            if (!_tripCompletedController.isClosed) {
              _tripCompletedController.add(parsed);
            }
          }
        });
      }

      socket.on('support:new_message', (data) {
        debugPrint('💬 [CustomerSocketService] Event "support:new_message": $data');
        if (!_supportNewMessageController.isClosed) {
          _supportNewMessageController.add(data);
        }
      });

      socket.connect();
      _socket = socket;
    } catch (e) {
      _isConnecting = false;
      debugPrint('❌ [CustomerSocketService] Init error: $e');
    }
  }

  void disconnectFully() => disconnect();

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _isConnecting = false;
  }
}
