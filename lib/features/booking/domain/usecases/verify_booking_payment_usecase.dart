import 'package:equatable/equatable.dart';
import '../repositories/booking_repository.dart';

class VerifyBookingPaymentParams extends Equatable {
  final String bookingId;
  final String razorpayOrderId;
  final String razorpayPaymentId;
  final String razorpaySignature;

  const VerifyBookingPaymentParams({
    required this.bookingId,
    required this.razorpayOrderId,
    required this.razorpayPaymentId,
    required this.razorpaySignature,
  });

  @override
  List<Object?> get props => [
    bookingId,
    razorpayOrderId,
    razorpayPaymentId,
    razorpaySignature,
  ];
}

class VerifyBookingPaymentUseCase {
  final BookingRepository repository;

  VerifyBookingPaymentUseCase(this.repository);

  Future<Map<String, dynamic>> call(VerifyBookingPaymentParams params) async {
    return await repository.verifyBookingPayment(
      bookingId: params.bookingId,
      razorpayOrderId: params.razorpayOrderId,
      razorpayPaymentId: params.razorpayPaymentId,
      razorpaySignature: params.razorpaySignature,
    );
  }
}
