import 'package:equatable/equatable.dart';
import 'stopover_entity.dart';

class RouteCoordinateEntity extends Equatable {
  final double lat;
  final double lng;

  const RouteCoordinateEntity({required this.lat, required this.lng});

  @override
  List<Object?> get props => [lat, lng];
}

class RouteOptionEntity extends Equatable {
  final String id;
  final String routeType;
  final String summary;
  final String distanceText;
  final String durationText;
  final List<RouteCoordinateEntity> polylinePoints;
  final List<StopoverEntity> suggestedStopovers;

  const RouteOptionEntity({
    required this.id,
    required this.routeType,
    required this.summary,
    required this.distanceText,
    required this.durationText,
    required this.polylinePoints,
    this.suggestedStopovers = const [],
  });

  @override
  List<Object?> get props => [
    id,
    routeType,
    summary,
    distanceText,
    durationText,
    polylinePoints,
    suggestedStopovers,
  ];
}
