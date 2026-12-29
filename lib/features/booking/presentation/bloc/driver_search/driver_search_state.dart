import 'package:equatable/equatable.dart';

enum DriverSearchStatus {
  searching,
  driverFound,
  timedOut,
  cancelling,
  cancelled,
  error,
}

class DriverSearchState extends Equatable {
  final DriverSearchStatus status;
  final int remainingSeconds;
  final int totalSeconds;
  final String bookingId;
  final String mongoId;
  final String? errorMessage;

  const DriverSearchState({
    this.status = DriverSearchStatus.searching,
    this.remainingSeconds = 120,
    this.totalSeconds = 120,
    this.bookingId = '',
    this.mongoId = '',
    this.errorMessage,
  });

  double get progress =>
      totalSeconds > 0 ? remainingSeconds / totalSeconds : 0.0;

  String get formattedRemainingTime {
    final mins = (remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (remainingSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  DriverSearchState copyWith({
    DriverSearchStatus? status,
    int? remainingSeconds,
    int? totalSeconds,
    String? bookingId,
    String? mongoId,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DriverSearchState(
      status: status ?? this.status,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      bookingId: bookingId ?? this.bookingId,
      mongoId: mongoId ?? this.mongoId,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    remainingSeconds,
    totalSeconds,
    bookingId,
    mongoId,
    errorMessage,
  ];
}
