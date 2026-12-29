// ignore_for_file: unnecessary_null_comparison

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/cache/charges_cache.dart';
import '../../../../../core/router/app_router.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/publish_location_field.dart';
import '../../../domain/entities/stopover_entity.dart';
import '../../bloc/flow/booking_flow_bloc.dart';
import '../../bloc/flow/booking_flow_event.dart';
import '../../bloc/flow/booking_flow_state.dart';
import 'step_duration.dart';
import 'step_schedule.dart';

class StepLocationVehicle extends StatefulWidget {
  const StepLocationVehicle({super.key});

  @override
  State<StepLocationVehicle> createState() => _StepLocationVehicleState();
}

class _StepLocationVehicleState extends State<StepLocationVehicle> {
  final TextEditingController _pickupController = TextEditingController();
  final TextEditingController _dropController = TextEditingController();

  @override
  void dispose() {
    _pickupController.dispose();
    _dropController.dispose();
    super.dispose();
  }

  double _calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const p = 0.017453292519943295; // Math.PI / 180
    final a =
        0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lon2 - lon1) * p)) /
            2;
    return 12742 * math.asin(math.sqrt(a)); // 2 * R; R = 6371 km
  }

  bool _areLocationsSame({
    String? originAddress,
    double? originLat,
    double? originLng,
    String? destinationAddress,
    double? destinationLat,
    double? destinationLng,
  }) {
    final normOrigin = (originAddress ?? '').trim().toLowerCase();
    final normDest = (destinationAddress ?? '').trim().toLowerCase();
    if (normOrigin.isNotEmpty &&
        normDest.isNotEmpty &&
        normOrigin == normDest) {
      return true;
    }
    if (originLat != null &&
        originLng != null &&
        destinationLat != null &&
        destinationLng != null) {
      final latDiff = (originLat - destinationLat).abs();
      final lngDiff = (originLng - destinationLng).abs();
      if (latDiff < 0.0003 && lngDiff < 0.0003) {
        return true;
      }
    }
    return false;
  }

  Future<void> _openAddStopover(
    BuildContext context, {
    String? originAddress,
    double? originLat,
    double? originLng,
    String? destinationAddress,
    double? destinationLat,
    double? destinationLng,
    List<StopoverEntity> stopovers = const [],
  }) async {
    if (_areLocationsSame(
      originAddress: originAddress,
      originLat: originLat,
      originLng: originLng,
      destinationAddress: destinationAddress,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
    )) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pickup and drop-off locations cannot be the same. Please select a different location.',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final flowState = context.read<BookingFlowBloc>().state;
    if (flowState.request.scheduleDate == null ||
        flowState.request.scheduleHour == null ||
        flowState.request.scheduleMinute == null) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select pickup date & time first'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (originLat != null &&
        originLng != null &&
        destinationLat != null &&
        destinationLng != null) {
      final activeCharges = flowState.charges ?? ChargesCache.instance.charges;
      final distanceLimit =
          activeCharges?.resolveDistanceLimitKm(
            isOutstation: flowState.request.isOutstation,
            tripType: flowState.request.tripType,
            scheduleHour: flowState.request.scheduleHour,
          ) ??
          0.0;
      final distance = _calculateDistance(
        originLat,
        originLng,
        destinationLat,
        destinationLng,
      );
      if (distanceLimit > 0 && distance > distanceLimit) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Distance (${distance.toStringAsFixed(1)} km) exceeds the maximum ${distanceLimit.toInt()} km limit for this trip. Please select a closer location or choose Outstation.',
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    final result = await context.push<Map<String, dynamic>>(
      AppRoutes.addStopover,
      extra: {
        'originAddress': originAddress,
        'originLat': originLat,
        'originLng': originLng,
        'destinationAddress': destinationAddress,
        'destinationLat': destinationLat,
        'destinationLng': destinationLng,
        'stopovers': stopovers,
      },
    );

    if (result != null && context.mounted) {
      final updatedOrigin = result['originAddress'] as String?;
      final updatedOriginLat = result['originLat'] as double?;
      final updatedOriginLng = result['originLng'] as double?;
      final updatedDest = result['destinationAddress'] as String?;
      final updatedDestLat = result['destinationLat'] as double?;
      final updatedDestLng = result['destinationLng'] as double?;
      final updatedStopovers =
          (result['stopovers'] as List<StopoverEntity>?) ?? const [];

      if (updatedOrigin != null) {
        _pickupController.text = updatedOrigin;
      }
      if (updatedDest != null) {
        _dropController.text = updatedDest;
      }

      context.read<BookingFlowBloc>().add(
        UpdateStopoversEvent(
          stopovers: updatedStopovers,
          pickupAddress: updatedOrigin,
          pickupLat: updatedOriginLat,
          pickupLng: updatedOriginLng,
          dropAddress: updatedDest,
          dropLat: updatedDestLat,
          dropLng: updatedDestLng,
        ),
      );
    }
  }

  void _swapLocations(BuildContext context, BookingFlowState state) {
    final pickupAddr = state.request.pickupAddress?.trim() ?? '';
    final dropAddr = state.request.dropAddress?.trim() ?? '';

    if (pickupAddr.isEmpty || dropAddr.isEmpty) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please select both pickup and drop-off locations to swap.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    _pickupController.text = dropAddr;
    _dropController.text = pickupAddr;

    if (state.request.stopovers.isNotEmpty) {
      context.read<BookingFlowBloc>().add(
        UpdateStopoversEvent(
          stopovers: state.request.stopovers.reversed.toList(),
          pickupAddress: dropAddr,
          pickupLat: state.request.dropLat,
          pickupLng: state.request.dropLng,
          dropAddress: pickupAddr,
          dropLat: state.request.pickupLat,
          dropLng: state.request.pickupLng,
        ),
      );
    } else {
      context.read<BookingFlowBloc>().add(
        UpdateLocationVehicleEvent(
          pickupAddress: dropAddr,
          pickupLat: state.request.dropLat,
          pickupLng: state.request.dropLng,
          dropAddress: pickupAddr,
          dropLat: state.request.pickupLat,
          dropLng: state.request.pickupLng,
        ),
      );
    }
  }

  void _onSelectJourneyType(
    BuildContext context,
    BookingFlowState state,
    String nextTripType,
  ) {
    final bool isOutstation = state.request.isOutstation;

    context.read<BookingFlowBloc>().add(
      UpdateTripTypeEvent(isOutstation: isOutstation, tripType: nextTripType),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BookingFlowBloc, BookingFlowState>(
      builder: (context, state) {
        if (_pickupController.text.isEmpty &&
            state.request.pickupAddress != null) {
          _pickupController.text = state.request.pickupAddress!;
        }
        if (_dropController.text.isEmpty && state.request.dropAddress != null) {
          _dropController.text = state.request.dropAddress!;
        }

        final bool isOutstation = state.request.isOutstation;
        final bool isRoundTrip = state.request.tripType.toLowerCase().contains(
          'round',
        );

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Step 1: Pickup Date & Time + Estimated Usage Duration
              const StepSchedule(),
              const SizedBox(height: 24),

              // Step 2: Journey Type Selection (One Way / Round Trip)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Journey Type',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isOutstation
                          ? Colors.orange.shade50
                          : Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isOutstation
                            ? Colors.orange.shade200
                            : Colors.teal.shade200,
                      ),
                    ),
                    child: Text(
                      isOutstation ? 'Outstation' : 'Local',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isOutstation
                            ? Colors.orange.shade900
                            : Colors.teal.shade900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildTripTypeCard(
                    title: 'One Way',
                    subtitle: isOutstation
                        ? 'Drop at destination'
                        : 'Single drop-off',
                    icon: Icons.near_me,
                    isSelected: !isRoundTrip,
                    onTap: () {
                      _onSelectJourneyType(context, state, 'One Way');
                    },
                  ),
                  const SizedBox(width: 12),
                  _buildTripTypeCard(
                    title: 'Round Trip',
                    subtitle: isOutstation
                        ? 'Return to origin'
                        : 'Return to pickup',
                    icon: Icons.sync_alt,
                    isSelected: isRoundTrip,
                    onTap: () {
                      _onSelectJourneyType(context, state, 'Round Trip');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Step 3: Rapido Style Unified Location Picker
              Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            // Timeline Indicators
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Column(
                                children: [
                                  const SizedBox(height: 16),
                                  const Icon(
                                    Icons.circle,
                                    color: Colors.green,
                                    size: 14,
                                  ),
                                  isRoundTrip
                                      ? Container(
                                          height: 48,
                                          alignment: Alignment.center,
                                          child: const Icon(
                                            Icons.swap_vert,
                                            color: Colors.grey,
                                            size: 20,
                                          ),
                                        )
                                      : Container(
                                          width: 2,
                                          height: 48,
                                          color: Colors.grey.shade300,
                                          margin: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                        ),
                                  const Icon(
                                    Icons.square,
                                    color: Colors.red,
                                    size: 14,
                                  ),
                                ],
                              ),
                            ),
                            // Text Fields
                            Expanded(
                              child: Column(
                                children: [
                                  PublishLocationField(
                                    label: 'Pickup Location',
                                    isPickup: true,
                                    title: 'Pickup Location',
                                    initialLat: state.request.pickupLat,
                                    initialLng: state.request.pickupLng,
                                    showLabel: false,
                                    showShadow: false,
                                    backgroundColor: Colors.transparent,
                                    hint: 'Search pickup location',
                                    controller: _pickupController,
                                    onChanged: (val) {},
                                    onAddressDetailsSelected: (details) {
                                      context.read<BookingFlowBloc>().add(
                                        UpdateLocationVehicleEvent(
                                          pickupAddress: details.shortAddress,
                                          pickupLat: details.lat,
                                          pickupLng: details.lng,
                                        ),
                                      );
                                    },
                                  ),
                                  Divider(
                                    height: 1,
                                    indent: 0,
                                    endIndent: 16,
                                    color: Colors.grey.shade300,
                                  ),
                                  PublishLocationField(
                                    label: isRoundTrip
                                        ? 'Drop Location & Return'
                                        : (isOutstation
                                              ? 'Destination'
                                              : 'Drop Location'),
                                    isPickup: false,
                                    title: isRoundTrip
                                        ? 'Drop Location & Return'
                                        : (isOutstation
                                              ? 'Destination'
                                              : 'Drop Location'),
                                    initialLat: state.request.dropLat,
                                    initialLng: state.request.dropLng,
                                    showLabel: false,
                                    showShadow: false,
                                    backgroundColor: Colors.transparent,
                                    hint: isRoundTrip
                                        ? 'Search drop & return location'
                                        : (isOutstation
                                              ? 'Search destination'
                                              : 'Search drop location'),
                                    controller: _dropController,
                                    onChanged: (val) {},
                                    onAddressDetailsSelected: (details) {
                                      if (state.request.scheduleDate == null ||
                                          state.request.scheduleHour == null ||
                                          state.request.scheduleMinute ==
                                              null) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).hideCurrentSnackBar();
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Please select pickup date & time first',
                                            ),
                                            backgroundColor: AppColors.error,
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                        _dropController.clear();
                                        return;
                                      }

                                      if (state.request.pickupLat != null &&
                                          state.request.pickupLng != null &&
                                          details.lat != null &&
                                          details.lng != null) {
                                        final distance = _calculateDistance(
                                          state.request.pickupLat!,
                                          state.request.pickupLng!,
                                          details.lat,
                                          details.lng,
                                        );
                                        final activeCharges =
                                            state.charges ??
                                            ChargesCache.instance.charges;
                                        final distanceLimit =
                                            activeCharges
                                                ?.resolveDistanceLimitKm(
                                                  isOutstation: state
                                                      .request
                                                      .isOutstation,
                                                  tripType:
                                                      state.request.tripType,
                                                  scheduleHour: state
                                                      .request
                                                      .scheduleHour,
                                                ) ??
                                            0.0;

                                        if (distanceLimit > 0 &&
                                            distance > distanceLimit) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).hideCurrentSnackBar();
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Distance (${distance.toStringAsFixed(1)} km) exceeds the maximum ${distanceLimit.toInt()} km limit for this trip. Please select a closer destination or choose Outstation.',
                                              ),
                                              backgroundColor: AppColors.error,
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                          _dropController.clear();
                                          return;
                                        }

                                        if (distance > 100 && !isOutstation) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Destination is more than 100km away. Please select Outstation for long distance trips.',
                                              ),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                          _dropController.clear();
                                          return;
                                        }
                                      }

                                      context.read<BookingFlowBloc>().add(
                                        UpdateLocationVehicleEvent(
                                          dropAddress: details.shortAddress,
                                          dropLat: details.lat,
                                          dropLng: details.lng,
                                        ),
                                      );

                                      Future<void>.delayed(
                                        const Duration(milliseconds: 120),
                                        () {
                                          if (!mounted) return;
                                          final latestRequest = this.context
                                              .read<BookingFlowBloc>()
                                              .state
                                              .request;
                                          _openAddStopover(
                                            this.context,
                                            originAddress:
                                                latestRequest.pickupAddress,
                                            originLat: latestRequest.pickupLat,
                                            originLng: latestRequest.pickupLng,
                                            destinationAddress:
                                                details.shortAddress,
                                            destinationLat: details.lat,
                                            destinationLng: details.lng,
                                            stopovers: latestRequest.stopovers,
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Material(
                        color: AppColors.white,
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: InkWell(
                          onTap: () => _swapLocations(context, state),
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Icon(
                              Icons.swap_vert_rounded,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (state.request.dropAddress != null &&
                  state.request.dropAddress!.isNotEmpty) ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => _openAddStopover(
                    context,
                    originAddress: state.request.pickupAddress,
                    originLat: state.request.pickupLat,
                    originLng: state.request.pickupLng,
                    destinationAddress: state.request.dropAddress,
                    destinationLat: state.request.dropLat,
                    destinationLng: state.request.dropLng,
                    stopovers: state.request.stopovers,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: state.request.stopovers.isNotEmpty
                            ? AppColors.primary.withValues(alpha: 0.4)
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.alt_route_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            state.request.stopovers.isEmpty
                                ? 'Add stopovers between origin & destination'
                                : 'Stopovers (${state.request.stopovers.length}): ${state.request.stopovers.map((s) => s.address).join(' → ')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: Colors.grey.shade600,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),

              // Step 4: Estimated Usage Duration
              const StepDuration(padding: EdgeInsets.zero),
              const SizedBox(height: 24),

              // Step 5: Car for Today
              const Text(
                'Car for Today',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () =>
                          _showCarEditDialog(context, state.request.carType),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.directions_car,
                                    color: Colors.green,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      state.request.carType.isEmpty
                                          ? 'Car Name'
                                          : state.request.carType,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.black54,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        _showTransmissionEditDialog(
                          context,
                          state.request.transmission,
                          state.request.vehicleCategory,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.settings,
                                    color: Colors.green,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      state.request.transmission.isEmpty
                                          ? 'Manual'
                                          : state.request.transmission,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.black54,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTripTypeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? Colors.green.shade50 : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? Colors.green : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.green : Colors.grey.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: isSelected ? Colors.white : Colors.black54,
                    ),
                  ),
                  Icon(
                    isSelected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: isSelected ? Colors.green : Colors.grey.shade400,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.green.shade900 : Colors.black87,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: isSelected ? Colors.green.shade700 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCarEditDialog(
    BuildContext context,
    String currentCarType,
  ) async {
    String name = currentCarType;
    String color = '';

    if (currentCarType.contains('(') && currentCarType.endsWith(')')) {
      final start = currentCarType.lastIndexOf('(');
      name = currentCarType.substring(0, start).trim();
      color = currentCarType
          .substring(start + 1, currentCarType.length - 1)
          .trim();
    }

    final TextEditingController nameController = TextEditingController(
      text: name,
    );
    final TextEditingController colorController = TextEditingController(
      text: color,
    );

    final String? newCar = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 24, right: 12),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Enter Car Details',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: Colors.black12),
                    const SizedBox(height: 16),
                    const Text(
                      'Car Name',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: nameController,
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 14,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        hintText: 'e.g. Honda City',
                        hintStyle: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.green),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Car Color',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: colorController,
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 14,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        hintText: 'e.g. White',
                        hintStyle: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.green),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        String finalName = nameController.text.trim();
                        String finalColor = colorController.text.trim();
                        if (finalName.isNotEmpty && finalColor.isNotEmpty) {
                          finalName = '$finalName ($finalColor)';
                        } else if (finalName.isEmpty) {
                          finalName = 'Hatchback';
                        }
                        Navigator.pop(context, finalName);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF101018),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        'Confirm',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Color(0xFF101018),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (newCar != null && newCar.isNotEmpty && context.mounted) {
      context.read<BookingFlowBloc>().add(
        UpdateLocationVehicleEvent(carType: newCar),
      );
    }
  }

  Future<void> _showTransmissionEditDialog(
    BuildContext context,
    String currentTransmission,
    String currentCategory,
  ) async {
    String transmission = currentTransmission.isEmpty
        ? 'Manual'
        : currentTransmission;
    String category = currentCategory.isEmpty ? 'Hatchback' : currentCategory;

    final result = await showDialog<Map<String, String>>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 24, right: 12),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Select Transmission & Car Type',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1, color: Colors.black12),
                        const SizedBox(height: 16),
                        const Text(
                          'Transmission',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _buildTransmissionPill(
                              title: 'Manual',
                              isSelected: transmission == 'Manual',
                              onTap: () =>
                                  setState(() => transmission = 'Manual'),
                            ),
                            const SizedBox(width: 12),
                            _buildTransmissionPill(
                              title: 'Automatic',
                              isSelected: transmission == 'Automatic',
                              onTap: () =>
                                  setState(() => transmission = 'Automatic'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Car Type',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildCarTypeCard(
                              title: 'Hatchback',
                              isSelected: category == 'Hatchback',
                              onTap: () =>
                                  setState(() => category = 'Hatchback'),
                            ),
                            _buildCarTypeCard(
                              title: 'Sedan',
                              isSelected: category == 'Sedan',
                              onTap: () => setState(() => category = 'Sedan'),
                            ),
                            _buildCarTypeCard(
                              title: 'SUV',
                              isSelected: category == 'SUV',
                              onTap: () => setState(() => category = 'SUV'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context, {
                              'transmission': transmission,
                              'category': category,
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF101018),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Text(
                            'Confirm',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Color(0xFF101018),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (result != null && context.mounted) {
      context.read<BookingFlowBloc>().add(
        UpdateLocationVehicleEvent(
          transmission: result['transmission'],
          vehicleCategory: result['category'],
        ),
      );
    }
  }

  Widget _buildTransmissionPill({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.green.shade50 : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? Colors.green.shade100 : Colors.grey.shade300,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isSelected)
                const Icon(Icons.check, color: Colors.green, size: 16),
              if (isSelected) const SizedBox(width: 4),
              Text(
                title,
                style: TextStyle(
                  color: isSelected ? Colors.black87 : Colors.black54,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCarTypeCard({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              height: 80,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: isSelected ? Colors.green.shade50 : Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected
                      ? Colors.green.shade100
                      : Colors.grey.shade200,
                ),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Icon(
                      Icons.directions_car,
                      size: 40,
                      color: isSelected ? Colors.green : Colors.grey.shade400,
                    ),
                  ),
                  if (isSelected)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? Colors.black87 : Colors.black54,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BookingTypeSwitch extends StatelessWidget {
  final bool isOutstation;
  final ValueChanged<bool> onChanged;

  const BookingTypeSwitch({
    super.key,
    required this.isOutstation,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!isOutstation),
      child: Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Stack(
          children: [
            // Sliding background
            AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              alignment: isOutstation
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                child: Container(
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 6,
                        spreadRadius: 1,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Labels
            Row(
              children: [
                Expanded(
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: TextStyle(
                        fontSize: 14,
                        color: isOutstation
                            ? Colors.grey.shade600
                            : Colors.black87,
                        fontWeight: isOutstation
                            ? FontWeight.w500
                            : FontWeight.w600,
                      ),
                      child: const Text('Local'),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: TextStyle(
                        fontSize: 14,
                        color: isOutstation
                            ? Colors.black87
                            : Colors.grey.shade600,
                        fontWeight: isOutstation
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                      child: const Text('Outstation'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class TripTypeTabBar extends StatelessWidget {
  final String selectedType;
  final ValueChanged<String> onChanged;

  const TripTypeTabBar({
    super.key,
    required this.selectedType,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildTab('One Way', Icons.trending_flat, selectedType == 'One Way'),
          _buildTab('Round Trip', Icons.sync_alt, selectedType == 'Round Trip'),
          _buildTab(
            'Outstation',
            Icons.edit_road,
            selectedType == 'Outstation',
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String title, IconData icon, bool isSelected) {
    return GestureDetector(
      onTap: () => onChanged(title),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isSelected ? Colors.green : Colors.black54,
            size: 24,
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.black87 : Colors.black54,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 3,
            width: 40,
            decoration: BoxDecoration(
              color: isSelected ? Colors.green : Colors.transparent,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
