import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'booking_payment_event.dart';
import 'booking_payment_state.dart';

class BookingPaymentBloc
    extends Bloc<BookingPaymentEvent, BookingPaymentState> {
  final Razorpay _razorpay = Razorpay();

  BookingPaymentBloc() : super(const BookingPaymentState()) {
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);

    on<StartRazorpayPaymentEvent>(_onStartRazorpayPayment);
    on<RazorpayPaymentSucceededEvent>(_onPaymentSucceeded);
    on<RazorpayPaymentFailedEvent>(_onPaymentFailed);
    on<ResetBookingPaymentEvent>(_onReset);
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    if (isClosed) return;
    add(
      RazorpayPaymentSucceededEvent(
        paymentId: response.paymentId ?? '',
        orderId: response.orderId,
        signature: response.signature,
      ),
    );
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    if (isClosed) return;
    final msg = (response.message ?? '').trim().isNotEmpty
        ? response.message!.trim()
        : 'Payment cancelled or failed';
    add(RazorpayPaymentFailedEvent(message: msg));
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    debugPrint('External wallet selected: ${response.walletName}');
  }

  void _onStartRazorpayPayment(
    StartRazorpayPaymentEvent event,
    Emitter<BookingPaymentState> emit,
  ) {
    final int amountInPaise = (event.amountInInr * 100).round();
    if (event.keyId.trim().isEmpty || amountInPaise <= 0) {
      emit(
        state.copyWith(
          status: BookingPaymentStatus.failure,
          bookingId: event.bookingId,
          errorMessage: 'Invalid Razorpay configuration or amount.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: BookingPaymentStatus.opening,
        bookingId: event.bookingId,
        errorMessage: null,
      ),
    );

    final options = <String, dynamic>{
      'key': event.keyId.trim(),
      'amount': amountInPaise,
      'currency': event.currency.isNotEmpty ? event.currency : 'INR',
      'name': 'Drivonix',
      'description': event.description,
      'retry': {'enabled': true, 'max_count': 1},
      'theme': {'color': '#FFB800'},
      if ((event.prefillContact ?? '').isNotEmpty ||
          (event.prefillEmail ?? '').isNotEmpty)
        'prefill': {
          if ((event.prefillContact ?? '').isNotEmpty)
            'contact': event.prefillContact,
          if ((event.prefillEmail ?? '').isNotEmpty)
            'email': event.prefillEmail,
        },
    };

    try {
      debugPrint(
        '💳 [BookingPaymentBloc] Opening Razorpay: key=${event.keyId.trim()}, amountInPaise=$amountInPaise, currency=${options['currency']}',
      );
      _razorpay.open(options);
    } catch (e) {
      debugPrint('❌ [BookingPaymentBloc] Razorpay open error: $e');
      emit(
        state.copyWith(
          status: BookingPaymentStatus.failure,
          errorMessage: 'Unable to open Razorpay checkout: $e',
        ),
      );
    }
  }

  void _onPaymentSucceeded(
    RazorpayPaymentSucceededEvent event,
    Emitter<BookingPaymentState> emit,
  ) {
    emit(
      state.copyWith(
        status: BookingPaymentStatus.success,
        paymentId: event.paymentId,
        orderId: event.orderId,
        signature: event.signature,
        errorMessage: null,
      ),
    );
  }

  void _onPaymentFailed(
    RazorpayPaymentFailedEvent event,
    Emitter<BookingPaymentState> emit,
  ) {
    emit(
      state.copyWith(
        status: BookingPaymentStatus.failure,
        errorMessage: event.message,
      ),
    );
  }

  void _onReset(
    ResetBookingPaymentEvent event,
    Emitter<BookingPaymentState> emit,
  ) {
    emit(const BookingPaymentState());
  }

  @override
  Future<void> close() {
    _razorpay.clear();
    return super.close();
  }
}
