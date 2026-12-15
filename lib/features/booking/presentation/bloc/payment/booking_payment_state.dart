import 'package:equatable/equatable.dart';

enum BookingPaymentStatus { initial, opening, success, failure }

class BookingPaymentState extends Equatable {
  final BookingPaymentStatus status;
  final String? bookingId;
  final String? paymentId;
  final String? orderId;
  final String? signature;
  final String? errorMessage;

  const BookingPaymentState({
    this.status = BookingPaymentStatus.initial,
    this.bookingId,
    this.paymentId,
    this.orderId,
    this.signature,
    this.errorMessage,
  });

  BookingPaymentState copyWith({
    BookingPaymentStatus? status,
    String? bookingId,
    String? paymentId,
    String? orderId,
    String? signature,
    String? errorMessage,
  }) {
    return BookingPaymentState(
      status: status ?? this.status,
      bookingId: bookingId ?? this.bookingId,
      paymentId: paymentId ?? this.paymentId,
      orderId: orderId ?? this.orderId,
      signature: signature ?? this.signature,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    bookingId,
    paymentId,
    orderId,
    signature,
    errorMessage,
  ];
}
