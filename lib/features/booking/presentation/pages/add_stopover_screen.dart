import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/place_address_utils.dart';
// import '../../domain/entities/route_option_entity.dart';
import '../../domain/entities/stopover_entity.dart';
import '../bloc/stopover/add_stopover_bloc.dart';
import '../bloc/stopover/add_stopover_event.dart';
import '../bloc/stopover/add_stopover_state.dart';

class AddStopoverScreen extends StatefulWidget {
  const AddStopoverScreen({super.key});

  @override
  State<AddStopoverScreen> createState() => _AddStopoverScreenState();
}

class _AddStopoverScreenState extends State<AddStopoverScreen> {
  // GoogleMapController? _mapController;

  // Future<void> _fitMapBounds(AddStopoverState state) async { ... }

  Future<void> _openDirectionsFromCurrentLocation(
    BuildContext context, {
    double? destLat,
    double? destLng,
    String? destAddress,
  }) async {
    String destination = '';
    if (destLat != null && destLng != null && destLat != 0.0 && destLng != 0.0) {
      destination = '$destLat,$destLng';
    } else if (destAddress != null && destAddress.trim().isNotEmpty) {
      destination = Uri.encodeComponent(destAddress.trim());
    }

    if (destination.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location details are not available'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    String originParam = '';
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final pos =
            await Geolocator.getLastKnownPosition() ??
            await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.medium,
                timeLimit: Duration(seconds: 4),
              ),
            );
        originParam = '&origin=${pos.latitude},${pos.longitude}';
      }
    } catch (_) {}

    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1$originParam&destination=$destination&travelmode=driving',
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open Google Maps'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<PlaceAddressDetails?> _pickLocation(
    BuildContext context, {
    required String title,
    required bool isPickup,
    double? initialLat,
    double? initialLng,
    String? initialAddress,
  }) {
    return context.push<PlaceAddressDetails>(
      AppRoutes.locationPickerMap,
      extra: {
        'initialLat': initialLat,
        'initialLng': initialLng,
        'title': title,
        'isPickup': isPickup,
        'initialAddress':
            (initialAddress != null && initialAddress.trim().isNotEmpty)
            ? initialAddress
            : null,
      },
    );
  }

  Future<void> _onEditOrigin(
    BuildContext context,
    AddStopoverState state,
  ) async {
    final result = await _pickLocation(
      context,
      title: 'Origin Location',
      isPickup: true,
      initialLat: state.originLat,
      initialLng: state.originLng,
      initialAddress: state.originAddress,
    );
    if (result != null && context.mounted) {
      context.read<AddStopoverBloc>().add(
        UpdateOriginLocationEvent(
          address: result.shortAddress,
          lat: result.lat,
          lng: result.lng,
        ),
      );
    }
  }

  Future<void> _onEditDestination(
    BuildContext context,
    AddStopoverState state,
  ) async {
    final result = await _pickLocation(
      context,
      title: 'Destination Location',
      isPickup: false,
      initialLat: state.destinationLat,
      initialLng: state.destinationLng,
      initialAddress: state.destinationAddress,
    );
    if (result != null && context.mounted) {
      context.read<AddStopoverBloc>().add(
        UpdateDestinationLocationEvent(
          address: result.shortAddress,
          lat: result.lat,
          lng: result.lng,
        ),
      );
    }
  }

  Future<void> _onAddStopover(
    BuildContext context,
    AddStopoverState state,
  ) async {
    final result = await _pickLocation(
      context,
      title: 'Add Stopover',
      isPickup: false,
      initialLat: state.destinationLat ?? state.originLat,
      initialLng: state.destinationLng ?? state.originLng,
    );
    if (result != null && context.mounted) {
      context.read<AddStopoverBloc>().add(
        AddStopoverLocationEvent(
          address: result.shortAddress,
          lat: result.lat,
          lng: result.lng,
          state: result.state,
        ),
      );
    }
  }

  Future<void> _onEditStopover(
    BuildContext context,
    int index,
    StopoverEntity stopover,
  ) async {
    final result = await _pickLocation(
      context,
      title: 'Stopover ${index + 1}',
      isPickup: false,
      initialLat: stopover.lat,
      initialLng: stopover.lng,
      initialAddress: stopover.address,
    );
    if (result != null && context.mounted) {
      context.read<AddStopoverBloc>().add(
        UpdateStopoverLocationEvent(
          index: index,
          address: result.shortAddress,
          lat: result.lat,
          lng: result.lng,
          state: result.state,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AddStopoverBloc, AddStopoverState>(
      listenWhen: (previous, current) =>
          previous.status != current.status &&
          current.status == AddStopoverStatus.confirmed,
      listener: (context, state) {
        if (state.status == AddStopoverStatus.confirmed) {
          context.pop(<String, dynamic>{
            'originAddress': state.originAddress,
            'originLat': state.originLat,
            'originLng': state.originLng,
            'destinationAddress': state.destinationAddress,
            'destinationLat': state.destinationLat,
            'destinationLng': state.destinationLng,
            'stopovers': state.stopovers,
          });
        }
      },
      builder: (context, state) {
        final selectedRoute = state.selectedRoute;
        final int totalStops = state.stopovers.length;

        return Scaffold(
          backgroundColor: AppColors.backgroundLight,
          appBar: AppBar(
            backgroundColor: AppColors.surfaceDark,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
              onPressed: () => context.pop(),
            ),
            title: const Text(
              'Plan Your Route',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 18,
                letterSpacing: 0.2,
              ),
            ),
            centerTitle: true,
          ),
          body: Column(
            children: [
              // Top Hero Summary Header
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.surfaceDark, AppColors.surfaceElevatedDark],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(26),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: AppColors.cardGlassGradientDark,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.cardBorderDark),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(13),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.primaryGlow,
                              blurRadius: 10,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.alt_route_rounded,
                          color: AppColors.textPrimaryLight,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              totalStops == 0
                                  ? 'Direct Trip • No Stopovers'
                                  : '$totalStops Stopover${totalStops > 1 ? 's' : ''} Added',
                              style: const TextStyle(
                                color: AppColors.textPrimaryDark,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              selectedRoute != null &&
                                      selectedRoute.distanceText.isNotEmpty
                                  ? 'Est. ${selectedRoute.distanceText} • ${selectedRoute.durationText}'
                                  : 'Add stops between your origin and destination',
                              style: const TextStyle(
                                color: AppColors.textSecondaryDark,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (totalStops > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.secondaryDark.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.info.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            '${totalStops + 2} Stops',
                            style: const TextStyle(
                              color: AppColors.info,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              /*
              // 1. Road Navigation Map Preview (Commented out for now)
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.30,
                width: double.infinity,
                child: GoogleMap(...),
              ),
              */

              // 2. Main Scrollable Route & Stopovers Card
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                  children: [
                    /*
                    // Select Route Type (Fastest & Alternative Routes) - Commented out for now
                    if (state.routeOptions.isNotEmpty) ...[
                      const Text('Select Route Type'),
                      ...
                    ],
                    */

                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'TRIP STOPS',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF6B7280),
                                  letterSpacing: 1.0,
                                ),
                              ),
                              Text(
                                'Tap any location to edit',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.grey.shade500,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // 1. Origin Location
                          _RouteStopTile(
                            indicator: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.success,
                                  width: 2,
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.success,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                            badgeColor: AppColors.darkGreen,
                            badgeBgColor: AppColors.lightGreen,
                            label: 'ORIGIN',
                            address: state.hasOrigin
                                ? state.originAddress!
                                : 'Select origin location',
                            isPlaceholder: !state.hasOrigin,
                            showConnectorBottom: true,
                            onTap: () => _onEditOrigin(context, state),
                            trailing: state.hasOrigin
                                ? _LocationMapButton(
                                    tooltip: 'Directions from current location to Origin',
                                    onTap: () => _openDirectionsFromCurrentLocation(
                                      context,
                                      destLat: state.originLat,
                                      destLng: state.originLng,
                                      destAddress: state.originAddress,
                                    ),
                                  )
                                : null,
                          ),

                          // 2. Manual Stopovers Between Origin and Destination
                          if (state.stopovers.isNotEmpty)
                            ReorderableListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              buildDefaultDragHandles: false,
                              itemCount: state.stopovers.length,
                              // ignore: deprecated_member_use
                              onReorder: (oldIndex, newIndex) {
                                context.read<AddStopoverBloc>().add(
                                  ReorderStopoverLocationEvent(
                                    oldIndex: oldIndex,
                                    newIndex: newIndex,
                                  ),
                                );
                              },
                              itemBuilder: (context, index) {
                                final stopover = state.stopovers[index];
                                return _RouteStopTile(
                                  key: ValueKey(stopover.id),
                                  indicator: Container(
                                    width: 24,
                                    height: 24,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF0EA5E9),
                                          AppColors.secondaryDark,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.secondaryDark
                                              .withValues(alpha: 0.35),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  badgeColor: const Color(0xFF0369A1),
                                  badgeBgColor: const Color(0xFFE0F2FE),
                                  label: 'STOPOVER ${index + 1}',
                                  address: stopover.state.isNotEmpty
                                      ? '${stopover.address}, ${stopover.state}'
                                      : stopover.address,
                                  showConnectorTop: true,
                                  showConnectorBottom: true,
                                  onTap: () =>
                                      _onEditStopover(context, index, stopover),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _LocationMapButton(
                                        tooltip:
                                            'Directions from current location to Stopover ${index + 1}',
                                        onTap: () =>
                                            _openDirectionsFromCurrentLocation(
                                              context,
                                              destLat: stopover.lat,
                                              destLng: stopover.lng,
                                              destAddress: stopover.address,
                                            ),
                                      ),
                                      const SizedBox(width: 6),
                                      if (state.stopovers.length > 1)
                                        ReorderableDragStartListener(
                                          index: index,
                                          child: Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: AppColors.surfaceElevatedLight,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Icon(
                                              Icons.drag_indicator_rounded,
                                              size: 18,
                                              color: AppColors.textSecondaryLight,
                                            ),
                                          ),
                                        ),
                                      const SizedBox(width: 6),
                                      InkWell(
                                        onTap: () {
                                          context.read<AddStopoverBloc>().add(
                                            RemoveStopoverLocationEvent(index),
                                          );
                                        },
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: AppColors.error
                                                .withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),

                          // 3. Destination Location
                          _RouteStopTile(
                            indicator: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppColors.error.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: AppColors.error,
                                  width: 2,
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: AppColors.error,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                            badgeColor: const Color(0xFFBE123C),
                            badgeBgColor: const Color(0xFFFFE4E6),
                            label: 'DESTINATION',
                            address: state.hasDestination
                                ? state.destinationAddress!
                                : 'Select destination location',
                            isPlaceholder: !state.hasDestination,
                            showConnectorTop: true,
                            onTap: () => _onEditDestination(context, state),
                            trailing: state.hasDestination
                                ? _LocationMapButton(
                                    tooltip:
                                        'Directions from current location to Destination',
                                    onTap: () =>
                                        _openDirectionsFromCurrentLocation(
                                          context,
                                          destLat: state.destinationLat,
                                          destLng: state.destinationLng,
                                          destAddress: state.destinationAddress,
                                        ),
                                  )
                                : null,
                          ),

                          const SizedBox(height: 10),

                          // Add City Button After Destination
                          _AddCityButton(
                            onTap: () => _onAddStopover(context, state),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Helpful Tip Banner
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blueGrey.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.blueGrey.shade100),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: Colors.blueGrey.shade600,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              totalStops > 1
                                  ? 'Use the drag handle to reorder your stopovers in the order you want to visit.'
                                  : 'Need to pick up someone or make a quick stop? Tap "Add Stopover" above.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.blueGrey.shade700,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom Confirm CTA
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: state.canConfirm
                            ? AppColors.primaryGradient
                            : null,
                        color: state.canConfirm
                            ? null
                            : AppColors.textDisabledLight,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: state.canConfirm
                            ? const [
                                BoxShadow(
                                  color: AppColors.primaryGlow,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: state.canConfirm
                              ? () {
                                  context.read<AddStopoverBloc>().add(
                                    const ConfirmStopoverEvent(),
                                  );
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: AppColors.textPrimaryLight,
                            disabledForegroundColor:
                                AppColors.textSecondaryLight,
                            disabledBackgroundColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                totalStops == 0
                                    ? 'Continue Without Stopover'
                                    : 'Confirm Route ($totalStops Stopover${totalStops > 1 ? 's' : ''})',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RouteStopTile extends StatelessWidget {
  final Widget indicator;
  final Color badgeColor;
  final Color badgeBgColor;
  final String label;
  final String address;
  final bool isPlaceholder;
  final bool showConnectorTop;
  final bool showConnectorBottom;
  final VoidCallback onTap;
  final Widget? trailing;

  const _RouteStopTile({
    super.key,
    required this.indicator,
    required this.badgeColor,
    required this.badgeBgColor,
    required this.label,
    required this.address,
    this.isPlaceholder = false,
    this.showConnectorTop = false,
    this.showConnectorBottom = false,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 32,
              child: Column(
                children: [
                  Expanded(
                    child: showConnectorTop
                        ? Container(width: 2, color: Colors.grey.shade300)
                        : const SizedBox.shrink(),
                  ),
                  indicator,
                  Expanded(
                    child: showConnectorBottom
                        ? Container(width: 2, color: Colors.grey.shade300)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBgColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: badgeColor,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: isPlaceholder
                                  ? FontWeight.w400
                                  : FontWeight.w600,
                              color: isPlaceholder
                                  ? Colors.grey.shade500
                                  : AppColors.textPrimary,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (trailing != null)
                      trailing!
                    else
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Icon(
                          Icons.edit_location_alt_outlined,
                          size: 17,
                          color: Colors.grey.shade600,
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
}

class _LocationMapButton extends StatelessWidget {
  final VoidCallback onTap;
  final String tooltip;

  const _LocationMapButton({
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.map_rounded, size: 16, color: AppColors.info),
                SizedBox(width: 4),
                Text(
                  'Map',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.info,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddCityButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddCityButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    const Color stopoverAccent = AppColors.secondaryDark;
    const Color stopoverBg = Color(0xFFE0F2FE);
    const Color stopoverBorder = Color(0xFF7DD3FC);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: stopoverBg.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: stopoverBorder, width: 1.3),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_circle_rounded,
              size: 20,
              color: stopoverAccent,
            ),
            SizedBox(width: 8),
            Text(
              'Add City',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0369A1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
