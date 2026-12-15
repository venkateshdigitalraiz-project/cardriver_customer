import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/flow/booking_flow_bloc.dart';
import '../bloc/flow/booking_flow_state.dart';

class BookingMapPreview extends StatefulWidget {
  const BookingMapPreview({super.key});

  @override
  State<BookingMapPreview> createState() => _BookingMapPreviewState();
}

class _BookingMapPreviewState extends State<BookingMapPreview> {
  GoogleMapController? _mapController;

  void _updateMapBounds(BookingFlowState state) {
    if (_mapController == null) return;

    final req = state.request;
    final points = <LatLng>[
      if (req.pickupLat != null && req.pickupLng != null)
        LatLng(req.pickupLat!, req.pickupLng!),
      ...req.stopovers.map((s) => LatLng(s.lat, s.lng)),
      if (req.dropLat != null && req.dropLng != null)
        LatLng(req.dropLat!, req.dropLng!),
    ];

    if (points.length >= 2) {
      double minLat = points.first.latitude;
      double maxLat = points.first.latitude;
      double minLng = points.first.longitude;
      double maxLng = points.first.longitude;
      for (final p in points) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLng) minLng = p.longitude;
        if (p.longitude > maxLng) maxLng = p.longitude;
      }

      final bounds = LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      );

      _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 60.0),
      );
    } else if (points.length == 1) {
      _mapController!.animateCamera(CameraUpdate.newLatLng(points.first));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BookingFlowBloc, BookingFlowState>(
      listenWhen: (previous, current) {
        return previous.request.pickupLat != current.request.pickupLat ||
            previous.request.dropLat != current.request.dropLat ||
            previous.request.pickupLng != current.request.pickupLng ||
            previous.request.dropLng != current.request.dropLng ||
            previous.request.stopovers != current.request.stopovers;
      },
      listener: (context, state) {
        _updateMapBounds(state);
      },
      builder: (context, state) {
        final req = state.request;

        return GoogleMap(
          initialCameraPosition: CameraPosition(
            target: LatLng(req.pickupLat ?? 17.4156, req.pickupLng ?? 78.4347),
            zoom: 12,
          ),
          zoomControlsEnabled: false,
          myLocationButtonEnabled: false,
          scrollGesturesEnabled: false,
          markers: {
            if (req.pickupLat != null && req.pickupLng != null)
              Marker(
                markerId: const MarkerId('pickup'),
                position: LatLng(req.pickupLat!, req.pickupLng!),
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueBlue,
                ),
              ),
            for (int i = 0; i < req.stopovers.length; i++)
              Marker(
                markerId: MarkerId('stopover_$i'),
                position: LatLng(req.stopovers[i].lat, req.stopovers[i].lng),
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueOrange,
                ),
              ),
            if (req.dropLat != null && req.dropLng != null)
              Marker(
                markerId: const MarkerId('drop'),
                position: LatLng(req.dropLat!, req.dropLng!),
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueRed,
                ),
              ),
          },
          polylines: {
            if (req.pickupLat != null &&
                req.pickupLng != null &&
                req.dropLat != null &&
                req.dropLng != null)
              Polyline(
                polylineId: const PolylineId('route'),
                points: [
                  LatLng(req.pickupLat!, req.pickupLng!),
                  ...req.stopovers.map((s) => LatLng(s.lat, s.lng)),
                  LatLng(req.dropLat!, req.dropLng!),
                ],
                color: AppColors.primary,
                width: 4,
                patterns: [PatternItem.dash(20), PatternItem.gap(10)],
              ),
          },
          onMapCreated: (GoogleMapController controller) {
            _mapController = controller;
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted) {
                _updateMapBounds(state);
              }
            });
          },
        );
      },
    );
  }
}
