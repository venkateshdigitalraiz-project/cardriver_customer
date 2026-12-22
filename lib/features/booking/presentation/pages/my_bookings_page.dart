import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api_logger.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/datasources/booking_remote_datasource.dart';
import '../../data/repositories/booking_repository_impl.dart';
import '../../domain/entities/booking_entity.dart';
import '../../domain/usecases/cancel_booking_usecase.dart';
import '../../domain/usecases/get_driver_bookings_usecase.dart';
import '../bloc/my_bookings/my_bookings_bloc.dart';
import '../bloc/my_bookings/my_bookings_event.dart';
import '../bloc/my_bookings/my_bookings_state.dart';
import '../../../main_navigation/presentation/bloc/navigation_bloc.dart';
import '../../../main_navigation/presentation/bloc/navigation_state.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/cache/charges_cache.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/socket_service.dart';

class MyBookingsPage extends StatelessWidget {
  final GetDriverBookingsUseCase? getDriverBookingsUseCase;
  final CancelBookingUseCase? cancelBookingUseCase;

  const MyBookingsPage({
    super.key,
    this.getDriverBookingsUseCase,
    this.cancelBookingUseCase,
  });

  @override
  Widget build(BuildContext context) {
    GetDriverBookingsUseCase? useCase = getDriverBookingsUseCase;
    CancelBookingUseCase? cancelUC = cancelBookingUseCase;

    if (useCase == null) {
      try {
        useCase = context.read<GetDriverBookingsUseCase>();
      } catch (_) {}
    }
    if (cancelUC == null) {
      try {
        cancelUC = context.read<CancelBookingUseCase>();
      } catch (_) {}
    }

    if (useCase == null || cancelUC == null) {
      final dio = createLoggedDio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 25),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
      final ds = BookingRemoteDataSourceImpl(dio: dio);
      final repo = BookingRepositoryImpl(remoteDataSource: ds);
      useCase ??= GetDriverBookingsUseCase(repo);
      cancelUC ??= CancelBookingUseCase(repo);
    }

    return BlocProvider(
      create: (context) => MyBookingsBloc(
        getDriverBookingsUseCase: useCase!,
        cancelBookingUseCase: cancelUC,
      )..add(
          const LoadMyBookings(
            page: 1,
            limit: 5,
            status: '',
            startDate: '',
            endDate: '',
            search: '',
          ),
        ),
      child: const _MyBookingsPageView(),
    );
  }
}

class _BookingStatusTab {
  final String label;
  final String apiStatus;

  const _BookingStatusTab({required this.label, required this.apiStatus});
}

class _MyBookingsPageView extends StatefulWidget {
  const _MyBookingsPageView();

  @override
  State<_MyBookingsPageView> createState() => _MyBookingsPageViewState();
}

class _MyBookingsPageViewState extends State<_MyBookingsPageView> {
  static const List<_BookingStatusTab> _statusTabs = [
    _BookingStatusTab(label: 'All', apiStatus: ''),
    _BookingStatusTab(label: 'Pending', apiStatus: 'pending'),
    _BookingStatusTab(label: 'Assigned', apiStatus: 'driver_assigned'),
    _BookingStatusTab(label: 'Reached', apiStatus: 'reached'),
    _BookingStatusTab(label: 'Trip Started', apiStatus: 'trip_started'),
    _BookingStatusTab(label: 'Completed', apiStatus: 'trip_completed'),
    _BookingStatusTab(label: 'Cancelled', apiStatus: 'cancelled'),
  ];

  int _selectedTabIndex = 0;
  StreamSubscription<TripCompletedSocketData>? _tripCompletedSub;
  StreamSubscription<BookingStatusUpdatedSocketData>? _bookingStatusSub;
  final Set<String> _shownCompletedTripIds = <String>{};

  _BookingStatusTab get _currentTab => _statusTabs[_selectedTabIndex];

  @override
  void initState() {
    super.initState();
    CustomerSocketService().connect();
    _tripCompletedSub = CustomerSocketService().onTripCompleted.listen((data) {
      debugPrint(
        '🏁 [MyBookingsPage] Socket "trip_completed" received -> '
        'bookingId=${data.bookingId}, '
        'message=${data.message}, '
        'totalAmount=${data.totalAmount}, '
        'actualDistance=${data.actualDistance}, '
        'tripStartedAt=${data.tripStartedAt}, '
        'tripCompletedAt=${data.tripCompletedAt}, '
        'driverId=${data.driverId}, '
        'driverName=${data.driverName}',
      );
      if (!mounted) return;
      if (data.bookingId.isNotEmpty &&
          _shownCompletedTripIds.contains(data.bookingId)) {
        return;
      }
      if (data.bookingId.isNotEmpty) {
        _shownCompletedTripIds.add(data.bookingId);
      }
      context.read<MyBookingsBloc>().add(
        RefreshMyBookings(
          limit: 5,
          status: _currentTab.apiStatus,
          startDate: '',
          endDate: '',
          search: '',
        ),
      );
      if (data.bookingId.isNotEmpty) {
        context
            .pushNamed<bool>(
              AppRouteNames.rateTrip,
              extra: {
                'bookingId': data.bookingId,
                'driverName': data.driverName ?? '',
                'totalAmount': data.totalAmount,
              },
            )
            .then((rated) {
              if (rated == true && mounted) {
                context.read<MyBookingsBloc>().add(
                  RefreshMyBookings(
                    limit: 5,
                    status: _currentTab.apiStatus,
                    startDate: '',
                    endDate: '',
                    search: '',
                  ),
                );
              }
            });
      }
    });
    _bookingStatusSub = CustomerSocketService().onBookingStatusUpdated.listen((
      data,
    ) {
      debugPrint(
        '🔄 [MyBookingsPage] Socket "booking:status_updated" received -> '
        'bookingId=${data.bookingId}, '
        'bookingStatus=${data.bookingStatus}, '
        'tripStartedAt=${data.tripStartedAt}, '
        'totalAmount=${data.totalAmount}',
      );
      if (!mounted) return;
      context.read<MyBookingsBloc>().add(
        RefreshMyBookings(
          limit: 5,
          status: _currentTab.apiStatus,
          startDate: '',
          endDate: '',
          search: '',
        ),
      );
    });
  }

  void _onTabSelected(int index) {
    if (_selectedTabIndex == index) return;
    setState(() {
      _selectedTabIndex = index;
    });
    context.read<MyBookingsBloc>().add(
      LoadMyBookings(
        page: 1,
        limit: 5,
        status: _statusTabs[index].apiStatus,
        startDate: '',
        endDate: '',
        search: '',
      ),
    );
  }

  @override
  void dispose() {
    _tripCompletedSub?.cancel();
    _bookingStatusSub?.cancel();
    super.dispose();
  }

  Widget _buildFilterChipsRow() {
    return Container(
      width: double.infinity,
      color: AppColors.backgroundLight,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: List.generate(_statusTabs.length, (index) {
            final tab = _statusTabs[index];
            final isSelected = _selectedTabIndex == index;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _onTabSelected(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.borderLight,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    tab.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: isSelected
                          ? AppColors.textPrimaryLight
                          : AppColors.textSecondaryLight,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
        title: const Text(
          'My Bookings',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,

        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.dividerLight, height: 1),
        ),
      ),
      body: Column(
        children: [
          _buildFilterChipsRow(),
          Expanded(
            child: _BookingsList(
              type: _currentTab.label,
              apiStatus: _currentTab.apiStatus,
            ),
          ),
        ],
      ),
    );

    try {
      final navBloc = context.read<NavigationBloc>();
      return BlocListener<NavigationBloc, NavigationState>(
        bloc: navBloc,
        listenWhen: (previous, current) => current.tabIndex == 1,
        listener: (context, navState) {
          if (navState.tabIndex == 1) {
            context.read<MyBookingsBloc>().add(
              RefreshMyBookings(
                status: _currentTab.apiStatus,
                startDate: '',
                endDate: '',
                search: '',
              ),
            );
          }
        },
        child: scaffold,
      );
    } catch (_) {
      return scaffold;
    }
  }
}

class _BookingsList extends StatefulWidget {
  final String type;
  final String apiStatus;

  const _BookingsList({required this.type, required this.apiStatus});

  @override
  State<_BookingsList> createState() => _BookingsListState();
}

class _BookingsListState extends State<_BookingsList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_isBottom) {
      context.read<MyBookingsBloc>().add(LoadMoreMyBookings());
    }
  }

  bool get _isBottom {
    if (!_scrollController.hasClients) return false;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    return currentScroll >= (maxScroll - 200);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MyBookingsBloc, MyBookingsState>(
      listenWhen: (previous, current) =>
          current is MyBookingsLoaded &&
          ((current.actionMessage != null &&
                  current.actionMessage!.isNotEmpty) ||
              (current.actionError != null &&
                  current.actionError!.isNotEmpty)),
      listener: (context, state) {
        if (state is MyBookingsLoaded) {
          if (state.actionMessage != null && state.actionMessage!.isNotEmpty) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.actionMessage!),
                backgroundColor: AppColors.secondary,
                behavior: SnackBarBehavior.floating,
              ),
            );
          } else if (state.actionError != null &&
              state.actionError!.isNotEmpty) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.actionError!),
                backgroundColor: AppColors.error,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      },
      builder: (context, state) {
        if (state is MyBookingsLoading || state is MyBookingsInitial) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        if (state is MyBookingsError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 60,
                    color: Colors.red.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Failed to load bookings',
                    style: AppTypography.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.message,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySmall.copyWith(
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () {
                      context.read<MyBookingsBloc>().add(
                        LoadMyBookings(
                          page: 1,
                          limit: 5,
                          status: widget.apiStatus,
                          startDate: '',
                          endDate: '',
                          search: '',
                        ),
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

        if (state is MyBookingsLoaded) {
          final filteredBookings = state.bookings;

          if (filteredBookings.isEmpty) {
            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                context.read<MyBookingsBloc>().add(
                  RefreshMyBookings(
                    status: widget.apiStatus,
                    startDate: '',
                    endDate: '',
                    search: '',
                  ),
                );
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 48,
                ),
                children: [_buildEmptyState(context, widget.type)],
              ),
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              context.read<MyBookingsBloc>().add(
                RefreshMyBookings(
                  status: widget.apiStatus,
                  startDate: '',
                  endDate: '',
                  search: '',
                ),
              );
            },
            child: ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount:
                  filteredBookings.length + (state.isLoadingMore ? 1 : 0),
              separatorBuilder: (context, index) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                if (index == filteredBookings.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16.0),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }

                final booking = filteredBookings[index];
                return _buildBookingCard(context, booking);
              },
            ),
          );
        }

        return const SizedBox();
      },
    );
  }

  Widget _buildEmptyState(BuildContext context, String type) {
    final normalized = type.toLowerCase();
    final isAll = normalized == 'all';
    final isPending = normalized == 'pending';
    final isAssigned = normalized == 'assigned';
    final isReached = normalized == 'reached';
    final isTripStarted = normalized == 'trip started';
    final isCompleted = normalized == 'completed';

    IconData emptyIcon;
    String title;
    String subtitle;

    if (isAll) {
      emptyIcon = Icons.calendar_month_outlined;
      title = 'No Bookings Found';
      subtitle =
          'You haven\'t made any driver bookings yet. Need a professional driver? Book in seconds!';
    } else if (isPending) {
      emptyIcon = Icons.hourglass_top_rounded;
      title = 'No Pending Bookings';
      subtitle =
          'You have no bookings waiting for driver assignment right now.';
    } else if (isAssigned) {
      emptyIcon = Icons.person_pin_circle_outlined;
      title = 'No Assigned Bookings';
      subtitle = 'Bookings with an assigned driver will appear here.';
    } else if (isReached) {
      emptyIcon = Icons.location_on_outlined;
      title = 'No Reached Bookings';
      subtitle =
          'Bookings where the driver has reached pickup will appear here.';
    } else if (isTripStarted) {
      emptyIcon = Icons.directions_car_filled_outlined;
      title = 'No Active Trips';
      subtitle = 'Your ongoing trips currently in progress will appear here.';
    } else if (isCompleted) {
      emptyIcon = Icons.task_alt_rounded;
      title = 'No Completed Rides';
      subtitle =
          'Your finished trips and trip invoices will appear here once your journeys conclude.';
    } else {
      emptyIcon = Icons.cancel_outlined;
      title = 'No Cancelled Rides';
      subtitle = 'You have not cancelled any driver bookings.';
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(emptyIcon, size: 54, color: AppColors.hint),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.hint,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {
              context.push(AppRoutes.bookingWizard, extra: 'Local');
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Book a Driver Partner'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingCard(BuildContext context, BookingEntity booking) {
    final statusColor = _getStatusColor(booking.status);
    final statusIcon = _getStatusIcon(booking.status);
    final isDriverAssigned =
        booking.driverName.isNotEmpty &&
        booking.driverName.toLowerCase() != 'unassigned' &&
        booking.driverMobile != 'N/A' &&
        booking.driverMobile.isNotEmpty;
    final isCancelled =
        booking.statusGroup.toLowerCase() == 'cancelled' ||
        booking.status.toLowerCase().contains('cancel');
    final isCompleted =
        booking.statusGroup.toLowerCase() == 'completed' ||
        booking.status.toLowerCase() == 'trip_completed' ||
        booking.status.toLowerCase().contains('completed');
    final isOutstation =
        booking.tripType.toLowerCase().contains('outstation') ||
        booking.serviceType.toLowerCase().contains('outstation');

    final displayTripType = _formatTripType(
      booking.tripType,
      booking.serviceType,
    );
    final shortBookingId = booking.id.length > 8
        ? booking.id.substring(booking.id.length - 8).toUpperCase()
        : booking.id.toUpperCase();

    final ribbonGradient = _getStatusGradient(booking.status);

    return Material(
      color: Color.alphaBlend(
        statusColor.withValues(alpha: 0.04),
        Colors.white,
      ),
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: statusColor.withValues(alpha: 0.45),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: statusColor.withValues(alpha: 0.09),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          onTap: () => _openBookingDetails(context, booking),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Status-Colored Gradient Ribbon (matching Driver TripPage)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: ribbonGradient,
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Booking ID Pill with copy icon
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: booking.id));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Booking ID #$shortBookingId copied'),
                            duration: const Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tag_rounded,
                              size: 14,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              shortBookingId,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.copy_rounded,
                              size: 12,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Status Pill with Icon
                    GestureDetector(
                      onTap: booking.status.toLowerCase().trim() == 'pending'
                          ? () => _confirmAndCancelBooking(context, booking)
                          : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              booking.status.toLowerCase().trim() == 'pending'
                                  ? Icons.cancel_rounded
                                  : statusIcon,
                              size: 13,
                              color:
                                  booking.status.toLowerCase().trim() ==
                                      'pending'
                                  ? AppColors.error
                                  : statusColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              booking.status.toLowerCase().trim() == 'pending'
                                  ? 'Cancelled'
                                  : booking.displayStatus,
                              style: TextStyle(
                                color:
                                    booking.status.toLowerCase().trim() ==
                                        'pending'
                                    ? AppColors.error
                                    : statusColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main Content Body
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Scheduled Date & Trip Category + OTP Box
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left: Date & Badges
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_rounded,
                                    size: 14,
                                    color: AppColors.hint,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      DateFormat(
                                        'EEE, dd MMM yyyy • hh:mm a',
                                      ).format(booking.scheduleDate),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  _buildTagChip(
                                    icon: isOutstation
                                        ? Icons.explore_outlined
                                        : Icons.near_me_outlined,
                                    label: displayTripType,
                                    color: AppColors.textSecondary,
                                    bgColor: AppColors.background,
                                  ),
                                  _buildTagChip(
                                    icon: Icons.access_time_rounded,
                                    label:
                                        '${booking.duration} ${isOutstation ? 'Days' : 'Hrs'}',
                                    color: AppColors.textSecondary,
                                    bgColor: AppColors.background,
                                  ),
                                  if (booking.driverVehicle.isNotEmpty &&
                                      booking.driverVehicle != 'DriveU Classic')
                                    _buildTagChip(
                                      icon: Icons.directions_car_rounded,
                                      label: booking.driverVehicle,
                                      color: AppColors.textSecondary,
                                      bgColor: AppColors.background,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        //  Right: START OTP Badge (if upcoming/pending and has OTP)
                        if (booking.startOtp.isNotEmpty &&
                            !isCancelled &&
                            !isCompleted &&
                            booking.status.toLowerCase() !=
                                'trip_completed') ...[
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.lightOrange,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.premiumGold,
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.lock_outline_rounded,
                                      size: 11,
                                      color: AppColors.darkOrange,
                                    ),
                                    SizedBox(width: 2),
                                    Text(
                                      'START OTP',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.darkOrange,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  booking.startOtp,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF78350F),
                                    letterSpacing: 2.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Route Timeline (Pickup -> Drop)
                    _buildRouteTimeline(booking, isOutstation),

                    // Driver Return Option / Trip Inclusion Card
                    if (booking.driverReturnOption.isNotEmpty ||
                        ((booking.serviceType.toLowerCase().contains(
                                  'outstation',
                                ) ||
                                booking.tripType.toLowerCase().contains(
                                  'outstation',
                                )) &&
                            (booking.tripType.toLowerCase().contains('round') ||
                                booking.tripType.toLowerCase().contains(
                                  'two_way',
                                )))) ...[
                      const SizedBox(height: 12),
                      _buildDriverReturnOptionCard(booking),
                    ],

                    const SizedBox(height: 14),

                    // Fare & Payment Info Row
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                booking.paymentStatus.toLowerCase() == 'paid'
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.account_balance_wallet_outlined,
                                size: 16,
                                color:
                                    booking.paymentStatus.toLowerCase() ==
                                        'paid'
                                    ? Colors.green.shade700
                                    : AppColors.hint,
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    booking.paymentStatus.toLowerCase() ==
                                            'paid'
                                        ? 'Paid • ${booking.paymentMethod.toUpperCase()}'
                                        : 'Payment ${booking.paymentStatus.toUpperCase()}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          booking.paymentStatus.toLowerCase() ==
                                              'paid'
                                          ? Colors.green.shade700
                                          : AppColors.hint,
                                    ),
                                  ),
                                  const Text(
                                    'Total Estimated Fare',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.hint,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Text(
                            '₹${booking.fare.round()}',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 12),

                    // Driver Section (Assigned vs Assigning Soon vs Completed/Cancelled)
                    _buildDriverSection(
                      context,
                      booking,
                      isDriverAssigned,
                      isCancelled,
                      isCompleted,
                    ),

                    const SizedBox(height: 12),

                    // Action Buttons Row
                    _buildCardActionButtons(
                      context,
                      booking,
                      isDriverAssigned,
                      isCancelled,
                      isCompleted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRouteTimeline(BookingEntity booking, bool isOutstation) {
    final hasDrop =
        booking.dropAddress != null && booking.dropAddress!.trim().isNotEmpty;
    final dropTime = isOutstation
        ? booking.scheduleDate.add(Duration(days: booking.duration))
        : booking.scheduleDate.add(Duration(hours: booking.duration));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Pickup Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2.0),
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.green.withValues(alpha: 0.15),
                    border: Border.all(color: Colors.green, width: 2),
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
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'PICKUP',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.green,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          DateFormat('hh:mm a').format(booking.scheduleDate),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      booking.pickupAddress.isNotEmpty
                          ? booking.pickupAddress
                          : 'Pickup location not specified',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Timeline connector
          Padding(
            padding: const EdgeInsets.only(left: 7.0),
            child: Container(
              height: 18,
              width: 2,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),

          // Drop Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2.0),
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: Colors.red.withValues(alpha: 0.15),
                    border: Border.all(color: Colors.red.shade700, width: 2),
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
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'DROP-OFF',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.red.shade700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Est. ${DateFormat('hh:mm a').format(dropTime)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasDrop
                          ? booking.dropAddress!
                          : (booking.tripType.toLowerCase().contains('round')
                                ? 'Return to pickup location (${booking.duration} ${isOutstation ? 'Days' : 'Hours'} rental)'
                                : 'As directed by customer'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: hasDrop
                            ? AppColors.textPrimary
                            : AppColors.hint,
                        fontStyle: hasDrop
                            ? FontStyle.normal
                            : FontStyle.italic,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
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
    BookingEntity booking,
    bool isDriverAssigned,
    bool isCancelled,
    bool isCompleted,
  ) {
    if (isCancelled) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFFCA5A5)),
        ),
        child: const Row(
          children: [
            Icon(Icons.cancel_outlined, size: 16, color: AppColors.error),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'This trip was cancelled.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.error,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (isCompleted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF86EFAC)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 16,
              color: AppColors.secondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isDriverAssigned
                    ? 'Completed by ${booking.driverName}'
                    : 'Ride completed successfully',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (isDriverAssigned) {
      return Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.primary.withValues(alpha: 0.2),
            child: const Icon(Icons.person, size: 22, color: AppColors.darkOrange),
          ),
          const SizedBox(width: 10),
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
                          fontSize: 13,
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
                      size: 14,
                      color: AppColors.info,
                    ),
                  ],
                ),
                Text(
                  'Driver Partner • ${booking.driverMobile}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.hint,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.phone, color: Colors.white, size: 18),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.secondary,
              padding: const EdgeInsets.all(8),
              minimumSize: const Size(36, 36),
            ),
            tooltip: 'Call Driver',
            onPressed: () => _callNumber(context, booking.driverMobile),
          ),
        ],
      );
    }

    // Driver not assigned yet (Upcoming / Pending)
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.lightOrange,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: const Row(
        children: [
          Icon(Icons.schedule_send_rounded, size: 16, color: AppColors.darkOrange),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Driver Assignment in Progress',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF92400E),
                  ),
                ),
                Text(
                  'Driver contact & vehicle details will appear before pickup.',
                  style: TextStyle(fontSize: 10, color: AppColors.darkOrange),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewDetailsButton(BuildContext context, BookingEntity booking) {
    return OutlinedButton.icon(
      onPressed: () => _openBookingDetails(context, booking),
      icon: const Icon(Icons.info_outline_rounded, size: 15),
      label: const Text('View Details'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(vertical: 9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildCardActionButtons(
    BuildContext context,
    BookingEntity booking,
    bool isDriverAssigned,
    bool isCancelled,
    bool isCompleted,
  ) {
    final normalizedStatus = booking.status.toLowerCase().trim();
    final isPending = normalizedStatus == 'pending';
    final isAssigned =
        normalizedStatus == 'driver_assigned' ||
        normalizedStatus == 'assigned' ||
        normalizedStatus == 'accepted' ||
        normalizedStatus == 'confirmed';
    final isReached =
        normalizedStatus == 'reached' ||
        normalizedStatus == 'driver_arrived' ||
        normalizedStatus == 'arrived';
    final isTripStarted =
        normalizedStatus == 'trip_started' ||
        normalizedStatus == 'started' ||
        normalizedStatus == 'in_progress' ||
        normalizedStatus == 'in progress';

    // 1. Pending: Show View Details
    if (isPending) {
      return SizedBox(
        width: double.infinity,
        child: _buildViewDetailsButton(context, booking),
      );
    }

    // 2. Assigned: Show View Details and Cancel
    if (isAssigned) {
      return Row(
        children: [
          Expanded(child: _buildViewDetailsButton(context, booking)),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _confirmAndCancelBooking(context, booking),
              icon: const Icon(Icons.cancel_outlined, size: 15),
              label: const Text('Cancel'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: Color(0xFFFCA5A5)),
                padding: const EdgeInsets.symmetric(vertical: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      );
    }

    // 3. Reached, 4. Trip Started, 5. Completed: Show only View Details
    if (isReached || isTripStarted || isCompleted) {
      return SizedBox(
        width: double.infinity,
        child: _buildViewDetailsButton(context, booking),
      );
    }

    // Cancelled: Show View Details
    if (isCancelled) {
      return SizedBox(
        width: double.infinity,
        child: _buildViewDetailsButton(context, booking),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: _buildViewDetailsButton(context, booking),
    );
  }

  Widget _buildTagChip({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  void _openBookingDetails(BuildContext context, BookingEntity booking) {
    final bookingIdToUse = booking.dbId.isNotEmpty ? booking.dbId : booking.id;
    context.push('${AppRoutes.bookingDetails}/$bookingIdToUse');
  }

  Widget _buildDriverReturnOptionCard(BookingEntity booking) {
    final bool isOutstation =
        booking.serviceType.toLowerCase().contains('outstation') ||
        booking.tripType.toLowerCase().contains('outstation');

    final bool isRoundTrip =
        booking.tripType.toLowerCase().contains('round') ||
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isRapido ? AppColors.lightOrange : AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isRapido ? AppColors.premiumGold : AppColors.border,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: isRapido ? AppColors.lightOrange : Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isRapido
                  ? Icons.two_wheeler_rounded
                  : (isOutstationRoundTrip
                        ? Icons.hotel_rounded
                        : (optionTitle.toLowerCase().contains('train')
                              ? Icons.train_rounded
                              : Icons.directions_bus_filled_rounded)),
              size: 18,
              color: isRapido
                  ? AppColors.darkOrange
                  : AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 10),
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
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: isRapido
                            ? AppColors.darkOrange
                            : AppColors.hint,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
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
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: isRapido
                              ? const Color(0xFF92400E)
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  optionTitle,
                  style: TextStyle(
                    fontSize: 13,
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

  List<Color> _getStatusGradient(String status) {
    switch (status.toLowerCase().trim()) {
      case 'upcoming':
      case 'confirmed':
      case 'scheduled':
      case 'assigned':
      case 'driver_assigned':
      case 'accepted':
        return const [AppColors.info, AppColors.info];
      case 'reached':
      case 'driver_arrived':
      case 'arrived':
        return const [Color(0xFF5B21B6), Color(0xFF7C3AED)];
      case 'in_progress':
      case 'in progress':
      case 'trip_started':
      case 'started':
        return const [Color(0xFF115E59), Color(0xFF0D9488)];
      case 'pending':
        return const [AppColors.darkOrange, AppColors.darkOrange];
      case 'trip_completed':
      case 'completed':
      case 'finished':
        return const [AppColors.darkGreen, AppColors.secondary];
      case 'cancelled':
      case 'canceled':
      case 'rejected':
        return const [Color(0xFF991B1B), AppColors.error];
      default:
        return const [AppColors.textSecondary, AppColors.hint];
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase().trim()) {
      case 'upcoming':
      case 'confirmed':
      case 'scheduled':
      case 'assigned':
      case 'driver_assigned':
      case 'accepted':
        return AppColors.info; // Modern Blue
      case 'reached':
      case 'driver_arrived':
      case 'arrived':
        return const Color(0xFF7C3AED); // Deep Purple
      case 'in_progress':
      case 'in progress':
      case 'trip_started':
      case 'started':
        return const Color(0xFF0D9488); // Teal
      case 'pending':
        return AppColors.darkOrange; // Amber
      case 'trip_completed':
      case 'completed':
      case 'finished':
        return AppColors.secondary; // Emerald Green
      case 'cancelled':
      case 'canceled':
      case 'rejected':
        return AppColors.error; // Rose Red
      default:
        return AppColors.hint; // Slate
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase().trim()) {
      case 'upcoming':
      case 'confirmed':
      case 'scheduled':
      case 'assigned':
      case 'driver_assigned':
      case 'accepted':
        return Icons.schedule_rounded;
      case 'reached':
      case 'driver_arrived':
      case 'arrived':
        return Icons.location_on_rounded;
      case 'in_progress':
      case 'in progress':
      case 'trip_started':
      case 'started':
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

  String _formatTripType(String tripType, String serviceType) {
    final raw = tripType.isNotEmpty ? tripType : serviceType;
    if (raw.isEmpty) return 'Local Ride';

    final cleaned = raw.replaceAll('_', ' ').trim();
    return cleaned
        .split(' ')
        .map((word) {
          if (word.isEmpty) return '';
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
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

  Future<void> _confirmAndCancelBooking(
    BuildContext context,
    BookingEntity booking,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelBookingDialog(bookingId: booking.id),
    );

    if (reason == null || reason.isEmpty || !context.mounted) return;

    final bookingCode = booking.id.isNotEmpty ? booking.id : booking.dbId;
    context.read<MyBookingsBloc>().add(
      CancelBookingRequested(
        bookingId: bookingCode,
        reason: reason,
        activeStatus: widget.apiStatus,
      ),
    );
  }
}

class _CancelBookingDialog extends StatefulWidget {
  final String bookingId;

  const _CancelBookingDialog({required this.bookingId});

  @override
  State<_CancelBookingDialog> createState() => _CancelBookingDialogState();
}

class _CancelBookingDialogState extends State<_CancelBookingDialog> {
  final TextEditingController _reasonController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      title: const Row(
        children: [
          Icon(Icons.cancel_rounded, color: AppColors.error),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cancel Booking',
              style: TextStyle(
                color: AppColors.textPrimaryLight,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Are you sure you want to cancel booking #${widget.bookingId}?',
            style: const TextStyle(
              color: AppColors.textSecondaryLight,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Reason for Cancellation',
            style: TextStyle(
              color: AppColors.textPrimaryLight,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _reasonController,
            maxLines: 3,
            minLines: 2,
            style: const TextStyle(
              color: AppColors.textPrimaryLight,
              fontSize: 13.5,
            ),
            onChanged: (_) {
              if (_errorText != null) {
                setState(() {
                  _errorText = null;
                });
              }
            },
            decoration: InputDecoration(
              hintText: 'e.g. Change of plans',
              hintStyle: const TextStyle(
                color: AppColors.textTertiaryLight,
                fontSize: 13,
              ),
              errorText: _errorText,
              filled: true,
              fillColor: AppColors.inputFillLight,
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.inputBorderLight),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primaryDark,
                  width: 1.4,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.error),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.error,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Keep',
            style: TextStyle(
              color: AppColors.textSecondaryLight,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            final text = _reasonController.text.trim();
            if (text.isEmpty) {
              setState(() {
                _errorText = 'Please enter a cancellation reason';
              });
              return;
            }
            Navigator.of(context).pop(text);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text(
            'Cancel Booking',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
