import 'package:equatable/equatable.dart';
import '../../../domain/entities/route_option_entity.dart';
import '../../../domain/entities/stopover_entity.dart';

enum AddStopoverStatus { initial, editing, confirmed }

class AddStopoverState extends Equatable {
  final String? originAddress;
  final double? originLat;
  final double? originLng;
  final String? destinationAddress;
  final double? destinationLat;
  final double? destinationLng;
  final List<StopoverEntity> stopovers;
  final AddStopoverStatus status;
  final List<RouteOptionEntity> routeOptions;
  final String? selectedRouteId;
  final List<RouteCoordinateEntity> activePolyline;
  final bool isLoadingRoutes;

  const AddStopoverState({
    this.originAddress,
    this.originLat,
    this.originLng,
    this.destinationAddress,
    this.destinationLat,
    this.destinationLng,
    this.stopovers = const [],
    this.status = AddStopoverStatus.initial,
    this.routeOptions = const [],
    this.selectedRouteId,
    this.activePolyline = const [],
    this.isLoadingRoutes = false,
  });

  RouteOptionEntity? get selectedRoute {
    if (selectedRouteId == null) return null;
    for (final option in routeOptions) {
      if (option.id == selectedRouteId) return option;
    }
    return null;
  }

  bool get hasOriginCoords => originLat != null && originLng != null;

  bool get hasDestinationCoords =>
      destinationLat != null && destinationLng != null;

  bool get hasOrigin =>
      originAddress != null && originAddress!.trim().isNotEmpty;

  bool get hasDestination =>
      destinationAddress != null && destinationAddress!.trim().isNotEmpty;

  bool get canConfirm => hasDestination;

  AddStopoverState copyWith({
    String? originAddress,
    double? originLat,
    double? originLng,
    String? destinationAddress,
    double? destinationLat,
    double? destinationLng,
    List<StopoverEntity>? stopovers,
    AddStopoverStatus? status,
    List<RouteOptionEntity>? routeOptions,
    String? selectedRouteId,
    List<RouteCoordinateEntity>? activePolyline,
    bool? isLoadingRoutes,
  }) {
    return AddStopoverState(
      originAddress: originAddress ?? this.originAddress,
      originLat: originLat ?? this.originLat,
      originLng: originLng ?? this.originLng,
      destinationAddress: destinationAddress ?? this.destinationAddress,
      destinationLat: destinationLat ?? this.destinationLat,
      destinationLng: destinationLng ?? this.destinationLng,
      stopovers: stopovers ?? this.stopovers,
      status: status ?? this.status,
      routeOptions: routeOptions ?? this.routeOptions,
      selectedRouteId: selectedRouteId ?? this.selectedRouteId,
      activePolyline: activePolyline ?? this.activePolyline,
      isLoadingRoutes: isLoadingRoutes ?? this.isLoadingRoutes,
    );
  }

  @override
  List<Object?> get props => [
    originAddress,
    originLat,
    originLng,
    destinationAddress,
    destinationLat,
    destinationLng,
    stopovers,
    status,
    routeOptions,
    selectedRouteId,
    activePolyline,
    isLoadingRoutes,
  ];
}
