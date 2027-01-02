import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'booking_payment_event.dart';
import 'booking_payment_state.dart';

class BookingPaymentBloc
    extends Bloc<BookingPaymentEvent, BookingPaymentState> {
  static String? _cachedLogoDataUri;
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
    final paymentId = (response.paymentId ?? '').trim();
    debugPrint(
      '✅ [BookingPaymentBloc] Razorpay Success -> '
      'paymentId=$paymentId, orderId=${response.orderId}, signature=${response.signature}',
    );
    if (paymentId.isEmpty) {
      add(
        const RazorpayPaymentFailedEvent(
          message: 'Payment verification failed: missing payment ID.',
        ),
      );
      return;
    }
    add(
      RazorpayPaymentSucceededEvent(
        paymentId: paymentId,
        orderId: response.orderId,
        signature: response.signature,
      ),
    );
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    if (isClosed) return;
    add(RazorpayPaymentFailedEvent(message: _formatRazorpayError(response)));
  }

  String _formatRazorpayError(PaymentFailureResponse response) {
    String raw = (response.message ?? '').trim();
    if (raw.startsWith('{') && raw.endsWith('}')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final err = decoded['error'];
          if (err is Map) {
            final desc = err['description']?.toString().trim();
            final reason = err['reason']?.toString().trim();
            if (desc != null && desc.isNotEmpty) {
              raw = desc;
            } else if (reason != null && reason.isNotEmpty) {
              raw = reason.replaceAll('_', ' ');
            }
          } else if (decoded['message'] != null) {
            final msg = decoded['message'].toString().trim();
            if (msg.isNotEmpty) raw = msg;
          }
        }
      } catch (_) {}
    }

    if (raw.isNotEmpty && raw.toLowerCase() != 'undefined') {
      return raw;
    }

    switch (response.code) {
      case Razorpay.PAYMENT_CANCELLED:
        return 'Payment was cancelled. You can try again anytime.';
      case Razorpay.NETWORK_ERROR:
        return 'Network error during payment. Please check your internet connection and try again.';
      case Razorpay.INVALID_OPTIONS:
        return 'Invalid payment configuration. Please contact support.';
      case Razorpay.TLS_ERROR:
        return 'Secure connection failed. Please update your device or try again.';
      case Razorpay.INCOMPATIBLE_PLUGIN:
        return 'Payment SDK error. Please update the app and try again.';
      default:
        return 'Payment failed. Please try again.';
    }
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    debugPrint('External wallet selected: ${response.walletName}');
  }

  Future<String?> _getAppLogoDataUri() async {
    if (_cachedLogoDataUri != null) return _cachedLogoDataUri;
    try {
      final byteData = await rootBundle.load('assets/images/logo.png');
      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      _cachedLogoDataUri = 'data:image/png;base64,${base64Encode(bytes)}';
      return _cachedLogoDataUri;
    } catch (_) {
      return null;
    }
  }

  Future<void> _onStartRazorpayPayment(
    StartRazorpayPaymentEvent event,
    Emitter<BookingPaymentState> emit,
  ) async {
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

    final logoDataUri = await _getAppLogoDataUri();

    final options = <String, dynamic>{
      'key': event.keyId.trim(),
      'amount': amountInPaise,
      'currency': event.currency.isNotEmpty ? event.currency : 'INR',
      'name': 'Drivonix',
      if (logoDataUri != null) 'image': logoDataUri,
      'description': event.description,
      if (event.orderId != null && event.orderId!.trim().isNotEmpty)
        'order_id': event.orderId!.trim(),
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
    try {
      _razorpay.clear();
    } catch (_) {}
    return super.close();
  }
}
