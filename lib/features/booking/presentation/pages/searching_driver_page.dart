import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/cache/charges_cache.dart';
import '../../../../core/network/api_logger.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/datasources/booking_remote_datasource.dart';
import '../../data/repositories/booking_repository_impl.dart';
import '../../domain/entities/booking_request_entity.dart';
import '../../domain/usecases/cancel_booking_usecase.dart';
import '../../domain/usecases/get_booking_detail_usecase.dart';
import '../bloc/driver_search/driver_search_bloc.dart';
import '../bloc/driver_search/driver_search_event.dart';
import '../bloc/driver_search/driver_search_state.dart';

class SearchingDriverPage extends StatelessWidget {
  final BookingRequestEntity request;
  final String? bookingId;
  final String? mongoId;
  final num? totalAmount;

  const SearchingDriverPage({
    super.key,
    required this.request,
    this.bookingId,
    this.mongoId,
    this.totalAmount,
  });

  @override
  Widget build(BuildContext context) {
    CancelBookingUseCase? cancelUC;
    GetBookingDetailUseCase? detailUC;
    try {
      cancelUC = context.read<CancelBookingUseCase>();
    } catch (_) {}
    try {
      detailUC = context.read<GetBookingDetailUseCase>();
    } catch (_) {}

    if (cancelUC == null || detailUC == null) {
      final dio = createLoggedDio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 25),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
      final ds = BookingRemoteDataSourceImpl(dio: dio);
      final repo = BookingRepositoryImpl(remoteDataSource: ds);
      cancelUC ??= CancelBookingUseCase(repo);
      detailUC ??= GetBookingDetailUseCase(repo);
    }

    return BlocProvider<DriverSearchBloc>(
      create: (_) =>
          DriverSearchBloc(
            cancelBookingUseCase: cancelUC!,
            getBookingDetailUseCase: detailUC,
          )..add(
            StartDriverSearchEvent(
              bookingId: bookingId ?? '',
              mongoId: mongoId ?? '',
            ),
          ),
      child: _SearchingDriverView(
        request: request,
        bookingId: bookingId,
        totalAmount: totalAmount,
      ),
    );
  }
}

class _SearchingDriverView extends StatefulWidget {
  final BookingRequestEntity request;
  final String? bookingId;
  final num? totalAmount;

  const _SearchingDriverView({
    required this.request,
    this.bookingId,
    this.totalAmount,
  });

  @override
  State<_SearchingDriverView> createState() => _SearchingDriverViewState();
}

class _SearchingDriverViewState extends State<_SearchingDriverView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _dismissedTimeoutBanner = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  bool get _isOnlinePayment {
    final m = widget.request.paymentMethod.toLowerCase().trim();
    return m == 'razorpay' || m == 'online';
  }

  num get _displayAmount {
    if (widget.totalAmount != null && widget.totalAmount! > 0) {
      return widget.totalAmount!;
    }
    final double baseFare = widget.request.estimatedFare ?? 0;
    if (baseFare <= 0) return 0;

    final charges = ChargesCache.instance.charges;
    final taxConfig = charges?.chargesLimits.taxConfig;
    final bool gstEnabled = taxConfig?.driverBookingGstEnabled ?? false;
    final double gstPct = gstEnabled
        ? (taxConfig?.driverBookingGstPercentage ?? 0.0)
        : 0.0;
    final double mainPrice =
        baseFare + (gstEnabled ? baseFare * (gstPct / 100.0) : 0.0);

    final bool isOneWay = !widget.request.tripType.toLowerCase().contains(
      'round',
    );
    final outstationCharge = isOneWay
        ? charges?.outstation.oneWay
        : charges?.outstation.roundTrip;
    final double rawDiscountPct = outstationCharge?.discountPercentage ?? 0.0;
    final bool showDiscount =
        widget.request.isOutstation &&
        widget.request.durationHours > 1 &&
        rawDiscountPct > 0;
    final double discountAmount = showDiscount
        ? (mainPrice * (rawDiscountPct / 100.0)).clamp(0.0, mainPrice)
        : 0.0;
    return (mainPrice - discountAmount).clamp(0.0, mainPrice);
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Cancel Booking?',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Text(
          _isOnlinePayment && _displayAmount > 0
              ? 'No cancellation fee applies while searching. Your online payment of ₹${_displayAmount.round()} will be refunded within 5–7 business days.'
              : 'No driver has been assigned yet, so cancellation is free (₹0 fee).',
          style: const TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep Waiting'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Cancel Ride'),
          ),
        ],
      ),
    );

    if (shouldCancel == true && context.mounted) {
      context.read<DriverSearchBloc>().add(
        const CancelDriverSearchBookingEvent(
          reason: 'No driver accepted within 2 minutes',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: BlocConsumer<DriverSearchBloc, DriverSearchState>(
        listener: (context, state) {
          if (state.status == DriverSearchStatus.driverFound) {
            context.go(
              AppRoutes.bookingConfirmed,
              extra: {
                'request': widget.request,
                'bookingId': widget.bookingId,
                'totalAmount': _displayAmount,
              },
            );
          } else if (state.status == DriverSearchStatus.cancelled) {
            final msg = _isOnlinePayment && _displayAmount > 0
                ? 'Booking Cancelled. Your online payment of ₹${_displayAmount.round()} will be refunded within 5–7 business days.'
                : 'Booking Cancelled.';
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(msg),
                backgroundColor: AppColors.error,
                behavior: SnackBarBehavior.floating,
              ),
            );
            context.go(AppRoutes.main, extra: 0);
          } else if (state.errorMessage != null &&
              state.errorMessage!.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: AppColors.error,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
        builder: (context, state) {
          final isTimedOut = state.status == DriverSearchStatus.timedOut;
          final isCancelling = state.status == DriverSearchStatus.cancelling;
          final isCancelled = state.status == DriverSearchStatus.cancelled;

          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              backgroundColor: AppColors.black,
              elevation: 0,
              automaticallyImplyLeading: false,
              toolbarHeight: 64,
              titleSpacing: 16,
              title: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Icon(
                      isCancelled
                          ? Icons.cancel_outlined
                          : (isTimedOut
                                ? Icons.hourglass_bottom_rounded
                                : Icons.radar_rounded),
                      color: isCancelled ? AppColors.error : AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isCancelled
                              ? 'Booking Cancelled'
                              : (isTimedOut
                                    ? 'Booking Pending'
                                    : 'Finding Your Driver'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.white,
                          ),
                        ),
                        if (widget.bookingId != null &&
                            widget.bookingId!.isNotEmpty)
                          Text(
                            'Booking #${widget.bookingId}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.white.withValues(alpha: 0.72),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isTimedOut
                              ? AppColors.warning
                              : AppColors.primary,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isTimedOut
                                ? Icons.schedule_rounded
                                : Icons.timer_outlined,
                            size: 14,
                            color: isTimedOut
                                ? AppColors.warning
                                : AppColors.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isTimedOut
                                ? 'Pending'
                                : state.formattedRemainingTime,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: Column(
                children: [
                  // Inline Dismissible Alert Banner below AppBar after 2 minutes
                  if (isTimedOut && !_dismissedTimeoutBanner)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                        decoration: BoxDecoration(
                          color: AppColors.lightOrange,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.5),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.notifications_active_rounded,
                                color: AppColors.darkOrange,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'No driver accepted within 2 minutes',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.darkOrange,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _isOnlinePayment && _displayAmount > 0
                                        ? 'Nearby drivers are busy right now. Your booking is saved as Pending—we’ll notify you once assigned, or you can cancel free for a full ₹${_displayAmount.round()} refund.'
                                        : 'Nearby drivers are busy right now. Your booking is saved as Pending—we’ll notify you once assigned, or you can cancel anytime with ₹0 fee.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _dismissedTimeoutBanner = true;
                                });
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppColors.darkOrange,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              tooltip: 'Dismiss',
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Scrollable Center Content
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Column(
                        children: [
                          const SizedBox(height: 10),
                          if (!isTimedOut) ...[
                            SizedBox(
                              width: 186,
                              height: 186,
                              child: AnimatedBuilder(
                                animation: _pulseController,
                                builder: (context, _) {
                                  return Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      for (final offset in [0.0, 0.33, 0.66])
                                        Builder(
                                          builder: (_) {
                                            final t =
                                                (_pulseController.value +
                                                    offset) %
                                                1.0;
                                            return Container(
                                              width: 78 + (t * 106),
                                              height: 78 + (t * 106),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: AppColors.primary
                                                      .withValues(
                                                        alpha: (1.0 - t) * 0.45,
                                                      ),
                                                  width: 1.5,
                                                ),
                                                color: AppColors.primary
                                                    .withValues(
                                                      alpha: (1.0 - t) * 0.16,
                                                    ),
                                              ),
                                            );
                                          },
                                        ),
                                      Container(
                                        width: 80,
                                        height: 80,
                                        decoration: BoxDecoration(
                                          gradient:
                                              AppColors.luxuryMetallicGradient,
                                          shape: BoxShape.circle,
                                          boxShadow: const [
                                            BoxShadow(
                                              color: AppColors.primaryGlow,
                                              blurRadius: 18,
                                              offset: Offset(0, 6),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.directions_car_filled_rounded,
                                          color: AppColors.primary,
                                          size: 36,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'Searching for Nearby Drivers...',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Connecting your ${widget.request.isOutstation ? 'Outstation' : 'Local'} ${widget.request.tripType} request to verified drivers',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.hint,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                value: state.progress,
                                minHeight: 7,
                                backgroundColor: AppColors.border,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppColors.primary,
                                ),
                              ),
                            ),
                          ] else ...[
                            Container(
                              width: 82,
                              height: 82,
                              decoration: const BoxDecoration(
                                color: AppColors.lightOrange,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.hourglass_bottom_rounded,
                                size: 40,
                                color: AppColors.darkOrange,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Still Finding Your Driver',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Your booking${widget.bookingId != null && widget.bookingId!.isNotEmpty ? ' (#${widget.bookingId})' : ''} is active in Pending status.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.hint,
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),

                          // Trip Route & Payment Card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.border),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.black.withValues(
                                    alpha: 0.04,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                _routeTimeline(),
                                const SizedBox(height: 14),
                                const Divider(
                                  height: 1,
                                  color: AppColors.border,
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    _infoChip(
                                      icon: Icons.route_rounded,
                                      label:
                                          '${widget.request.isOutstation ? 'Outstation' : 'Local'} • ${widget.request.tripType}',
                                      bgColor: AppColors.background,
                                      textColor: AppColors.textPrimary,
                                    ),
                                    const Spacer(),
                                    if (_displayAmount > 0)
                                      _infoChip(
                                        icon: _isOnlinePayment
                                            ? Icons.verified_rounded
                                            : Icons.payments_outlined,
                                        label: _isOnlinePayment
                                            ? '₹${_displayAmount.round()} Paid'
                                            : '₹${_displayAmount.round()} Cash',
                                        bgColor: _isOnlinePayment
                                            ? AppColors.lightGreen
                                            : AppColors.lightOrange,
                                        textColor: _isOnlinePayment
                                            ? AppColors.darkGreen
                                            : AppColors.darkOrange,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Bottom Action Dock
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.black.withValues(alpha: 0.05),
                          blurRadius: 12,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    child: isCancelled
                        ? SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () =>
                                  context.go(AppRoutes.main, extra: 0),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.black,
                                foregroundColor: AppColors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Go to Home',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                        : isTimedOut
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: isCancelling
                                          ? null
                                          : () => context.go(
                                              AppRoutes.main,
                                              extra: 1,
                                            ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: AppColors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'View in My Bookings',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: isCancelling
                                          ? null
                                          : () => context.go(
                                              AppRoutes.main,
                                              extra: 0,
                                            ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.black,
                                        foregroundColor: AppColors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Go to Home',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: isCancelling
                                          ? null
                                          : () {
                                              setState(() {
                                                _dismissedTimeoutBanner = false;
                                              });
                                              context.read<DriverSearchBloc>().add(
                                                const RetryDriverSearchEvent(),
                                              );
                                            },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.textPrimary,
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 13,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Search Again',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: isCancelling
                                          ? null
                                          : () => _confirmCancel(context),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.error,
                                        side: BorderSide(
                                          color: AppColors.error.withValues(
                                            alpha: 0.45,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 13,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: isCancelling
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppColors.error,
                                              ),
                                            )
                                          : const Text(
                                              'Cancel Ride',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: isCancelling
                                      ? null
                                      : () => context.go(
                                          AppRoutes.main,
                                          extra: 0,
                                        ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.textPrimary,
                                    side: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Go to Home',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: isCancelling
                                      ? null
                                      : () => _confirmCancel(context),
                                  icon: isCancelling
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.error,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                          color: AppColors.error,
                                        ),
                                  label: Text(
                                    isCancelling
                                        ? 'Cancelling...'
                                        : 'Cancel Ride',
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    side: BorderSide(
                                      color: AppColors.error.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _routeTimeline() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            const SizedBox(height: 4),
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: AppColors.secondary,
                shape: BoxShape.circle,
              ),
            ),
            Container(width: 2, height: 34, color: AppColors.border),
            const Icon(Icons.location_on, color: AppColors.error, size: 16),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pickup',
                style: TextStyle(fontSize: 11, color: AppColors.hint),
              ),
              const SizedBox(height: 2),
              Text(
                widget.request.pickupAddress ?? 'Pickup Location',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Drop-off',
                style: TextStyle(fontSize: 11, color: AppColors.hint),
              ),
              const SizedBox(height: 2),
              Text(
                widget.request.dropAddress ?? 'Drop Location',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoChip({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
