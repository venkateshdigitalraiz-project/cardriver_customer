import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api_logger.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/datasources/booking_remote_datasource.dart';
import '../../data/repositories/booking_repository_impl.dart';
import '../../domain/entities/booking_detail_entity.dart';
import '../../domain/usecases/get_booking_detail_usecase.dart';
import '../bloc/booking_detail/booking_detail_bloc.dart';
import '../bloc/booking_detail/booking_detail_event.dart';
import '../bloc/booking_detail/booking_detail_state.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/cache/charges_cache.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/socket_service.dart';
import '../../../tickets/data/datasources/tickets_remote_datasource.dart';
import '../../../tickets/data/repositories/tickets_repository_impl.dart';
import '../../../tickets/domain/usecases/create_support_ticket_usecase.dart';
import '../../../tickets/domain/usecases/get_tickets_usecase.dart';
import '../../../tickets/presentation/bloc/tickets_bloc.dart';
import '../../../tickets/presentation/bloc/tickets_event.dart';
import '../../../tickets/presentation/bloc/tickets_state.dart';

class BookingDetailsPage extends StatelessWidget {
  final String bookingId;
  final GetBookingDetailUseCase? getBookingDetailUseCase;

  const BookingDetailsPage({
    super.key,
    required this.bookingId,
    this.getBookingDetailUseCase,
  });

  @override
  Widget build(BuildContext context) {
    GetBookingDetailUseCase? useCase = getBookingDetailUseCase;
    if (useCase == null) {
      try {
        useCase = context.read<GetBookingDetailUseCase>();
      } catch (_) {
        final dio = createLoggedDio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 25),
            receiveTimeout: const Duration(seconds: 25),
          ),
        );
        final ds = BookingRemoteDataSourceImpl(dio: dio);
        final repo = BookingRepositoryImpl(remoteDataSource: ds);
        useCase = GetBookingDetailUseCase(repo);
      }
    }

    return BlocProvider(
      create: (context) =>
          BookingDetailBloc(getBookingDetailUseCase: useCase!)
            ..add(FetchBookingDetail(bookingId)),
      child: _BookingDetailsView(bookingId: bookingId),
    );
  }
}

class _BookingDetailsView extends StatefulWidget {
  final String bookingId;

  const _BookingDetailsView({required this.bookingId});

  @override
  State<_BookingDetailsView> createState() => _BookingDetailsViewState();
}

class _BookingDetailsViewState extends State<_BookingDetailsView> {
  StreamSubscription<TripCompletedSocketData>? _tripCompletedSub;
  StreamSubscription<BookingStatusUpdatedSocketData>? _bookingStatusSub;
  bool _hasShownReview = false;

  @override
  void initState() {
    super.initState();
    final socket = CustomerSocketService();
    _tripCompletedSub = socket.onTripCompleted.listen((data) {
      if (!mounted) return;
      if (data.bookingId.isNotEmpty && data.bookingId != widget.bookingId) {
        return;
      }
      context.read<BookingDetailBloc>().add(
        RefreshBookingDetail(widget.bookingId),
      );
      _openRateTripPage(
        bookingId: data.bookingId.isNotEmpty
            ? data.bookingId
            : widget.bookingId,
        driverName: data.driverName ?? '',
        totalAmount: data.totalAmount,
      );
    });

    _bookingStatusSub = socket.onBookingStatusUpdated.listen((data) {
      if (!mounted) return;
      if (data.bookingId.isNotEmpty && data.bookingId != widget.bookingId) {
        return;
      }
      context.read<BookingDetailBloc>().add(
        RefreshBookingDetail(widget.bookingId),
      );
      final status = data.bookingStatus.toLowerCase();
      if (status == 'completed' || status == 'trip_completed') {
        _openRateTripPage(
          bookingId: widget.bookingId,
          totalAmount: data.totalAmount,
        );
      }
    });
  }

  void _openRateTripPage({
    required String bookingId,
    String driverName = '',
    num? totalAmount,
  }) {
    if (_hasShownReview || bookingId.isEmpty || !mounted) return;
    _hasShownReview = true;

    String resolvedDriverName = driverName;
    String vehicleInfo = '';
    String tripInfo = '';
    final blocState = context.read<BookingDetailBloc>().state;
    if (blocState is BookingDetailLoaded) {
      final booking = blocState.booking;
      if (resolvedDriverName.isEmpty) {
        resolvedDriverName = booking.driverName;
      }
      vehicleInfo = booking.driverVehicle;
      tripInfo = '${booking.bookingMode} • ${booking.serviceType}';
    }

    context
        .pushNamed<bool>(
          AppRouteNames.rateTrip,
          extra: {
            'bookingId': bookingId,
            'driverName': resolvedDriverName,
            'vehicleInfo': vehicleInfo,
            'tripInfo': tripInfo,
            if (totalAmount != null) 'totalAmount': totalAmount,
          },
        )
        .then((rated) {
          if (rated == true && mounted) {
            context.read<BookingDetailBloc>().add(
              RefreshBookingDetail(widget.bookingId),
            );
          }
        });
  }

  @override
  void dispose() {
    _tripCompletedSub?.cancel();
    _bookingStatusSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Booking Details',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Refresh',
            onPressed: () {
              context.read<BookingDetailBloc>().add(
                RefreshBookingDetail(widget.bookingId),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<BookingDetailBloc, BookingDetailState>(
        builder: (context, state) {
          if (state is BookingDetailLoading || state is BookingDetailInitial) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: AppColors.primary),
                  const SizedBox(height: 16),
                  Text(
                    'Loading booking details...',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }

          if (state is BookingDetailError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 64,
                      color: Colors.red.shade400,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Failed to Load Details',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () {
                        context.read<BookingDetailBloc>().add(
                          FetchBookingDetail(widget.bookingId),
                        );
                      },
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Try Again'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (state is BookingDetailLoaded) {
            final booking = state.booking;
            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                context.read<BookingDetailBloc>().add(
                  RefreshBookingDetail(widget.bookingId),
                );
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top Overview Card
                    _buildOverviewCard(context, booking),
                    const SizedBox(height: 14),

                    // OTP Verification Ticket (if present and not completed/cancelled)
                    if (booking.startOtp.isNotEmpty &&
                        booking.statusGroup != 'Cancelled' &&
                        booking.statusGroup != 'Completed' &&
                        booking.bookingStatus.toLowerCase() !=
                            'trip_completed') ...[
                      _buildOtpTicket(context, booking.startOtp),
                      const SizedBox(height: 14),
                    ],

                    // Route & Location Timeline
                    _buildRouteSection(context, booking),
                    const SizedBox(height: 14),

                    // Driver Return Option / Trip Inclusion Card
                    if (booking.driverReturnOption.isNotEmpty ||
                        ((booking.serviceType.toLowerCase().contains(
                                  'outstation',
                                ) ||
                                booking.tripType.toLowerCase().contains(
                                  'outstation',
                                )) &&
                            (booking.tripType.toLowerCase().contains('round') ||
                                booking.returnDate != null ||
                                booking.tripType.toLowerCase().contains(
                                  'two_way',
                                )))) ...[
                      _buildDriverReturnOptionCard(booking),
                      const SizedBox(height: 14),
                    ],

                    // Driver Section
                    _buildDriverSection(context, booking),
                    const SizedBox(height: 14),

                    // Rate Driver Card (if trip completed)
                    if (booking.statusGroup == 'Completed' ||
                        booking.bookingStatus.toLowerCase() ==
                            'trip_completed') ...[
                      if (!booking.isUserRated) ...[
                        _buildRateDriverCard(context, booking),
                        const SizedBox(height: 14),
                      ] else ...[
                        _buildAlreadyRatedCard(context),
                        const SizedBox(height: 14),
                      ],
                    ],

                    // // Vehicle & Service Specifications
                    // _buildVehicleSection(context, booking),
                    // const SizedBox(height: 14),

                    // Itemized Fare Breakdown
                    _buildFareBreakdownSection(context, booking),
                    const SizedBox(height: 14),

                    // Timestamps & Meta Info
                    _buildMetaInfoSection(context, booking),
                    const SizedBox(height: 16),

                    // Raise Complaint / Support Ticket Card
                    _buildComplaintTicketCard(context, booking),
                    const SizedBox(height: 20),

                    // // Contextual Action Buttons
                    // _buildActionButtons(context, booking),
                  ],
                ),
              ),
            );
          }

          return const SizedBox();
        },
      ),
    );
  }

  Widget _buildDriverReturnOptionCard(BookingDetailEntity booking) {
    final bool isOutstation =
        booking.serviceType.toLowerCase().contains('outstation') ||
        booking.tripType.toLowerCase().contains('outstation');

    final bool isRoundTrip =
        booking.tripType.toLowerCase().contains('round') ||
        booking.returnDate != null ||
        booking.tripType.toLowerCase().contains('two_way') ||
        booking.tripType.toLowerCase().contains('twoway');

    List<String> options = List<String>.from(booking.driverReturnOption);
    if (options.isEmpty && (isOutstation && isRoundTrip)) {
      final cachedNote = ChargesCache
          .instance
          .charges
          ?.outstation
          .roundTrip
          .note
          .trim();
      final defaultNote = (cachedNote != null && cachedNote.isNotEmpty)
          ? cachedNote
          : 'inclusive with food and room';
      options = [defaultNote];
    }

    if (options.isEmpty) return const SizedBox.shrink();

    final String optionTitle = options.join(', ');
    final lowerTitle = optionTitle.toLowerCase();
    final bool isRapido =
        lowerTitle.contains('rapido') || lowerTitle.contains('bike');

    final bool isTripInclusionByText =
        lowerTitle.contains('food') ||
        lowerTitle.contains('room') ||
        lowerTitle.contains('inclusive') ||
        lowerTitle.contains('inclusion') ||
        lowerTitle.contains('allowance');

    final bool isOutstationRoundTrip =
        (isOutstation && isRoundTrip) || isTripInclusionByText;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isRapido ? AppColors.lightOrange : AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isRapido ? AppColors.premiumGold : AppColors.border,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isRapido ? AppColors.lightOrange : Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isRapido
                  ? Icons.two_wheeler_rounded
                  : (isOutstationRoundTrip
                        ? Icons.hotel_rounded
                        : (optionTitle.toLowerCase().contains('train')
                              ? Icons.train_rounded
                              : Icons.directions_bus_filled_rounded)),
              size: 20,
              color: isRapido ? AppColors.darkOrange : AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      isOutstationRoundTrip
                          ? 'TRIP INCLUSION'
                          : 'DRIVER RETURN CHARGES',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: isRapido ? AppColors.darkOrange : AppColors.hint,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isRapido
                            ? AppColors.darkOrange.withValues(alpha: 0.15)
                            : AppColors.textPrimary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Included',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: isRapido
                              ? const Color(0xFF92400E)
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  optionTitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isRapido
                        ? const Color(0xFF78350F)
                        : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewCard(BuildContext context, BookingDetailEntity booking) {
    final statusColor = _getStatusColor(booking.bookingStatus);
    final statusIcon = _getStatusIcon(booking.bookingStatus);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              border: Border(bottom: BorderSide(color: Color(0xFFEDF2F7))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.confirmation_number_outlined,
                      size: 16,
                      color: AppColors.hint,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '#${booking.displayBookingId}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: booking.id));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Booking ID ${booking.displayBookingId} copied',
                            ),
                            duration: const Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      child: const Icon(
                        Icons.copy_rounded,
                        size: 14,
                        color: AppColors.hint,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 13, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        booking.displayStatus,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Main Overview Details
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: AppColors.hint,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        DateFormat(
                          'EEEE, dd MMMM yyyy • hh:mm a',
                        ).format(booking.scheduledStartTime),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _buildPill(
                      icon: Icons.alt_route_rounded,
                      label: booking.displayTripType,
                      color: AppColors.textSecondary,
                      bgColor: AppColors.background,
                    ),
                    _buildPill(
                      icon: Icons.access_time_rounded,
                      label: '${booking.durationHours} Hours Duration',
                      color: AppColors.textSecondary,
                      bgColor: AppColors.background,
                    ),
                    _buildPill(
                      icon: Icons.directions_car_rounded,
                      label: booking.displayVehicle,
                      color: AppColors.textSecondary,
                      bgColor: AppColors.background,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpTicket(BuildContext context, String otp) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightOrange,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkOrange.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.lightOrange,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.premiumGold),
                  ),
                  child: const Icon(
                    Icons.lock_open_rounded,
                    color: AppColors.darkOrange,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'RIDE START OTP',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF92400E),
                          letterSpacing: 0.6,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Share with driver at pickup',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.darkOrange,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.premiumGold, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              otp,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF78350F),
                letterSpacing: 4.0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteSection(BuildContext context, BookingDetailEntity booking) {
    final dropTime = booking.scheduledStartTime.add(
      Duration(hours: booking.durationHours),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.route_rounded, size: 18, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                'Trip Route & Schedule',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Pickup
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2.0),
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.green.withValues(alpha: 0.15),
                    border: Border.all(color: Colors.green, width: 2.5),
                  ),
                  child: Center(
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'PICKUP POINT',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.green,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          DateFormat(
                            'hh:mm a',
                          ).format(booking.scheduledStartTime),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      booking.pickupLocation.address,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        height: 1.3,
                      ),
                    ),
                    if (booking.pickupLocation.hasCoordinates) ...[
                      const SizedBox(height: 4),
                      Text(
                        '📍 Coordinates: ${booking.pickupLocation.latitude!.toStringAsFixed(4)}, ${booking.pickupLocation.longitude!.toStringAsFixed(4)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          // Connector line
          Padding(
            padding: const EdgeInsets.only(left: 8.0, top: 4, bottom: 4),
            child: Container(
              height: 28,
              width: 2,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),

          // Drop
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2.0),
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: Colors.red.withValues(alpha: 0.15),
                    border: Border.all(color: Colors.red.shade700, width: 2.5),
                  ),
                  child: Center(
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(1),
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'DROP-OFF POINT',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.red.shade700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Est. ${DateFormat('hh:mm a').format(dropTime)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      booking.dropLocation.address.isNotEmpty
                          ? booking.dropLocation.address
                          : (booking.tripType.toLowerCase().contains('round')
                                ? 'Return to pickup location (${booking.durationHours} Hours Rental)'
                                : 'As directed by customer'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        height: 1.3,
                      ),
                    ),
                    if (booking.dropLocation.hasCoordinates) ...[
                      const SizedBox(height: 4),
                      Text(
                        '📍 Coordinates: ${booking.dropLocation.latitude!.toStringAsFixed(4)}, ${booking.dropLocation.longitude!.toStringAsFixed(4)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDriverSection(
    BuildContext context,
    BookingDetailEntity booking,
  ) {
    final isDriverAssigned = booking.isDriverAssigned;
    final isCancelled = booking.statusGroup == 'Cancelled';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.badge_outlined, size: 18, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                'Driver Partner Details',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (isCancelled) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.cancel_outlined,
                    color: AppColors.error,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      booking.cancellationReason.isNotEmpty
                          ? 'Cancelled: ${booking.cancellationReason}'
                          : 'This booking was cancelled.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (isDriverAssigned) ...[
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                  child: const Icon(
                    Icons.person,
                    size: 28,
                    color: AppColors.darkOrange,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              booking.driverName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: AppColors.info,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Phone: ${booking.driverMobile}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.hint,
                        ),
                      ),
                      if (booking.driverRating != null)
                        Text(
                          '★ ${booking.driverRating!.toStringAsFixed(1)} Rating',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkOrange,
                          ),
                        ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _callNumber(context, booking.driverMobile),
                  icon: const Icon(Icons.phone, size: 16),
                  label: const Text('Call'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.lightOrange,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.schedule_send_rounded,
                    size: 20,
                    color: AppColors.darkOrange,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Driver Assignment in Progress',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'A top-rated verified driver partner will be assigned shortly before your pickup time.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.darkOrange,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRateDriverCard(
    BuildContext context,
    BookingDetailEntity booking,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.5),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.star_rounded,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rate Your Trip & Driver',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'How was your ride with ${booking.driverName.isNotEmpty ? booking.driverName : 'your driver'}?',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? AppColors.hint : AppColors.hint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.star_rate_rounded, size: 18),
              label: const Text('Leave a Review'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: () {
                context
                    .pushNamed(
                      AppRouteNames.rateTrip,
                      extra: {
                        'bookingId': booking.id,
                        'driverName': booking.driverName,
                        'vehicleInfo': booking.driverVehicle,
                        'tripInfo':
                            '${booking.bookingMode} • ${booking.serviceType}',
                      },
                    )
                    .then((rated) {
                      if (rated == true && context.mounted) {
                        context.read<BookingDetailBloc>().add(
                          RefreshBookingDetail(booking.id),
                        );
                      }
                    });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlreadyRatedCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.secondary.withValues(alpha: 0.3)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_rounded,
            color: AppColors.secondary,
            size: 18,
          ),
          SizedBox(width: 8),
          Text(
            'Trip Rated • Thank you for your feedback!',
            style: TextStyle(
              color: AppColors.secondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // Widget _buildVehicleSection(
  //   BuildContext context,
  //   BookingDetailEntity booking,
  // ) {
  //   return Container(
  //     padding: const EdgeInsets.all(16),
  //     decoration: BoxDecoration(
  //       color: Colors.white,
  //       borderRadius: BorderRadius.circular(16),
  //       border: Border.all(color: AppColors.border),
  //       boxShadow: [
  //         BoxShadow(
  //           color: AppColors.textPrimary.withValues(alpha: 0.03),
  //           blurRadius: 8,
  //           offset: const Offset(0, 2),
  //         ),
  //       ],
  //     ),
  //     child: Column(
  //       crossAxisAlignment: CrossAxisAlignment.start,
  //       children: [
  //         const Row(
  //           children: [
  //             Icon(
  //               Icons.directions_car_filled_outlined,
  //               size: 18,
  //               color: AppColors.primary,
  //             ),
  //             SizedBox(width: 8),
  //             Text(
  //               'Vehicle Specifications',
  //               style: TextStyle(
  //                 fontSize: 15,
  //                 fontWeight: FontWeight.w800,
  //                 color: AppColors.textPrimary,
  //               ),
  //             ),
  //           ],
  //         ),
  //         const SizedBox(height: 14),
  //         _buildItemRow('Vehicle Type', booking.vehicleType.toUpperCase()),
  //         _buildItemRow('Transmission', booking.transmission.toUpperCase()),
  //         _buildItemRow(
  //           'Ownership',
  //           booking.vehicleOwnership.replaceAll('_', ' ').toUpperCase(),
  //         ),
  //         if (booking.vehicleNumber.isNotEmpty)
  //           _buildItemRow('Vehicle Number', booking.vehicleNumber),
  //         //   _buildItemRow('Passengers', '${booking.numberOfPassengers} Passenger(s)'),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildFareBreakdownSection(
    BuildContext context,
    BookingDetailEntity booking,
  ) {
    final isPaid = booking.paymentStatus.toLowerCase() == 'paid';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.receipt_long_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Fare Breakdown',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isPaid ? Colors.green.shade50 : Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isPaid
                        ? Colors.green.shade300
                        : Colors.amber.shade300,
                  ),
                ),
                child: Text(
                  isPaid ? 'PAID' : 'PAYMENT PENDING',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isPaid
                        ? Colors.green.shade700
                        : Colors.amber.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildFareRow('Base Rental Amount', '₹${booking.baseAmount.round()}'),
          if (booking.driverFee > 0)
            _buildFareRow('Driver Fee', '₹${booking.driverFee.round()}'),
          if (booking.extraKmAmount > 0)
            _buildFareRow(
              'Extra Km Charges',
              '₹${booking.extraKmAmount.round()}',
            ),
          if (booking.driverAllowance > 0)
            _buildFareRow(
              'Driver Allowance',
              '₹${booking.driverAllowance.round()}',
            ),
          if (booking.platformFee > 0)
            _buildFareRow(
              'Platform Convenience Fee',
              '₹${booking.platformFee.round()}',
            ),
          _buildFareRow('Taxes & GST', '₹${booking.taxAmount.round()}'),
          if (booking.discountAmount > 0)
            _buildFareRow(
              'Special Discount',
              '-₹${booking.discountAmount.round()}',
              isDiscount: true,
            ),
          const SizedBox(height: 6),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Amount',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '₹${booking.totalAmount.round()}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final method = booking.paymentMethod.trim().toLowerCase();
              final isCash = method == 'cash' || method == 'cod';
              final label = isCash
                  ? 'Cash Payment'
                  : (method.isEmpty || method == 'online'
                        ? 'Online Payment'
                        : 'Online Payment (${booking.paymentMethod.toUpperCase()})');
              final accentColor = isCash
                  ? Colors.green.shade700
                  : Colors.blue.shade700;
              final bgColor = isCash
                  ? Colors.green.shade50
                  : Colors.blue.shade50;
              final borderColor = isCash
                  ? Colors.green.shade200
                  : Colors.blue.shade200;

              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(
                      isCash
                          ? Icons.payments_outlined
                          : Icons.credit_card_rounded,
                      size: 18,
                      color: accentColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Payment Mode: $label',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: accentColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMetaInfoSection(
    BuildContext context,
    BookingDetailEntity booking,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Trip Information & Notes',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          _buildItemRow(
            'Booked At',
            DateFormat('MMM dd, yyyy • hh:mm a').format(booking.createdAt),
          ),
          _buildItemRow('Service Mode', booking.bookingMode.toUpperCase()),
          _buildItemRow(
            'Payment Mode',
            booking.paymentMethod.trim().toLowerCase() == 'cash' ||
                    booking.paymentMethod.trim().toLowerCase() == 'cod'
                ? 'Cash Payment'
                : 'Online Payment',
          ),
          if (booking.driverArrivedAt != null)
            _buildItemRow(
              'Driver Arrived',
              DateFormat(
                'MMM dd, yyyy • hh:mm a',
              ).format(booking.driverArrivedAt!),
            ),
          if (booking.tripStartedAt != null)
            _buildItemRow(
              'Trip Started',
              DateFormat(
                'MMM dd, yyyy • hh:mm a',
              ).format(booking.tripStartedAt!),
            ),
          if (booking.tripCompletedAt != null)
            _buildItemRow(
              'Trip Completed',
              DateFormat(
                'MMM dd, yyyy • hh:mm a',
              ).format(booking.tripCompletedAt!),
            ),
          if (booking.userNotes.isNotEmpty)
            _buildItemRow('Special Instructions', booking.userNotes),
        ],
      ),
    );
  }

  // Widget _buildActionButtons(
  //   BuildContext context,
  //   BookingDetailEntity booking,
  // ) {
  //   final isDriverAssigned = booking.isDriverAssigned;
  //   final isFinished =
  //       booking.statusGroup == 'Completed' ||
  //       booking.statusGroup == 'Cancelled';

  //   return Row(
  //     children: [
  //       if (isDriverAssigned)
  //         Expanded(
  //           child: ElevatedButton.icon(
  //             onPressed: () => _callNumber(context, booking.driverMobile),
  //             icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
  //             label: const Text('Call Driver'),
  //             style: ElevatedButton.styleFrom(
  //               backgroundColor: AppColors.secondary,
  //               foregroundColor: Colors.white,
  //               padding: const EdgeInsets.symmetric(vertical: 14),
  //               shape: RoundedRectangleBorder(
  //                 borderRadius: BorderRadius.circular(12),
  //               ),
  //               textStyle: const TextStyle(
  //                 fontSize: 14,
  //                 fontWeight: FontWeight.bold,
  //               ),
  //             ),
  //           ),
  //         )
  //       else if (isFinished)
  //         Expanded(
  //           child: ElevatedButton.icon(
  //             onPressed: () {
  //               context.push(
  //                 AppRoutes.bookingWizard,
  //                 extra: booking.serviceType.toLowerCase() == 'outstation'
  //                     ? 'Outstation'
  //                     : 'Local',
  //               );
  //             },
  //             icon: const Icon(Icons.refresh_rounded, size: 18),
  //             label: const Text('Book Again'),
  //             style: ElevatedButton.styleFrom(
  //               backgroundColor: AppColors.primary,
  //               foregroundColor: Colors.black,
  //               padding: const EdgeInsets.symmetric(vertical: 14),
  //               shape: RoundedRectangleBorder(
  //                 borderRadius: BorderRadius.circular(12),
  //               ),
  //               textStyle: const TextStyle(
  //                 fontSize: 14,
  //                 fontWeight: FontWeight.bold,
  //               ),
  //             ),
  //           ),
  //         )
  //       else
  //         Expanded(
  //           child: OutlinedButton.icon(
  //             onPressed: () => _showSupportDialog(context),
  //             icon: const Icon(Icons.headset_mic_rounded, size: 18),
  //             label: const Text('Need Help?'),
  //             style: OutlinedButton.styleFrom(
  //               foregroundColor: AppColors.textPrimary,
  //               side: const BorderSide(color: AppColors.border),
  //               padding: const EdgeInsets.symmetric(vertical: 14),
  //               shape: RoundedRectangleBorder(
  //                 borderRadius: BorderRadius.circular(12),
  //               ),
  //               textStyle: const TextStyle(
  //                 fontSize: 14,
  //                 fontWeight: FontWeight.bold,
  //               ),
  //             ),
  //           ),
  //         ),
  //     ],
  //   );
  // }

  Widget _buildFareRow(String title, String amount, {bool isDiscount = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 13, color: AppColors.hint),
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDiscount ? AppColors.secondary : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppColors.hint),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPill({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase().trim()) {
      case 'upcoming':
      case 'confirmed':
      case 'scheduled':
      case 'assigned':
      case 'accepted':
        return AppColors.info; // Blue
      case 'in_progress':
      case 'in progress':
        return const Color(0xFF0D9488); // Teal
      case 'pending':
        return AppColors.darkOrange; // Amber
      case 'trip_completed':
      case 'completed':
      case 'finished':
        return AppColors.secondary; // Green
      case 'cancelled':
      case 'canceled':
      case 'rejected':
        return AppColors.error; // Red
      default:
        return AppColors.hint;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase().trim()) {
      case 'upcoming':
      case 'confirmed':
      case 'scheduled':
      case 'assigned':
      case 'accepted':
        return Icons.schedule_rounded;
      case 'in_progress':
      case 'in progress':
        return Icons.directions_car_filled_rounded;
      case 'pending':
        return Icons.hourglass_top_rounded;
      case 'trip_completed':
      case 'completed':
      case 'finished':
        return Icons.check_circle_rounded;
      case 'cancelled':
      case 'canceled':
      case 'rejected':
        return Icons.cancel_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }

  void _callNumber(BuildContext context, String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleanPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number not available')),
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: cleanPhone);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open dialer for $cleanPhone')),
        );
      }
    }
  }

  // void _showSupportDialog(BuildContext context) {
  //   showDialog(
  //     context: context,
  //     builder: (ctx) => AlertDialog(
  //       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  //       title: const Row(
  //         children: [
  //           Icon(Icons.headset_mic_rounded, color: AppColors.primary),
  //           SizedBox(width: 8),
  //           Text('Trip Support'),
  //         ],
  //       ),
  //       content: const Text(
  //         'Need help or have questions regarding this booking? Our 24/7 dedicated support team is here to help you.',
  //       ),
  //       actions: [
  //         TextButton(
  //           onPressed: () => Navigator.of(ctx).pop(),
  //           child: const Text('Close'),
  //         ),
  //         ElevatedButton.icon(
  //           onPressed: () {
  //             Navigator.of(ctx).pop();
  //             _callNumber(context, '1800-123-4567');
  //           },
  //           icon: const Icon(Icons.call, size: 16),
  //           label: const Text('Call Helpline'),
  //           style: ElevatedButton.styleFrom(
  //             backgroundColor: AppColors.primary,
  //             foregroundColor: Colors.black,
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildComplaintTicketCard(
    BuildContext context,
    BookingDetailEntity booking,
  ) {
    final displayBookingId = booking.bookingId.isNotEmpty
        ? booking.bookingId
        : booking.id;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white,
            AppColors.primaryLight.withValues(alpha: 0.55),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Need Help with this Ride?',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            displayBookingId,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          '24/7 Customer Support',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.hint,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Facing an issue with the driver, fare, or pickup? Raise a complaint ticket and our team will resolve it quickly.',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: () => _openComplaintTicketSheet(context, booking),
              icon: const Icon(
                Icons.confirmation_number_outlined,
                size: 18,
                color: Colors.white,
              ),
              label: const Text(
                'Raise Complaint Ticket',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openComplaintTicketSheet(
    BuildContext context,
    BookingDetailEntity booking,
  ) {
    final displayBookingId = booking.bookingId.isNotEmpty
        ? booking.bookingId
        : booking.id;
    final getTicketsUseCase = context.read<GetTicketsUseCase>();
    final createSupportTicketUseCase = context
        .read<CreateSupportTicketUseCase>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return BlocProvider<TicketsBloc>(
          create: (_) => TicketsBloc(
            getTicketsUseCase: getTicketsUseCase,
            createSupportTicketUseCase: createSupportTicketUseCase,
          ),
          child: _BookingComplaintBottomSheet(
            bookingId: displayBookingId,
            onSubmittedSuccess: (message) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(message),
                  backgroundColor: AppColors.secondary,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _BookingComplaintCategoryOption {
  final String label;
  final IconData icon;

  const _BookingComplaintCategoryOption(this.label, this.icon);
}

class _BookingComplaintBottomSheet extends StatefulWidget {
  final String bookingId;
  final ValueChanged<String>? onSubmittedSuccess;

  const _BookingComplaintBottomSheet({
    required this.bookingId,
    this.onSubmittedSuccess,
  });

  @override
  State<_BookingComplaintBottomSheet> createState() =>
      _BookingComplaintBottomSheetState();
}

class _BookingComplaintBottomSheetState
    extends State<_BookingComplaintBottomSheet> {
  static const List<_BookingComplaintCategoryOption> _categories = [
    _BookingComplaintCategoryOption(
      'Driver Support',
      Icons.support_agent_rounded,
    ),
    _BookingComplaintCategoryOption(
      'Driver Behavior',
      Icons.person_off_rounded,
    ),
    _BookingComplaintCategoryOption(
      'Driver Late / No-Show',
      Icons.timer_off_rounded,
    ),
    _BookingComplaintCategoryOption(
      'Fare & Payment',
      Icons.account_balance_wallet_rounded,
    ),
    _BookingComplaintCategoryOption(
      'Route / Pickup Issue',
      Icons.wrong_location_rounded,
    ),
    _BookingComplaintCategoryOption('Safety & Emergency', Icons.shield_rounded),
    _BookingComplaintCategoryOption('Other', Icons.help_outline_rounded),
  ];

  static const List<String> _priorities = ['Normal', 'High', 'Urgent'];

  String _selectedCategory = 'Driver Support';
  String _selectedPriority = 'Normal';
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  String? _subjectError;
  String? _messageError;
  String? _apiError;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    final subject = _subjectController.text.trim();
    final message = _messageController.text.trim();
    final bookingId = widget.bookingId.trim();

    setState(() {
      _subjectError = subject.isEmpty ? 'Please enter a subject' : null;
      _messageError = message.isEmpty ? 'Please enter your message' : null;
      _apiError = null;
    });
    if (_subjectError != null || _messageError != null) return;

    context.read<TicketsBloc>().add(
      CreateSupportTicketEvent(
        category: _selectedCategory,
        subject: subject,
        message: message,
        bookingId: bookingId.isEmpty ? null : bookingId,
        priority: _selectedPriority,
      ),
    );
  }

  Color _priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'normal':
        return AppColors.secondary;
      case 'high':
        return AppColors.error;
      case 'urgent':
        return const Color(0xFF9333EA);
      default:
        return AppColors.primary;
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData prefixIcon,
    String? errorText,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
      errorText: errorText,
      prefixIcon: Icon(prefixIcon, color: AppColors.primary, size: 20),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border.withValues(alpha: 0.85)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error),
      ),
    );
  }

  Widget _buildLabel(String text, {bool required = false}) {
    return Row(
      children: [
        Text(
          text,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (required)
          const Text(
            ' *',
            style: TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TicketsBloc, TicketsState>(
      listenWhen: (previous, current) =>
          (current.submitSuccessMessage != null &&
              previous.submitSuccessMessage != current.submitSuccessMessage) ||
          (current.errorMessage != null &&
              previous.errorMessage != current.errorMessage),
      listener: (context, state) {
        if (state.submitSuccessMessage != null) {
          Navigator.of(context).pop();
          widget.onSubmittedSuccess?.call(state.submitSuccessMessage!);
        } else if (state.errorMessage != null) {
          setState(() {
            _apiError = state.errorMessage;
          });
        }
      },
      builder: (context, state) {
        final isSubmitting = state.isSubmitting;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 10,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primaryLight,
                        AppColors.primaryLight.withValues(alpha: 0.45),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Raise Support Ticket',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Share your issue and our team will help right away.',
                              style: TextStyle(
                                color: AppColors.hint,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _buildLabel('Category', required: true),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((cat) {
                    final isSelected = _selectedCategory == cat.label;
                    return InkWell(
                      onTap: () =>
                          setState(() => _selectedCategory = cat.label),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border.withValues(alpha: 0.9),
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.25,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              cat.icon,
                              size: 15,
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              cat.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                _buildLabel('Priority', required: true),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedPriority,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textSecondary,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.border.withValues(alpha: 0.85),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  items: _priorities.map((priority) {
                    final color = _priorityColor(priority);
                    return DropdownMenuItem<String>(
                      value: priority,
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            priority,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedPriority = value);
                    }
                  },
                ),
                const SizedBox(height: 16),
                _buildLabel('Subject', required: true),
                const SizedBox(height: 8),
                TextField(
                  controller: _subjectController,
                  onChanged: (_) {
                    if (_subjectError != null) {
                      setState(() => _subjectError = null);
                    }
                  },
                  decoration: _inputDecoration(
                    hint: 'e.g. Driver did not arrive at pickup',
                    prefixIcon: Icons.subject_rounded,
                    errorText: _subjectError,
                  ),
                ),
                const SizedBox(height: 16),
                _buildLabel('Message', required: true),
                const SizedBox(height: 8),
                TextField(
                  controller: _messageController,
                  maxLines: 4,
                  onChanged: (_) {
                    if (_messageError != null) {
                      setState(() => _messageError = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText:
                        'Please describe your issue in detail so we can resolve it quickly...',
                    hintStyle: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 13.5,
                    ),
                    errorText: _messageError,
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.border.withValues(alpha: 0.85),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                if (_apiError != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.error,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _apiError!,
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textSecondary,
                            side: BorderSide(
                              color: AppColors.border.withValues(alpha: 0.9),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.32),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: isSubmitting ? null : _handleSubmit,
                          icon: isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                          label: Text(
                            isSubmitting ? 'Submitting...' : 'Submit Ticket',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
