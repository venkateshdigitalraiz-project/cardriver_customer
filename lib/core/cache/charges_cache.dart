import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../features/booking/domain/entities/charges_entity.dart';

/// Singleton in-memory cache for GET /api/common/charges in cardriver_customer (Customer App).
/// Provides fast, synchronous access to charges across all BLoCs (BookingFlowBloc, PostJobBloc),
/// UseCases, and screens, eliminating repeated network requests, and notifies listeners on live updates.
class ChargesCache {
  ChargesCache._internal();

  static final ChargesCache _instance = ChargesCache._internal();

  static ChargesCache get instance => _instance;

  ChargesEntity? _charges;
  Future<ChargesEntity>? inFlight;

  final ValueNotifier<ChargesEntity?> notifier = ValueNotifier<ChargesEntity?>(
    null,
  );

  final StreamController<ChargesEntity> _chargesChangedController =
      StreamController<ChargesEntity>.broadcast();

  Stream<ChargesEntity> get onChargesChanged =>
      _chargesChangedController.stream;

  /// Returns true if valid cached charges exist.
  bool get hasData => _charges != null;

  /// Returns the cached charges entity, or null if not yet loaded.
  ChargesEntity? get charges => _charges;

  /// Stores charges in memory and notifies active listeners.
  void setCharges(ChargesEntity data) {
    _charges = data;
    notifier.value = data;
    if (!_chargesChangedController.isClosed) {
      _chargesChangedController.add(data);
    }
  }

  /// Clears in-memory cache (e.g. on logout or refresh).
  void clear() {
    _charges = null;
    inFlight = null;
    notifier.value = null;
  }
}

