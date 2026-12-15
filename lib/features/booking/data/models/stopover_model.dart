import '../../domain/entities/stopover_entity.dart';

class StopoverModel extends StopoverEntity {
  const StopoverModel({
    required super.id,
    required super.address,
    required super.lat,
    required super.lng,
    super.state = '',
  });

  factory StopoverModel.fromEntity(StopoverEntity entity) {
    return StopoverModel(
      id: entity.id,
      address: entity.address,
      lat: entity.lat,
      lng: entity.lng,
      state: entity.state,
    );
  }

  factory StopoverModel.fromJson(Map<String, dynamic> json) {
    return StopoverModel(
      id: json['id']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      state: json['state']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'address': address,
      'lat': lat,
      'lng': lng,
      'state': state,
    };
  }

  /// Serializes this stopover into the GeoJSON format expected by the booking API.
  Map<String, dynamic> toApiJson() {
    return {
      'address': address,
      if (state.isNotEmpty) 'state': state,
      'location': {
        'type': 'Point',
        'coordinates': [lng, lat],
      },
    };
  }
}
