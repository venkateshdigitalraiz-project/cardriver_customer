import 'dart:async';
import 'package:cardriver_customer/core/services/socket_service.dart';
import 'package:cardriver_customer/features/booking/domain/usecases/cancel_booking_usecase.dart';
import 'package:cardriver_customer/features/booking/domain/usecases/get_booking_detail_usecase.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'driver_search_event.dart';
import 'driver_search_state.dart';

class DriverSearchBloc extends Bloc<DriverSearchEvent, DriverSearchState> {
  static const int searchDurationSeconds = 120;

  final CancelBookingUseCase cancelBookingUseCase;
  final GetBookingDetailUseCase? getBookingDetailUseCase;
  final CustomerSocketService _socketService;

  Timer? _countdownTimer;
  Timer? _pollTimer;
  StreamSubscription<BookingStatusUpdatedSocketData>? _statusSub;
  String _bookingId = '';
  String _mongoId = '';

  DriverSearchBloc({
    required this.cancelBookingUseCase,
    this.getBookingDetailUseCase,
    CustomerSocketService? socketService,
  }) : _socketService = socketService ?? CustomerSocketService(),
       super(const DriverSearchState()) {
    on<StartDriverSearchEvent>(_onStart);
    on<DriverSearchTickEvent>(_onTick);
    on<DriverSearchStatusUpdatedEvent>(_onStatusUpdated);
    on<RetryDriverSearchEvent>(_onRetry);
    on<CancelDriverSearchBookingEvent>(_onCancelBooking);
  }

  bool _matchesBooking(String? incomingId) {
    if (incomingId == null || incomingId.trim().isEmpty) return false;
    final id = incomingId.trim();
    return id == _bookingId || (_mongoId.isNotEmpty && id == _mongoId);
  }

  bool _isDriverAssignedStatus(String status) {
    final s = status.toLowerCase().trim();
    return s == 'driver_assigned' ||
        s == 'assigned' ||
        s == 'accepted' ||
        s == 'confirmed' ||
        s == 'reached' ||
        s == 'driver_arrived' ||
        s == 'arrived' ||
        s == 'trip_started' ||
        s == 'started' ||
        s == 'in_progress';
  }

  void _startTimersAndListeners() {
    _stopTimersAndListeners();

    _statusSub = _socketService.onBookingStatusUpdated.listen((data) {
      if (isClosed) return;
      if (data.bookingId.isNotEmpty && !_matchesBooking(data.bookingId)) {
        return;
      }
      add(
        DriverSearchStatusUpdatedEvent(
          status: data.bookingStatus,
          bookingId: data.bookingId,
        ),
      );
    });

    int remaining = searchDurationSeconds;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (isClosed) {
        timer.cancel();
        return;
      }
      remaining--;
      add(DriverSearchTickEvent(remaining.clamp(0, searchDurationSeconds)));
      if (remaining <= 0) {
        timer.cancel();
      }
    });

    // Fallback poll every 12 seconds in case a socket event was missed
    final detailId = _mongoId.isNotEmpty ? _mongoId : _bookingId;
    if (getBookingDetailUseCase != null && detailId.isNotEmpty) {
      _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) async {
        if (isClosed || state.status != DriverSearchStatus.searching) return;
        try {
          final detail = await getBookingDetailUseCase!(detailId);
          if (!isClosed && _isDriverAssignedStatus(detail.bookingStatus)) {
            add(
              DriverSearchStatusUpdatedEvent(
                status: detail.bookingStatus,
                bookingId: detail.bookingId,
              ),
            );
          }
        } catch (_) {}
      });
    }
  }

  void _stopTimersAndListeners() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    _statusSub?.cancel();
    _statusSub = null;
  }

  void _onStart(StartDriverSearchEvent event, Emitter<DriverSearchState> emit) {
    _bookingId = event.bookingId.trim();
    _mongoId = event.mongoId.trim();

    emit(
      state.copyWith(
        status: DriverSearchStatus.searching,
        remainingSeconds: searchDurationSeconds,
        totalSeconds: searchDurationSeconds,
        bookingId: _bookingId,
        mongoId: _mongoId,
        clearError: true,
      ),
    );
    _startTimersAndListeners();
  }

  void _onTick(DriverSearchTickEvent event, Emitter<DriverSearchState> emit) {
    if (state.status != DriverSearchStatus.searching) return;
    if (event.remainingSeconds <= 0) {
      _stopTimersAndListeners();
      emit(
        state.copyWith(
          status: DriverSearchStatus.timedOut,
          remainingSeconds: 0,
        ),
      );
    } else {
      emit(state.copyWith(remainingSeconds: event.remainingSeconds));
    }
  }

  void _onStatusUpdated(
    DriverSearchStatusUpdatedEvent event,
    Emitter<DriverSearchState> emit,
  ) {
    if (_isDriverAssignedStatus(event.status)) {
      _stopTimersAndListeners();
      emit(state.copyWith(status: DriverSearchStatus.driverFound));
    }
  }

  void _onRetry(RetryDriverSearchEvent event, Emitter<DriverSearchState> emit) {
    emit(
      state.copyWith(
        status: DriverSearchStatus.searching,
        remainingSeconds: searchDurationSeconds,
        totalSeconds: searchDurationSeconds,
        clearError: true,
      ),
    );
    _startTimersAndListeners();
  }

  Future<void> _onCancelBooking(
    CancelDriverSearchBookingEvent event,
    Emitter<DriverSearchState> emit,
  ) async {
    final targetId = _mongoId.isNotEmpty ? _mongoId : _bookingId;
    if (targetId.isEmpty) {
      _stopTimersAndListeners();
      emit(
        state.copyWith(
          status: DriverSearchStatus.error,
          errorMessage: 'Booking ID missing. Unable to cancel.',
        ),
      );
      return;
    }

    _stopTimersAndListeners();
    emit(
      state.copyWith(status: DriverSearchStatus.cancelling, clearError: true),
    );

    try {
      await cancelBookingUseCase(
        CancelBookingParams(bookingId: targetId, reason: event.reason),
      );
      emit(state.copyWith(status: DriverSearchStatus.cancelled));
    } catch (e) {
      emit(
        state.copyWith(
          status: DriverSearchStatus.timedOut,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _stopTimersAndListeners();
    return super.close();
  }
}
