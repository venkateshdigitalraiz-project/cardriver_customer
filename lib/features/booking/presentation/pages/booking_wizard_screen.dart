import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/flow/booking_flow_bloc.dart';
import '../bloc/flow/booking_flow_event.dart';
import '../bloc/flow/booking_flow_state.dart';
import '../bloc/payment/booking_payment_bloc.dart';
import '../bloc/payment/booking_payment_event.dart';
import '../bloc/payment/booking_payment_state.dart';
import '../../domain/entities/booking_request_entity.dart';
import '../widgets/wizard_steps/step_location_vehicle.dart';
import '../widgets/booking_map_preview.dart';
import '../../domain/usecases/submit_booking_usecase.dart';
import '../../domain/usecases/get_charges_usecase.dart';
import '../../domain/usecases/calculate_fare_usecase.dart';
import '../../domain/usecases/cancel_booking_usecase.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/cache/charges_cache.dart';
import '../../../../core/router/app_router.dart';

class BookingWizardScreen extends StatefulWidget {
  final String initialTripType;

  const BookingWizardScreen({super.key, this.initialTripType = 'Local'});

  @override
  State<BookingWizardScreen> createState() => _BookingWizardScreenState();
}

class _BookingWizardScreenState extends State<BookingWizardScreen> {
  bool _isSubmitting = false;
  bool _awaitingOnlineBookingSubmit = false;
  String? _lastRazorpayPaymentId;
  String? _lastRazorpayOrderId;
  String? _lastRazorpaySignature;
  DateTime? _lastSubmitTime;
  String? _pendingBookingId;
  String? _pendingMongoId;
  String? _pendingRazorpayOrderId;
  BookingRequestEntity? _pendingBookingRequest;

  void _showVerifyPaymentRetryDialog(
    BuildContext context, {
    required String errorMessage,
    required String bookingId,
    required String orderId,
    required String paymentId,
    required String signature,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Payment Verification Failed',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Razorpay payment succeeded, but verifying it with the server failed:\n\n$errorMessage',
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            if (paymentId.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Payment ID: $paymentId',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              setState(() {
                _isSubmitting = true;
              });
              context.read<BookingFlowBloc>().add(
                VerifyBookingPaymentEvent(
                  bookingId: bookingId,
                  razorpayOrderId: orderId,
                  razorpayPaymentId: paymentId,
                  razorpaySignature: signature,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.black,
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry Verification'),
          ),
        ],
      ),
    );
  }

  void _showBookingFailedAfterPaymentDialog(
    BuildContext context, {
    required String errorMessage,
    required String paymentId,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Booking Confirmation Failed',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Razorpay payment succeeded, but confirming the booking failed:\n\n$errorMessage',
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            if (paymentId.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Payment ID: $paymentId',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              _awaitingOnlineBookingSubmit = false;
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              setState(() {
                _isSubmitting = true;
              });
              context.read<BookingFlowBloc>().add(SubmitBookingEvent());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.black,
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry Booking'),
          ),
        ],
      ),
    );
  }

  double _calculateDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const p = 0.017453292519943295;
    final a =
        0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lon2 - lon1) * p)) /
            2;
    return 12742 * math.asin(math.sqrt(a));
  }

  num _resolveDisplayFare(Map<String, dynamic>? responseData, int baseFare) {
    if (baseFare > 0) {
      return baseFare;
    }
    final candidates = <dynamic>[
      responseData?['baseAmount'],
      responseData?['price'],
      if (responseData?['data'] is Map) responseData!['data']['baseAmount'],
      if (responseData?['data'] is Map) responseData!['data']['price'],
      if (responseData?['booking'] is Map)
        responseData!['booking']['baseAmount'],
      if (responseData?['booking'] is Map) responseData!['booking']['price'],
    ];
    for (final candidate in candidates) {
      if (candidate is num && candidate > 0) {
        return candidate;
      }
      if (candidate != null) {
        final parsed = num.tryParse(candidate.toString());
        if (parsed != null && parsed > 0) {
          return parsed;
        }
      }
    }
    return baseFare;
  }

  double _computePayableAmount(BookingFlowState state) {
    final responseData = state.bookingResponse;
    final serverTotalCandidates = <dynamic>[
      responseData?['totalAmount'],
      if (responseData?['data'] is Map) responseData!['data']['totalAmount'],
      if (responseData?['data'] is Map &&
          responseData!['data']['booking'] is Map)
        responseData['data']['booking']['totalAmount'],
      if (responseData?['booking'] is Map)
        responseData!['booking']['totalAmount'],
    ];
    for (final candidate in serverTotalCandidates) {
      if (candidate is num && candidate > 0) {
        return candidate.toDouble();
      }
      if (candidate != null) {
        final parsed = num.tryParse(candidate.toString());
        if (parsed != null && parsed > 0) {
          return parsed.toDouble();
        }
      }
    }

    final baseFare = state.request.estimatedFare?.round() ?? 0;
    final num fareNum = _resolveDisplayFare(responseData, baseFare);

    final activeCharges = state.charges ?? ChargesCache.instance.charges;
    final taxConfig = activeCharges?.chargesLimits.taxConfig;
    final bool gstEnabled = taxConfig?.driverBookingGstEnabled ?? false;
    final double gstPct = gstEnabled
        ? (taxConfig?.driverBookingGstPercentage ?? 0.0)
        : 0.0;
    final double tax = gstEnabled ? fareNum * (gstPct / 100.0) : 0.0;
    final double mainPrice = fareNum + tax;

    final bool isOneWay = !state.request.tripType.toLowerCase().contains(
      'round',
    );
    final outstationCharge = isOneWay
        ? activeCharges?.outstation.oneWay
        : activeCharges?.outstation.roundTrip;
    final double rawDiscountPct = outstationCharge?.discountPercentage ?? 0.0;
    final bool showOutstationDiscount =
        state.request.isOutstation &&
        state.request.durationHours > 1 &&
        rawDiscountPct > 0;
    final double discountAmount = showOutstationDiscount
        ? (mainPrice * (rawDiscountPct / 100.0)).clamp(0.0, mainPrice)
        : 0.0;

    return (mainPrice - discountAmount).clamp(0.0, mainPrice);
  }

  @override
  Widget build(BuildContext context) {
    final bool isOutstation = widget.initialTripType.toLowerCase().contains(
      'outstation',
    );
    final String journeyType =
        widget.initialTripType.toLowerCase().contains('round')
        ? 'Round Trip'
        : 'One Way';

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) =>
              BookingFlowBloc(
                  submitBookingUseCase: context.read<SubmitBookingUseCase>(),
                  getChargesUseCase: context.read<GetChargesUseCase>(),
                  calculateFareUseCase: context.read<CalculateFareUseCase>(),
                )
                ..add(
                  UpdateTripTypeEvent(
                    isOutstation: isOutstation,
                    tripType: journeyType,
                  ),
                )
                ..add(const FetchChargesEvent(forceRefresh: true)),
        ),
        BlocProvider(create: (_) => BookingPaymentBloc()),
      ],
      child: BlocListener<BookingPaymentBloc, BookingPaymentState>(
        listenWhen: (previous, current) => previous.status != current.status,
        listener: (context, paymentState) {
          if (paymentState.status == BookingPaymentStatus.success) {
            final paymentId = paymentState.paymentId ?? '';
            final orderId =
                (paymentState.orderId?.trim().isNotEmpty ?? false)
                ? paymentState.orderId!.trim()
                : (_pendingRazorpayOrderId ?? '');
            final signature = paymentState.signature ?? '';
            final bookingId = _pendingBookingId ?? paymentState.bookingId ?? '';

            _lastRazorpayPaymentId = paymentId;
            _lastRazorpayOrderId = orderId;
            _lastRazorpaySignature = signature;

            context.read<BookingPaymentBloc>().add(
              const ResetBookingPaymentEvent(),
            );

            setState(() {
              _isSubmitting = true;
            });

            debugPrint(
              '🔐 [BookingWizard] Dispatching VerifyBookingPaymentEvent -> '
              'bookingId=$bookingId, razorpayOrderId=$orderId, '
              'razorpayPaymentId=$paymentId, razorpaySignature=$signature',
            );

            context.read<BookingFlowBloc>().add(
              VerifyBookingPaymentEvent(
                bookingId: bookingId,
                razorpayOrderId: orderId,
                razorpayPaymentId: paymentId,
                razorpaySignature: signature,
              ),
            );
          } else if (paymentState.status == BookingPaymentStatus.failure) {
            _awaitingOnlineBookingSubmit = false;
            final unpaidId = _pendingMongoId ?? _pendingBookingId;
            _pendingBookingId = null;
            _pendingMongoId = null;
            _pendingRazorpayOrderId = null;

            if (unpaidId != null && unpaidId.isNotEmpty) {
              try {
                final cancelUC = context.read<CancelBookingUseCase>();
                unawaited(
                  cancelUC(
                    CancelBookingParams(
                      bookingId: unpaidId,
                      reason: 'Online payment cancelled or failed',
                    ),
                  ).catchError((_) {}),
                );
              } catch (_) {}
            }

            if (_isSubmitting) {
              setState(() {
                _isSubmitting = false;
              });
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  paymentState.errorMessage ?? 'Razorpay payment failed',
                ),
                backgroundColor: Colors.red.shade600,
                behavior: SnackBarBehavior.floating,
              ),
            );
            context.read<BookingPaymentBloc>().add(
              const ResetBookingPaymentEvent(),
            );
          }
        },
        child: BlocConsumer<BookingFlowBloc, BookingFlowState>(
          listenWhen: (previous, current) => previous.status != current.status,
          listener: (context, state) {
            if (state.status == BookingFlowStatus.error) {
              if (_isSubmitting) {
                setState(() {
                  _isSubmitting = false;
                });
              }
              if (_awaitingOnlineBookingSubmit) {
                _showBookingFailedAfterPaymentDialog(
                  context,
                  errorMessage:
                      state.errorMessage ?? 'Unable to confirm booking.',
                  paymentId: _lastRazorpayPaymentId ?? '',
                );
              }
            }

            if (state.status == BookingFlowStatus.paymentVerifyError) {
              if (_isSubmitting) {
                setState(() {
                  _isSubmitting = false;
                });
              }
              _showVerifyPaymentRetryDialog(
                context,
                errorMessage:
                    state.errorMessage ?? 'Unable to verify payment.',
                bookingId: _pendingBookingId ?? '',
                orderId: _lastRazorpayOrderId ?? _pendingRazorpayOrderId ?? '',
                paymentId: _lastRazorpayPaymentId ?? '',
                signature: _lastRazorpaySignature ?? '',
              );
              return;
            }

            if (state.status == BookingFlowStatus.paymentVerified) {
              final resp = state.bookingResponse;
              final bool alreadyPaid = resp?['alreadyPaid'] == true;
              final String? serverMsg = resp?['message']?.toString();
              final Map<String, dynamic>? respData =
                  resp?['data'] is Map<String, dynamic>
                  ? resp!['data'] as Map<String, dynamic>
                  : null;

              final verifiedRequest = _pendingBookingRequest ?? state.request;
              final verifiedBookingId =
                  _pendingBookingId ?? respData?['bookingId']?.toString();
              final verifiedMongoId =
                  _pendingMongoId ?? respData?['bookingMongoId']?.toString();
              _pendingBookingId = null;
              _pendingMongoId = null;
              _pendingRazorpayOrderId = null;
              _lastRazorpayPaymentId = null;
              _lastRazorpayOrderId = null;
              _lastRazorpaySignature = null;
              _awaitingOnlineBookingSubmit = false;

              if (_isSubmitting) {
                setState(() {
                  _isSubmitting = false;
                });
              }

              if (alreadyPaid) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      (serverMsg != null && serverMsg.trim().isNotEmpty)
                          ? serverMsg
                          : 'Payment is already verified',
                    ),
                    backgroundColor: AppColors.darkGreen,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }

              context.go(
                AppRoutes.searchingDriver,
                extra: {
                  'request': verifiedRequest,
                  'bookingId': verifiedBookingId,
                  'mongoId': verifiedMongoId,
                  'totalAmount': _computePayableAmount(state),
                },
              );
              return;
            }

            if (state.status == BookingFlowStatus.success) {
              final rawResp = state.bookingResponse;
              final bookingData = rawResp?['booking'] ?? rawResp?['data'];
              String? bookingId;
              String? mongoId;
              String? serverOrderId;
              if (bookingData is Map<String, dynamic>) {
                bookingId =
                    bookingData['bookingId']?.toString() ??
                    bookingData['_id']?.toString();
                mongoId = bookingData['_id']?.toString();
                serverOrderId =
                    bookingData['razorpayOrderId']?.toString() ??
                    bookingData['orderId']?.toString() ??
                    (bookingData['razorpayOrder'] is Map
                        ? bookingData['razorpayOrder']['id']?.toString()
                        : null) ??
                    (bookingData['order'] is Map
                        ? bookingData['order']['id']?.toString()
                        : null);
              }
              bookingId ??= rawResp?['bookingId']?.toString();
              serverOrderId ??=
                  rawResp?['razorpayOrderId']?.toString() ??
                  rawResp?['orderId']?.toString() ??
                  (rawResp?['razorpayOrder'] is Map
                      ? rawResp!['razorpayOrder']['id']?.toString()
                      : null) ??
                  (rawResp?['order'] is Map
                      ? rawResp!['order']['id']?.toString()
                      : null);

              debugPrint(
                '🧾 [BookingWizard] Extracted -> '
                'bookingId=$bookingId, mongoId=$mongoId, serverOrderId=$serverOrderId',
              );

              _pendingBookingId = bookingId;
              _pendingMongoId = mongoId;
              _pendingRazorpayOrderId = serverOrderId;
              _pendingBookingRequest = state.request;

              final bool isRazorpaySelected =
                  state.request.paymentMethod == 'razorpay';
              final paymentConfig =
                  (state.charges ?? ChargesCache.instance.charges)
                      ?.paymentConfig;
              final double payableAmount = _computePayableAmount(state);

              if (isRazorpaySelected && payableAmount > 0) {
                if (paymentConfig != null &&
                    paymentConfig.isEnabled &&
                    paymentConfig.provider.toLowerCase() == 'razorpay' &&
                    paymentConfig.keyId.trim().isNotEmpty) {
                  context.read<BookingPaymentBloc>().add(
                    StartRazorpayPaymentEvent(
                      keyId: paymentConfig.keyId,
                      amountInInr: payableAmount,
                      currency: paymentConfig.currency,
                      bookingId: bookingId ?? '',
                      orderId: serverOrderId,
                      description: bookingId != null && bookingId.isNotEmpty
                          ? 'Booking #$bookingId'
                          : 'Driver Booking Payment',
                    ),
                  );
                  return;
                }
                if (_isSubmitting) {
                  setState(() {
                    _isSubmitting = false;
                  });
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text(
                      'Razorpay is not configured on this server (/api/common/charges).',
                    ),
                    backgroundColor: Colors.red.shade600,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }

              _awaitingOnlineBookingSubmit = false;
              _lastRazorpayPaymentId = null;

              if (_isSubmitting) {
                setState(() {
                  _isSubmitting = false;
                });
              }

              context.go(
                AppRoutes.searchingDriver,
                extra: {
                  'request': state.request,
                  'bookingId': bookingId,
                  'mongoId': mongoId,
                  'totalAmount': payableAmount,
                },
              );
            } else if (state.status == BookingFlowStatus.error &&
                state.errorMessage != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.errorMessage!),
                  backgroundColor: Colors.red.shade600,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          builder: (context, state) {
            final baseFare = state.request.estimatedFare?.round() ?? 0;
            final responseData = state.bookingResponse;
            final displayFare = _resolveDisplayFare(responseData, baseFare);
            final num fareNum = displayFare;

            final bool hasSchedule =
                state.request.scheduleDate != null &&
                state.request.scheduleHour != null &&
                state.request.scheduleMinute != null;

            final bool isLocal = !state.request.isOutstation;
            final bool isOneWay = !state.request.tripType
                .toLowerCase()
                .contains('round');
            final bool isLocalOneWay = isLocal && isOneWay;
            final bool isOutstationOneWay =
                state.request.isOutstation && isOneWay;
            final bool isOutstationRoundTrip =
                state.request.isOutstation && !isOneWay;

            final activeCharges =
                state.charges ?? ChargesCache.instance.charges;
            final taxConfig = activeCharges?.chargesLimits.taxConfig;
            final bool gstEnabled = taxConfig?.driverBookingGstEnabled ?? false;
            final double gstPct = gstEnabled
                ? (taxConfig?.driverBookingGstPercentage ?? 0.0)
                : 0.0;
            final String formattedGstPct = gstPct % 1 == 0
                ? gstPct.toInt().toString()
                : gstPct.toStringAsFixed(1);

            final double tax = gstEnabled ? fareNum * (gstPct / 100.0) : 0.0;
            final double mainPrice = fareNum + tax;

            final outstationCharge = isOneWay
                ? activeCharges?.outstation.oneWay
                : activeCharges?.outstation.roundTrip;
            final double rawDiscountPct =
                outstationCharge?.discountPercentage ?? 0.0;
            final bool showOutstationDiscount =
                state.request.isOutstation &&
                state.request.durationHours > 1 &&
                rawDiscountPct > 0;
            final double discountAmount = showOutstationDiscount
                ? (mainPrice * (rawDiscountPct / 100.0)).clamp(0.0, mainPrice)
                : 0.0;
            final double totalPrice = (mainPrice - discountAmount).clamp(
              0.0,
              mainPrice,
            );

            final formattedTax = tax % 1 == 0
                ? tax.toInt().toString()
                : tax.toStringAsFixed(2);
            final formattedMainPrice = mainPrice % 1 == 0
                ? mainPrice.toInt().toString()
                : mainPrice.toStringAsFixed(2);
            final String formattedDiscountPct = rawDiscountPct % 1 == 0
                ? rawDiscountPct.toInt().toString()
                : rawDiscountPct.toStringAsFixed(1);
            final String formattedDiscountAmount = discountAmount % 1 == 0
                ? discountAmount.toInt().toString()
                : discountAmount.toStringAsFixed(2);
            final formattedTotalPrice = totalPrice % 1 == 0
                ? totalPrice.toInt().toString()
                : totalPrice.toStringAsFixed(2);

            return Scaffold(
              resizeToAvoidBottomInset: false,
              backgroundColor: AppColors.backgroundLight,
              appBar: AppBar(
                backgroundColor: const Color(
                  0xFF1E1E24,
                ), // Dark header like DriveU
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () {
                    context.pop();
                  },
                ),
                title: Text(
                  '${state.request.isOutstation ? 'Outstation' : 'Local'} • ${state.request.tripType}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                centerTitle: true,
              ),
              body: Stack(
                children: [
                  // 1. Map Background
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: MediaQuery.of(context).size.height * 0.45,
                    child: const BookingMapPreview(),
                  ),

                  // 2. Scrollable Form Panel
                  DraggableScrollableSheet(
                    initialChildSize: 0.65,
                    minChildSize: 0.4,
                    maxChildSize: 0.95,
                    builder: (context, scrollController) {
                      return Container(
                        decoration: const BoxDecoration(
                          color: AppColors.backgroundLight,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black12,
                              blurRadius: 10,
                              offset: Offset(0, -2),
                            ),
                          ],
                        ),
                        child: SingleChildScrollView(
                          controller: scrollController,
                          child: Column(
                            children: [
                              const StepLocationVehicle(),
                              if (isLocalOneWay)
                                _buildReturnVehiclesSection(
                                  context,
                                  state,
                                  isLocal: true,
                                ),
                              if (isOutstationOneWay) ...[
                                _buildReturnVehiclesSection(
                                  context,
                                  state,
                                  isLocal: false,
                                ),
                                //    if (showOutstationDiscount)
                                // _buildOutstationDiscountCard(
                                //   days: state.request.durationHours,
                                //   discountPercentage: formattedDiscountPct,
                                //   basePrice: displayFare.toString(),
                                //   taxAmount: formattedTax,
                                //   taxPercentage: formattedGstPct,
                                //   showTax: gstEnabled && gstPct > 0,
                                //   originalPrice: formattedMainPrice,
                                //   discountAmount: formattedDiscountAmount,
                                //   discountedPrice: formattedTotalPrice,
                                // ),
                              ],
                              if (isOutstationRoundTrip) ...[
                                _buildOutstationRoundTripNoteCard(
                                  context,
                                  state,
                                ),
                                // if (showOutstationDiscount)
                                //   _buildOutstationDiscountCard(
                                //     days: state.request.durationHours,
                                //     discountPercentage: formattedDiscountPct,
                                //     basePrice: displayFare.toString(),
                                //     taxAmount: formattedTax,
                                //     taxPercentage: formattedGstPct,
                                //     showTax: gstEnabled && gstPct > 0,
                                //     originalPrice: formattedMainPrice,
                                //     discountAmount: formattedDiscountAmount,
                                //     discountedPrice: formattedTotalPrice,
                                //   ),
                              ],
                              if ((hasSchedule && displayFare > 0) ||
                                  state.status == BookingFlowStatus.success)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 16,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.green.shade200,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'Estimated Total Price',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.black87,
                                              ),
                                            ),
                                            Text(
                                              '₹ $displayFare',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                                color: showOutstationDiscount
                                                    ? Colors.black45
                                                    : Colors.black87,
                                                // decoration:
                                                //     showOutstationDiscount
                                                //     ? TextDecoration.lineThrough
                                                //     : null,
                                              ),
                                            ),
                                          ],
                                        ),

                                        if (gstEnabled && gstPct > 0) ...[
                                          const SizedBox(height: 8),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Tax ($formattedGstPct%)',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.black54,
                                                ),
                                              ),
                                              Text(
                                                '₹ $formattedTax',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.black54,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (showOutstationDiscount) ...[
                                          const SizedBox(height: 8),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Discount ($formattedDiscountPct%)',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.green.shade700,
                                                ),
                                              ),
                                              Text(
                                                '- ₹ $formattedDiscountAmount',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.green.shade700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        Divider(
                                          height: 20,
                                          thickness: 1,
                                          color: Colors.green.shade200,
                                        ),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'Total Price',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.black87,
                                              ),
                                            ),
                                            Row(
                                              children: [
                                                if (showOutstationDiscount) ...[
                                                  Text(
                                                    '₹ $formattedMainPrice',
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Colors.black45,
                                                      decoration: TextDecoration
                                                          .lineThrough,
                                                      decorationColor:
                                                          Colors.black54,
                                                      decorationThickness: 2.0,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                ],
                                                Text(
                                                  '₹ $formattedTotalPrice',
                                                  style: TextStyle(
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        Colors.green.shade800,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 150),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  // 3. Sticky Bottom Checkout Bar
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, -5),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ElevatedButton(
                            onPressed:
                                (_isSubmitting ||
                                    state.status ==
                                        BookingFlowStatus.submitting)
                                ? null
                                : () {
                                    final now = DateTime.now();
                                    if (_lastSubmitTime != null &&
                                        now.difference(_lastSubmitTime!) <
                                            const Duration(
                                              milliseconds: 1500,
                                            )) {
                                      return;
                                    }
                                    _lastSubmitTime = now;

                                    debugPrint(
                                      '🚗 User clicked: Confirm Booking',
                                    );

                                    final request = state.request;
                                    String? validationError;

                                    if (request.pickupAddress == null ||
                                        request.pickupLat == null ||
                                        request.pickupLng == null) {
                                      validationError =
                                          'Please select a pickup location';
                                    } else if (request.dropAddress == null ||
                                        request.dropLat == null ||
                                        request.dropLng == null) {
                                      validationError =
                                          'Please select a drop location';
                                    } else if (request.pickupAddress!
                                                .trim()
                                                .toLowerCase() ==
                                            request.dropAddress!
                                                .trim()
                                                .toLowerCase() ||
                                        ((request.pickupLat! - request.dropLat!)
                                                    .abs() <
                                                0.0003 &&
                                            (request.pickupLng! -
                                                        request.dropLng!)
                                                    .abs() <
                                                0.0003)) {
                                      validationError =
                                          'Pickup and drop-off locations cannot be the same';
                                    } else if (request.scheduleDate == null ||
                                        request.scheduleHour == null ||
                                        request.scheduleMinute == null) {
                                      validationError =
                                          'Please select pickup date and time';
                                    } else if (DateTime(
                                      request.scheduleDate!.year,
                                      request.scheduleDate!.month,
                                      request.scheduleDate!.day,
                                      request.scheduleHour!,
                                      request.scheduleMinute!,
                                    ).isBefore(DateTime.now())) {
                                      validationError =
                                          'Please select a future pickup date and time';
                                    } else {
                                      final activeCharges =
                                          state.charges ??
                                          ChargesCache.instance.charges;
                                      final distanceLimit =
                                          activeCharges?.resolveDistanceLimitKm(
                                            isOutstation: request.isOutstation,
                                            tripType: request.tripType,
                                            scheduleHour: request.scheduleHour,
                                          ) ??
                                          0.0;
                                      if (distanceLimit > 0) {
                                        final distance = _calculateDistanceKm(
                                          request.pickupLat!,
                                          request.pickupLng!,
                                          request.dropLat!,
                                          request.dropLng!,
                                        );
                                        if (distance > distanceLimit) {
                                          validationError =
                                              'Distance (${distance.toStringAsFixed(1)} km) exceeds the maximum ${distanceLimit.toInt()} km limit for this trip. Please select a closer destination or choose Outstation.';
                                        }
                                      }
                                    }

                                    if (validationError == null &&
                                        isOutstationRoundTrip) {
                                      final charges =
                                          state.charges ??
                                          ChargesCache.instance.charges;
                                      final String noteText =
                                          charges?.outstation.roundTrip.note
                                              .trim() ??
                                          '';
                                      if (noteText.isNotEmpty &&
                                          !request.outstationNoteSelected) {
                                        validationError =
                                            'Please select the trip inclusions checkbox before confirming your booking';
                                      }
                                    }

                                    if (validationError == null &&
                                        (isLocalOneWay || isOutstationOneWay)) {
                                      final charges =
                                          state.charges ??
                                          ChargesCache.instance.charges;
                                      final availableReturnVehicles =
                                          isLocalOneWay
                                          ? (charges
                                                    ?.local
                                                    .oneWay
                                                    .returnVehicles ??
                                                const <String>[])
                                          : (charges
                                                    ?.outstation
                                                    .oneWay
                                                    .returnVehicles ??
                                                const <String>[]);
                                      final hasReturnOption =
                                          request.returnVehicles.isNotEmpty ||
                                          (request.driverReturnOption != null &&
                                              request.driverReturnOption!
                                                  .trim()
                                                  .isNotEmpty);
                                      if (availableReturnVehicles.isNotEmpty &&
                                          !hasReturnOption) {
                                        validationError =
                                            'Please select a driver return option';
                                      }
                                    }

                                    if (validationError != null) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(validationError),
                                          backgroundColor: Colors.red.shade600,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                      return;
                                    }

                                    _showPaymentMethodSheet(context, state);
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.black,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              minimumSize: const Size(double.infinity, 50),
                            ),
                            child: const Text(
                              'Confirm Booking',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (state.status == BookingFlowStatus.submitting ||
                      state.status == BookingFlowStatus.verifyingPayment)
                    Container(
                      color: Colors.black.withValues(alpha: 0.3),
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _showPaymentMethodSheet(BuildContext context, BookingFlowState state) {
    final bookingBloc = context.read<BookingFlowBloc>();
    if ((state.charges ?? ChargesCache.instance.charges) == null) {
      bookingBloc.add(const FetchChargesEvent());
    }
    String selectedMethod = state.request.paymentMethod == 'cash'
        ? 'cash'
        : 'razorpay';
    final double payableAmount = _computePayableAmount(state);
    final String formattedPayable = payableAmount % 1 == 0
        ? payableAmount.toInt().toString()
        : payableAmount.toStringAsFixed(2);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SafeArea(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Select Payment Method',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.black,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              payableAmount > 0
                                  ? 'Total Payable: ₹$formattedPayable'
                                  : 'Choose how you would like to pay',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: payableAmount > 0
                                    ? FontWeight.w700
                                    : FontWeight.normal,
                                color: payableAmount > 0
                                    ? AppColors.darkGreen
                                    : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: Colors.grey.shade600,
                            size: 22,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _buildPaymentOptionTile(
                      value: 'razorpay',
                      groupValue: selectedMethod,
                      title: 'Online Payment',
                      subtitle:
                          'Pay online securely via UPI, Card or NetBanking',
                      icon: Icons.account_balance_wallet_rounded,
                      iconColor: AppColors.info,
                      onTap: () {
                        setSheetState(() {
                          selectedMethod = 'razorpay';
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildPaymentOptionTile(
                      value: 'cash',
                      groupValue: selectedMethod,
                      title: 'Cash Payment',
                      subtitle: 'Pay directly to the driver after your trip',
                      icon: Icons.payments_rounded,
                      iconColor: AppColors.secondary,
                      onTap: () {
                        setSheetState(() {
                          selectedMethod = 'cash';
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () {
                        bookingBloc.add(
                          UpdatePaymentMethodEvent(selectedMethod),
                        );
                        Navigator.of(sheetContext).pop();

                        if (selectedMethod == 'razorpay') {
                          final currentState = bookingBloc.state;
                          final paymentConfig =
                              (currentState.charges ??
                                      ChargesCache.instance.charges)
                                  ?.paymentConfig;
                          final double payableAmount = _computePayableAmount(
                            currentState,
                          );

                          if (payableAmount > 0) {
                            if (paymentConfig == null ||
                                !paymentConfig.isEnabled ||
                                paymentConfig.provider.toLowerCase() !=
                                    'razorpay' ||
                                paymentConfig.keyId.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text(
                                    'Razorpay is not configured on this server (/api/common/charges).',
                                  ),
                                  backgroundColor: Colors.red.shade600,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              return;
                            }

                            setState(() {
                              _isSubmitting = true;
                              _awaitingOnlineBookingSubmit = false;
                            });
                            bookingBloc.add(SubmitBookingEvent());
                            return;
                          }
                        }

                        setState(() {
                          _isSubmitting = true;
                          _awaitingOnlineBookingSubmit = false;
                        });
                        bookingBloc.add(SubmitBookingEvent());
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.black,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      child: Text(
                        selectedMethod == 'razorpay'
                            ? (payableAmount > 0
                                  ? 'Proceed to Pay Online • ₹$formattedPayable'
                                  : 'Proceed to Pay Online')
                            : (payableAmount > 0
                                  ? 'Confirm Cash Booking • ₹$formattedPayable'
                                  : 'Confirm Cash Booking'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPaymentOptionTile({
    required String value,
    required String groupValue,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    final bool isSelected = value == groupValue;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected
                ? iconColor.withValues(alpha: 0.06)
                : AppColors.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? iconColor : AppColors.border,
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.hint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: isSelected ? iconColor : AppColors.hint,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReturnVehiclesSection(
    BuildContext context,
    BookingFlowState state, {
    required bool isLocal,
  }) {
    final charges = state.charges;
    final List<String> vehicles = isLocal
        ? (charges?.local.oneWay.returnVehicles ?? const [])
        : (charges?.outstation.oneWay.returnVehicles ?? const []);

    if (vehicles.isEmpty) {
      return const SizedBox.shrink();
    }

    final selectedVehicles = state.request.returnVehicles;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isLocal
                        ? Colors.orange.shade50
                        : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isLocal
                        ? Icons.two_wheeler_rounded
                        : Icons.directions_bus_filled_rounded,
                    color: isLocal
                        ? Colors.orange.shade800
                        : Colors.blue.shade800,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isLocal
                            ? 'Driver Return Travel'
                            : 'Driver Return Charges',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        isLocal
                            ? 'Select return transit conveyance for local one-way'
                            : 'Select return conveyance options for outstation one-way',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: vehicles.map((vehicle) {
                  final isSelected =
                      selectedVehicles.contains(vehicle) ||
                      state.request.driverReturnOption == vehicle;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildVehicleCheckboxCard(
                      context,
                      vehicle: vehicle,
                      isSelected: isSelected,
                      isLocal: isLocal,
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Widget _buildOutstationDiscountCard({
  //   required int days,
  //   required String discountPercentage,
  //   required String basePrice,
  //   required String taxAmount,
  //   String taxPercentage = '5',
  //   bool showTax = true,
  //   required String originalPrice,
  //   required String discountAmount,
  //   required String discountedPrice,
  // }) {
  //   return Padding(
  //     padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
  //     child: Container(
  //       width: double.infinity,
  //       padding: const EdgeInsets.all(14),
  //       decoration: BoxDecoration(
  //         color: AppColors.lightOrange,
  //         borderRadius: BorderRadius.circular(12),
  //         border: Border.all(color: const Color(0xFFFDE68A)),
  //       ),
  //       child: Column(
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           Row(
  //             mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //             children: [
  //               Row(
  //                 children: [
  //                   Icon(
  //                     Icons.local_offer_rounded,
  //                     size: 17,
  //                     color: Colors.amber.shade800,
  //                   ),
  //                   const SizedBox(width: 6),
  //                   Text(
  //                     '$days Days Outstation Offer',
  //                     style: const TextStyle(
  //                       fontSize: 13.5,
  //                       fontWeight: FontWeight.bold,
  //                       color: Color(0xFF92400E),
  //                     ),
  //                   ),
  //                 ],
  //               ),
  //               Container(
  //                 padding: const EdgeInsets.symmetric(
  //                   horizontal: 8,
  //                   vertical: 3,
  //                 ),
  //                 decoration: BoxDecoration(
  //                   color: Colors.green.shade600,
  //                   borderRadius: BorderRadius.circular(20),
  //                 ),
  //                 child: Text(
  //                   '$discountPercentage% OFF',
  //                   style: const TextStyle(
  //                     fontSize: 11,
  //                     fontWeight: FontWeight.bold,
  //                     color: Colors.white,
  //                   ),
  //                 ),
  //               ),
  //             ],
  //           ),
  //           const SizedBox(height: 10),
  //           Row(
  //             mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //             children: [
  //               const Text(
  //                 'Price',
  //                 style: TextStyle(fontSize: 13, color: Colors.black54),
  //               ),
  //               Text(
  //                 '₹ $basePrice',
  //                 style: TextStyle(
  //                   fontSize: 13,
  //                   fontWeight: FontWeight.w600,
  //                   color: (double.tryParse(discountPercentage) ?? 0) > 0
  //                       ? Colors.black45
  //                       : Colors.black87,
  //                   decoration: (double.tryParse(discountPercentage) ?? 0) > 0
  //                       ? TextDecoration.lineThrough
  //                       : null,
  //                 ),
  //               ),
  //             ],
  //           ),
  //           if (showTax) ...[
  //             const SizedBox(height: 4),
  //             Row(
  //               mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //               children: [
  //                 Text(
  //                   'Tax ($taxPercentage%)',
  //                   style: const TextStyle(fontSize: 13, color: Colors.black54),
  //                 ),
  //                 Text(
  //                   '₹ $taxAmount',
  //                   style: const TextStyle(fontSize: 13, color: Colors.black54),
  //                 ),
  //               ],
  //             ),
  //           ],
  //           const SizedBox(height: 4),
  //           Row(
  //             mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //             children: [
  //               Text(
  //                 'Discount ($discountPercentage%)',
  //                 style: TextStyle(
  //                   fontSize: 13,
  //                   fontWeight: FontWeight.w600,
  //                   color: Colors.green.shade700,
  //                 ),
  //               ),
  //               Text(
  //                 '- ₹ $discountAmount',
  //                 style: TextStyle(
  //                   fontSize: 13,
  //                   fontWeight: FontWeight.w600,
  //                   color: Colors.green.shade700,
  //                 ),
  //               ),
  //             ],
  //           ),
  //           const Divider(height: 14, color: Color(0xFFFDE68A)),
  //           Row(
  //             mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //             children: [
  //               const Text(
  //                 'Discounted Price',
  //                 style: TextStyle(
  //                   fontSize: 14,
  //                   fontWeight: FontWeight.bold,
  //                   color: Colors.black87,
  //                 ),
  //               ),
  //               Row(
  //                 children: [
  //                   Text(
  //                     '₹ $originalPrice',
  //                     style: const TextStyle(
  //                       fontSize: 13,
  //                       fontWeight: FontWeight.w600,
  //                       color: Colors.black45,
  //                       decoration: TextDecoration.lineThrough,
  //                       decorationColor: Colors.black54,
  //                       decorationThickness: 2.0,
  //                     ),
  //                   ),
  //                   const SizedBox(width: 8),
  //                   Text(
  //                     '₹ $discountedPrice',
  //                     style: TextStyle(
  //                       fontSize: 16,
  //                       fontWeight: FontWeight.bold,
  //                       color: Colors.green.shade800,
  //                     ),
  //                   ),
  //                 ],
  //               ),
  //             ],
  //           ),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  Widget _buildOutstationRoundTripNoteCard(
    BuildContext context,
    BookingFlowState state,
  ) {
    // Collect the dynamic note directly from ChargesCache / state.charges
    final charges = state.charges ?? ChargesCache.instance.charges;
    final String noteText = charges?.outstation.roundTrip.note.trim() ?? '';

    // If API returns no note, do not display an empty card
    if (noteText.isEmpty) {
      return const SizedBox.shrink();
    }

    final bool isSelected = state.request.outstationNoteSelected;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.info : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.hotel_rounded,
                    color: AppColors.info,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trip Inclusions',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        'Driver accommodation & allowance details',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                context.read<BookingFlowBloc>().add(
                  const ToggleOutstationRoundTripNoteEvent(),
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFFEFF6FF)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? AppColors.info : AppColors.border,
                    width: 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.info : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.info
                              : Colors.grey.shade400,
                          width: 1.8,
                        ),
                      ),
                      child: isSelected
                          ? const Center(
                              child: Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        noteText,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? AppColors.info
                              : AppColors.textSecondary,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleCheckboxCard(
    BuildContext context, {
    required String vehicle,
    required bool isSelected,
    required bool isLocal,
  }) {
    final Color activeBorderColor = isLocal
        ? Colors.orange.shade600
        : Colors.blue.shade600;
    final Color activeBgColor = isSelected
        ? (isLocal ? Colors.orange.shade50 : Colors.blue.shade50)
        : Colors.white;
    final Color activeIndicatorColor = isLocal
        ? Colors.orange.shade800
        : Colors.blue.shade800;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: activeBgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? activeBorderColor : Colors.grey.shade300,
          width: isSelected ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isSelected ? 0.05 : 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            context.read<BookingFlowBloc>().add(
              ToggleReturnVehicleEvent(vehicle),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? activeIndicatorColor
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: isSelected
                          ? activeIndicatorColor
                          : Colors.grey.shade400,
                      width: 1.6,
                    ),
                  ),
                  child: isSelected
                      ? const Center(
                          child: Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 8),
                Icon(
                  _getTransitIcon(vehicle),
                  size: 18,
                  color: isSelected
                      ? activeIndicatorColor
                      : Colors.grey.shade600,
                ),
                const SizedBox(width: 8),
                Text(
                  vehicle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _getTransitIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('bus')) {
      return Icons.directions_bus_filled_rounded;
    } else if (lower.contains('train')) {
      return Icons.train_rounded;
    } else if (lower.contains('cab') || lower.contains('taxi')) {
      return Icons.local_taxi_rounded;
    } else if (lower.contains('bike') ||
        lower.contains('rapido') ||
        lower.contains('two')) {
      return Icons.two_wheeler_rounded;
    } else {
      return Icons.directions_car_rounded;
    }
  }
}
