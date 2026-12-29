import 'package:equatable/equatable.dart';

abstract class DriverSearchEvent extends Equatable {
  const DriverSearchEvent();

  @override
  List<Object?> get props => [];
}

class StartDriverSearchEvent extends DriverSearchEvent {
  final String bookingId;
  final String mongoId;

  const StartDriverSearchEvent({
    required this.bookingId,
    this.mongoId = '',
  });

  @override
  List<Object?> get props => [bookingId, mongoId];
}

class DriverSearchTickEvent extends DriverSearchEvent {
  final int remainingSeconds;

  const DriverSearchTickEvent(this.remainingSeconds);

  @override
  List<Object?> get props => [remainingSeconds];
}

class DriverSearchStatusUpdatedEvent extends DriverSearchEvent {
  final String status;
  final String? bookingId;

  const DriverSearchStatusUpdatedEvent({
    required this.status,
    this.bookingId,
  });

  @override
  List<Object?> get props => [status, bookingId];
}

class RetryDriverSearchEvent extends DriverSearchEvent {
  const RetryDriverSearchEvent();
}

class CancelDriverSearchBookingEvent extends DriverSearchEvent {
  final String reason;

  const CancelDriverSearchBookingEvent({
    this.reason = 'No driver accepted within 2 minutes',
  });

  @override
  List<Object?> get props => [reason];
}
