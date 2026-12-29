import 'package:equatable/equatable.dart';
import '../repositories/home_repository.dart';

class VerifyValetPaymentParams extends Equatable {
  final String bookingId;
  final String razorpayOrderId;
  final String razorpayPaymentId;
  final String razorpaySignature;

  const VerifyValetPaymentParams({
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

class VerifyValetPaymentUseCase {
  final HomeRepository repository;

  VerifyValetPaymentUseCase(this.repository);

  Future<Map<String, dynamic>> call(VerifyValetPaymentParams params) async {
    return await repository.verifyValetBookingPayment(
      bookingId: params.bookingId,
      razorpayOrderId: params.razorpayOrderId,
      razorpayPaymentId: params.razorpayPaymentId,
      razorpaySignature: params.razorpaySignature,
    );
  }
}
