import 'package:equatable/equatable.dart';

abstract class BookingPaymentEvent extends Equatable {
  const BookingPaymentEvent();

  @override
  List<Object?> get props => [];
}

class StartRazorpayPaymentEvent extends BookingPaymentEvent {
  final String keyId;
  final double amountInInr;
  final String currency;
  final String bookingId;
  final String? orderId;
  final String description;
  final String? prefillContact;
  final String? prefillEmail;

  const StartRazorpayPaymentEvent({
    required this.keyId,
    required this.amountInInr,
    required this.currency,
    required this.bookingId,
    this.orderId,
    this.description = 'Driver Booking Payment',
    this.prefillContact,
    this.prefillEmail,
  });

  @override
  List<Object?> get props => [
    keyId,
    amountInInr,
    currency,
    bookingId,
    orderId,
    description,
    prefillContact,
    prefillEmail,
  ];
}

class RazorpayPaymentSucceededEvent extends BookingPaymentEvent {
  final String paymentId;
  final String? orderId;
  final String? signature;

  const RazorpayPaymentSucceededEvent({
    required this.paymentId,
    this.orderId,
    this.signature,
  });

  @override
  List<Object?> get props => [paymentId, orderId, signature];
}

class RazorpayPaymentFailedEvent extends BookingPaymentEvent {
  final String message;

  const RazorpayPaymentFailedEvent({required this.message});

  @override
  List<Object?> get props => [message];
}

class ResetBookingPaymentEvent extends BookingPaymentEvent {
  const ResetBookingPaymentEvent();
}
