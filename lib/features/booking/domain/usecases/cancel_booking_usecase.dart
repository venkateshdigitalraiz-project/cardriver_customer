import 'package:equatable/equatable.dart';
import '../repositories/booking_repository.dart';

class CancelBookingParams extends Equatable {
  final String bookingId;
  final String reason;

  const CancelBookingParams({
    required this.bookingId,
    this.reason = 'Change of plans',
  });

  @override
  List<Object?> get props => [bookingId, reason];
}

class CancelBookingUseCase {
  final BookingRepository repository;

  CancelBookingUseCase(this.repository);

  Future<void> call(CancelBookingParams params) async {
    await repository.cancelBooking(
      bookingId: params.bookingId,
      reason: params.reason,
    );
  }
}
