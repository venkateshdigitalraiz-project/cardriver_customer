import 'package:equatable/equatable.dart';

/// Represents an intermediate stopover location between origin and destination.
class StopoverEntity extends Equatable {
  final String id;
  final String address;
  final double lat;
  final double lng;
  final String state;

  const StopoverEntity({
    required this.id,
    required this.address,
    required this.lat,
    required this.lng,
    this.state = '',
  });

  StopoverEntity copyWith({
    String? id,
    String? address,
    double? lat,
    double? lng,
    String? state,
  }) {
    return StopoverEntity(
      id: id ?? this.id,
      address: address ?? this.address,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      state: state ?? this.state,
    );
  }

  @override
  List<Object?> get props => [id, address, lat, lng, state];
}
