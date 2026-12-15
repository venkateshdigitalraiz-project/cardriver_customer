import 'package:equatable/equatable.dart';
import '../../../domain/entities/stopover_entity.dart';

abstract class AddStopoverEvent extends Equatable {
  const AddStopoverEvent();

  @override
  List<Object?> get props => [];
}

class InitializeStopoverEvent extends AddStopoverEvent {
  final String? originAddress;
  final double? originLat;
  final double? originLng;
  final String? destinationAddress;
  final double? destinationLat;
  final double? destinationLng;
  final List<StopoverEntity> initialStopovers;

  const InitializeStopoverEvent({
    this.originAddress,
    this.originLat,
    this.originLng,
    this.destinationAddress,
    this.destinationLat,
    this.destinationLng,
    this.initialStopovers = const [],
  });

  @override
  List<Object?> get props => [
    originAddress,
    originLat,
    originLng,
    destinationAddress,
    destinationLat,
    destinationLng,
    initialStopovers,
  ];
}

class UpdateOriginLocationEvent extends AddStopoverEvent {
  final String address;
  final double lat;
  final double lng;

  const UpdateOriginLocationEvent({
    required this.address,
    required this.lat,
    required this.lng,
  });

  @override
  List<Object?> get props => [address, lat, lng];
}

class UpdateDestinationLocationEvent extends AddStopoverEvent {
  final String address;
  final double lat;
  final double lng;

  const UpdateDestinationLocationEvent({
    required this.address,
    required this.lat,
    required this.lng,
  });

  @override
  List<Object?> get props => [address, lat, lng];
}

class AddStopoverLocationEvent extends AddStopoverEvent {
  final String address;
  final double lat;
  final double lng;
  final String state;

  const AddStopoverLocationEvent({
    required this.address,
    required this.lat,
    required this.lng,
    this.state = '',
  });

  @override
  List<Object?> get props => [address, lat, lng, state];
}

class UpdateStopoverLocationEvent extends AddStopoverEvent {
  final int index;
  final String address;
  final double lat;
  final double lng;
  final String state;

  const UpdateStopoverLocationEvent({
    required this.index,
    required this.address,
    required this.lat,
    required this.lng,
    this.state = '',
  });

  @override
  List<Object?> get props => [index, address, lat, lng, state];
}

class RemoveStopoverLocationEvent extends AddStopoverEvent {
  final int index;

  const RemoveStopoverLocationEvent(this.index);

  @override
  List<Object?> get props => [index];
}

class ReorderStopoverLocationEvent extends AddStopoverEvent {
  final int oldIndex;
  final int newIndex;

  const ReorderStopoverLocationEvent({
    required this.oldIndex,
    required this.newIndex,
  });

  @override
  List<Object?> get props => [oldIndex, newIndex];
}

class ConfirmStopoverEvent extends AddStopoverEvent {
  const ConfirmStopoverEvent();
}

class FetchRouteOptionsEvent extends AddStopoverEvent {
  const FetchRouteOptionsEvent();
}

class SelectRouteTypeEvent extends AddStopoverEvent {
  final String routeOptionId;

  const SelectRouteTypeEvent(this.routeOptionId);

  @override
  List<Object?> get props => [routeOptionId];
}
