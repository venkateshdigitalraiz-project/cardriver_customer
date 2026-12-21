import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../../core/cache/charges_cache.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/socket_service.dart';
import '../../domain/usecases/get_home_data_usecase.dart';
import '../../../booking/domain/entities/charges_entity.dart';
import '../../../booking/domain/usecases/get_charges_usecase.dart';
import '../../domain/entities/home_banner_item.dart';
import '../bloc/home_bloc.dart';
import '../bloc/home_event.dart';
import '../bloc/home_state.dart';
import '../widgets/valet_event_booking_card.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    debugPrint('🏠 [HomePage] Initializing HomePage & setting up HomeBloc...');
    return BlocProvider(
      create: (ctx) {
        GetHomeDataUseCase? useCase;
        try {
          useCase = ctx.read<GetHomeDataUseCase>();
        } catch (_) {}

        // Ensure socket is connected once user lands on HomePage
        CustomerSocketService().connect();

        // Pre-fetch common charges with forceRefresh so latest admin values are loaded
        try {
          final getChargesUseCase = ctx.read<GetChargesUseCase>();
          getChargesUseCase(forceRefresh: true);
        } catch (e) {
          debugPrint('⚠️ [HomePage] Could not pre-fetch charges: $e');
        }

        debugPrint(
          '🚀 [HomePage] Dispatching LoadHomeDataRequested to fetch /api/user/home data',
        );
        return HomeBloc(getHomeDataUseCase: useCase)
          ..add(LoadHomeDataRequested());
      },
      child: const _HomePageView(),
    );
  }
}

class _HomePageView extends StatelessWidget {
  const _HomePageView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          debugPrint(
            '🔄 [HomePage] User triggered pull-to-refresh -> Reloading home data from API...',
          );
          context.read<HomeBloc>().add(LoadHomeDataRequested());
          await Future.delayed(const Duration(milliseconds: 600));
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Top Hero Section with integrated App Bar & overlay Location Card
              _buildHeroSection(context),
              const SizedBox(
                height: 52,
              ), // Space for the bottom half of the overlay card + gap
              // "For You" Staggered Grid
              // _buildStaggeredGrid(context),
              // const SizedBox(height: 24),
              _buildLocalOutstationSection(context),
              const SizedBox(height: 32),

              // Valet Event Booking Card with labeled sample fields & Add button
              _buildValetEventBookingSection(context),
              const SizedBox(height: 16),

              // Post for Driver Job Section (in the same modern style)
              _buildPostDriverJobSection(context),
              const SizedBox(height: 32),

              // "Suggestions" Carousel
              _buildSuggestionsSection(context),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSection(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        // Top Background Image / Gradient
        SizedBox(
          height: 260,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              BlocBuilder<HomeBloc, HomeState>(
                buildWhen: (prev, curr) => prev.heroBanners != curr.heroBanners,
                builder: (context, state) {
                  if (state.heroBanners.length == 1) {
                    return _HeroBannerImage(
                      imageUrl: state.heroBanners.first.imageUrl,
                    );
                  } else if (state.heroBanners.length > 1) {
                    return _HeroBannerCarousel(banners: state.heroBanners);
                  }
                  return const _HeroBannerImage();
                },
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Custom App Bar
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.drive_eta,
                                    color: AppColors.white,
                                    size: 16,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text.rich(
                                    TextSpan(
                                      text: 'Driver',
                                      style: AppTypography.titleMedium.copyWith(
                                        fontWeight: FontWeight.w900,
                                        height: 1,
                                        color: AppColors.card,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: ' on Hire',
                                          style: AppTypography.titleMedium
                                              .copyWith(
                                                fontWeight: FontWeight.w500,
                                                color: Colors.white70,
                                              ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'WhatsApp Helpline',
                                icon: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF25D366),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const FaIcon(
                                    FontAwesomeIcons.whatsapp,
                                    color: AppColors.card,
                                    size: 16,
                                  ),
                                ),
                                onPressed: () {
                                  context.read<HomeBloc>().add(
                                    OpenWhatsAppSupportEvent(),
                                  );
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                              const SizedBox(width: 12),
                              IconButton(
                                icon: const Icon(
                                  Icons.logout,
                                  color: AppColors.card,
                                ),
                                onPressed: () {
                                  context.go(AppRoutes.login);
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Floating Overlay Location Card (Overlays GIF and below card)
        Positioned(
          bottom: -36,
          left: 20,
          right: 20,
          child: _buildLocationCard(context),
        ),
      ],
    );
  }

  // User Current Location Card
  Widget _buildLocationCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.28),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: const BoxDecoration(
              color: AppColors.lightOrange,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.location_on_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '617, Kukatpally, Hyderabad',
                  style: AppTypography.labelMedium.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Telangana, 500072, India',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.hint,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Verified Drivers section containing attached Local and Outstation cards
  Widget _buildLocalOutstationSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Verified Drivers Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: AppColors.lightGreen,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    color: AppColors.secondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Professional & Police Verified Drivers',
                        style: AppTypography.labelLarge.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Experienced drivers for your safe journey',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.hint,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Attached Local and Outstation Cards
            Builder(
              builder: (context) {
                //   final charges = ChargesCache.instance.charges;
                // final localPrice =
                //     charges?.local.oneWay.morningHours.customerPrice ?? 0;
                // final outstationPrice =
                //     charges?.outstation.oneWay.customerPrice ?? 0;
                return Row(
                  children: [
                    // Local Card
                    Expanded(
                      child: _buildServiceOptionCard(
                        context: context,
                        title: 'Local',
                        // subtitle: localPrice > 0
                        //     ? 'Within city • From ₹${localPrice.round()}'
                        //     : 'Within city • Hourly driver',
                        icon: Icons.directions_car_filled_rounded,
                        primaryColor: AppColors.secondary,
                        bgColor: AppColors.lightGreen,
                        imagePath: 'assets/images/local.png',
                        onTap: () {
                          context.push(AppRoutes.bookingWizard, extra: 'Local');
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Outstation Card
                    Expanded(
                      child: _buildServiceOptionCard(
                        context: context,
                        title: 'Outstation',
                        // subtitle: outstationPrice > 0
                        //     ? 'Intercity • From ₹${outstationPrice.round()}'
                        //     : 'Intercity • Outstation driver',
                        icon: Icons.alt_route_rounded,
                        primaryColor: AppColors.primary,
                        bgColor: AppColors.lightOrange,
                        imagePath: 'assets/images/outstation.png',
                        onTap: () {
                          context.push(
                            AppRoutes.bookingWizard,
                            extra: 'Outstation',
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServiceOptionCard({
    required BuildContext context,
    required String title,
    // required String subtitle,
    required IconData icon,
    required Color primaryColor,
    required Color bgColor,
    required String imagePath,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: primaryColor.withValues(alpha: 0.15)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: primaryColor, size: 22),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: primaryColor.withValues(alpha: 0.6),
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: AppTypography.labelLarge.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 2),
            // Text(
            //   subtitle,
            //   style: AppTypography.bodySmall.copyWith(
            //     color: AppColors.hint,
            //     fontSize: 11,
            //   ),
            // ),
          ],
        ),
      ),
    );
  }

  Widget _buildValetEventBookingSection(BuildContext context) {
    return BlocBuilder<HomeBloc, HomeState>(
      builder: (context, state) {
        final hasBooking = state.valetBookingResponse != null;
        final bookingData = state.valetBookingResponse?.data;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.black.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: () => _openValetBookingBottomSheet(context),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      // Simple, clean circular service icon
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: const BoxDecoration(
                          color: AppColors.lightOrange,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.local_parking_rounded,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Clean Title and Subtitle
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Valet Event Booking',
                                    style: AppTypography.labelLarge.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                      fontSize: 15,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (hasBooking) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.lightGreen,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      bookingData?.bookingId ?? 'BOOKED',
                                      style: const TextStyle(
                                        color: AppColors.darkGreen,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            ValueListenableBuilder<ChargesEntity?>(
                              valueListenable: ChargesCache.instance.notifier,
                              builder: (context, liveCharges, _) {
                                final valetPrice =
                                    (liveCharges ??
                                            ChargesCache.instance.charges)
                                        ?.valetParking
                                        .customerPrice ??
                                    0;
                                return Text(
                                  hasBooking
                                      ? '${(bookingData?.eventName.isNotEmpty ?? false) ? bookingData!.eventName : "Valet Event"} • View details'
                                      : (valetPrice > 0
                                            ? 'Weddings & events • From ₹${valetPrice.round()}'
                                            : 'Weddings & corporate events'),
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.hint,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Professional action button
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.25),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              hasBooking ? 'View' : 'Book',
                              style: AppTypography.labelSmall.copyWith(
                                fontWeight: FontWeight.w900,
                                color: AppColors.white,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: AppColors.white,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _openValetBookingBottomSheet(BuildContext context) {
    final homeBloc = context.read<HomeBloc>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return BlocProvider.value(
          value: homeBloc,
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(modalContext).viewInsets.bottom,
            ),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(modalContext).size.height * 0.92,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
                      child: ValetEventBookingCard(isBottomSheet: true),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPostDriverJobSection(BuildContext context) {
    return BlocBuilder<HomeBloc, HomeState>(
      builder: (context, state) {
        final hasJob = state.driverJobResponse != null;
        final jobData = state.driverJobResponse?.data;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.black.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: () => context.push(AppRoutes.postJob),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      // Green circular icon badge matching DRIVONIX theme
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: const BoxDecoration(
                          color: AppColors.lightGreen,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.badge_rounded,
                          color: AppColors.secondary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Clean Title and Subtitle
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Post for Driver Job',
                                    style: AppTypography.labelLarge.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                      fontSize: 15,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (hasJob) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.lightGreen,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      jobData?.jobId ?? 'POSTED',
                                      style: const TextStyle(
                                        color: AppColors.darkGreen,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Builder(
                              builder: (context) {
                                final jobs =
                                    ChargesCache
                                        .instance
                                        .charges
                                        ?.permanentJobs ??
                                    const [];
                                int minSalary = 0;
                                for (final job in jobs) {
                                  if (job.monthlySalary > 0 &&
                                      (minSalary == 0 ||
                                          job.monthlySalary < minSalary)) {
                                    minSalary = job.monthlySalary;
                                  }
                                }
                                return Text(
                                  hasJob
                                      ? '${jobData?.jobTitle ?? "Job Requirement"} • Active'
                                      : (minSalary > 0
                                            ? 'Permanent or monthly driver • From ₹$minSalary/mo'
                                            : 'Permanent or monthly driver'),
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.hint,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Professional action button
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondary,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.secondary.withValues(
                                alpha: 0.25,
                              ),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              hasJob ? 'View' : 'Post',
                              style: AppTypography.labelSmall.copyWith(
                                fontWeight: FontWeight.w900,
                                color: AppColors.card,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: AppColors.card,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSuggestionsSection(BuildContext context) {
    return BlocBuilder<HomeBloc, HomeState>(
      buildWhen: (prev, curr) =>
          prev.middleBanners != curr.middleBanners ||
          prev.isLoadingHomeData != curr.isLoadingHomeData ||
          prev.currentBannerIndex != curr.currentBannerIndex,
      builder: (context, state) {
        final middleBanners = state.middleBanners;
        final count = middleBanners.isNotEmpty ? middleBanners.length : 3;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Suggestions',
                style: AppTypography.titleLarge.copyWith(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: PageView.builder(
                onPageChanged: (index) {
                  context.read<HomeBloc>().add(BannerPageChanged(index));
                },
                itemCount: count,
                itemBuilder: (context, index) {
                  if (middleBanners.isNotEmpty) {
                    final banner = middleBanners[index];
                    final fullImageUrl = ApiEndpoints.resolveImageUrl(
                      banner.imageUrl,
                    );

                    final hasText =
                        banner.title.trim().isNotEmpty ||
                        banner.subtitle.trim().isNotEmpty;

                    // If it's a full promotional banner image without title/subtitle text
                    if (!hasText && fullImageUrl.isNotEmpty) {
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.black.withValues(alpha: 0.08),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.network(
                                fullImageUrl,
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return Container(
                                    color: AppColors.lightOrange,
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              AppColors.primary,
                                            ),
                                      ),
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildDefaultSuggestionCard(
                                      context: context,
                                      title: 'Explore In-city',
                                      subtitle:
                                          'Across town, around the corner, and everywhere in between.',
                                    ),
                              ),
                              if (banner.actionUrl.isNotEmpty)
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () {
                                      context.push(
                                        AppRoutes.bookingWizard,
                                        extra: 'Local',
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    }

                    // Split card with text & banner image
                    return _buildSuggestionCardWithBanner(
                      context: context,
                      banner: banner,
                      fullImageUrl: fullImageUrl,
                    );
                  }

                  // Fallback to default card when banners are empty
                  return _buildDefaultSuggestionCard(
                    context: context,
                    title: 'Explore In-city',
                    subtitle:
                        'Across town, around the corner, and everywhere in between.',
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            // Pagination Dots
            if (count > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(count, (dotIndex) {
                  final isActive = dotIndex == state.currentBannerIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: isActive ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: isActive ? AppColors.primary : AppColors.border,
                    ),
                  );
                }),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSuggestionCardWithBanner({
    required BuildContext context,
    required HomeBannerItem banner,
    required String fullImageUrl,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        gradient: const LinearGradient(
          colors: [AppColors.lightOrange, AppColors.white],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            // Text Content
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    banner.title.isNotEmpty ? banner.title : 'Explore In-city',
                    style: AppTypography.titleLarge.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w900,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    banner.subtitle.isNotEmpty
                        ? banner.subtitle
                        : 'Across town, around the corner, and everywhere in between.',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.hint,
                      height: 1.4,
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () {
                      context.push(AppRoutes.bookingWizard, extra: 'Local');
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Book Now',
                        style: AppTypography.labelMedium.copyWith(
                          color: AppColors.card,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Illustration / Banner Image
            Expanded(
              flex: 4,
              child: Align(
                alignment: Alignment.centerRight,
                child: fullImageUrl.isNotEmpty
                    ? Image.network(
                        fullImageUrl,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.primary,
                                ),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) => Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          padding: const EdgeInsets.all(16),
                          child: const Icon(
                            Icons.location_city,
                            size: 60,
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(16),
                        child: const Icon(
                          Icons.location_city,
                          size: 60,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultSuggestionCard({
    required BuildContext context,
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        gradient: const LinearGradient(
          colors: [AppColors.lightOrange, AppColors.white],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: AppTypography.titleLarge.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.hint,
                      height: 1.4,
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () {
                      context.push(AppRoutes.bookingWizard, extra: 'Local');
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Book Now',
                        style: AppTypography.labelMedium.copyWith(
                          color: AppColors.card,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 4,
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(16),
                  child: const Icon(
                    Icons.location_city,
                    size: 60,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal scrolling hero banner carousel with infinite circular manual scrolling.
class _HeroBannerCarousel extends StatefulWidget {
  final List<HomeBannerItem> banners;

  const _HeroBannerCarousel({required this.banners});

  @override
  State<_HeroBannerCarousel> createState() => _HeroBannerCarouselState();
}

class _HeroBannerCarouselState extends State<_HeroBannerCarousel> {
  late final PageController _controller;
  static const int _kLoopFactor = 1000;

  @override
  void initState() {
    super.initState();
    final initialPage = widget.banners.isEmpty
        ? 0
        : widget.banners.length * _kLoopFactor;
    _controller = PageController(initialPage: initialPage);
  }

  @override
  void didUpdateWidget(covariant _HeroBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banners.length != widget.banners.length &&
        widget.banners.isNotEmpty) {
      final initialPage = widget.banners.length * _kLoopFactor;
      if (_controller.hasClients) {
        _controller.jumpToPage(initialPage);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) return const SizedBox.shrink();

    return PageView.builder(
      controller: _controller,
      physics: const BouncingScrollPhysics(),
      scrollDirection: Axis.horizontal,
      // Infinite circular scrolling: loops smoothly back to index 0 when reaching the end
      itemBuilder: (context, index) {
        final actualIndex = index % widget.banners.length;
        final banner = widget.banners[actualIndex];
        return _HeroBannerImage(imageUrl: banner.imageUrl);
      },
    );
  }
}

/// Renders hero banner images supporting any format (.png, .gif, .jpg, .jpeg, .webp)
/// smoothly with zero crashes, gapless playback, and graceful fallback.
class _HeroBannerImage extends StatelessWidget {
  final String? imageUrl;
  static const double _heroHeight = 260.0;

  const _HeroBannerImage({this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final rawUrl = imageUrl?.trim() ?? '';
    final resolvedUrl = ApiEndpoints.resolveImageUrl(rawUrl).trim();
    final uri = Uri.tryParse(resolvedUrl);
    final isValidUrl =
        resolvedUrl.isNotEmpty &&
        uri != null &&
        (uri.isScheme('http') || uri.isScheme('https'));

    if (!isValidUrl) {
      return _buildFallback();
    }

    return Container(
      width: double.infinity,
      height: _heroHeight,
      color: AppColors.black,
      child: Image.network(
        resolvedUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: _heroHeight,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) {
            return child;
          }
          return Container(
            width: double.infinity,
            height: _heroHeight,
            color: AppColors.black,
          );
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: double.infinity,
            height: _heroHeight,
            color: AppColors.black,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                    : null,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white54),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => _buildFallback(),
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      width: double.infinity,
      height: _heroHeight,
      color: AppColors.black,
      child: Image.asset(
        'assets/images/highway_cars_upward.gif',
        fit: BoxFit.cover,
        width: double.infinity,
        height: _heroHeight,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => Container(
          width: double.infinity,
          height: _heroHeight,
          color: AppColors.black,
        ),
      ),
    );
  }
}
/*in cardriver app and cardriver_customer both before API api must check date and time UTC formate . please update both projects */