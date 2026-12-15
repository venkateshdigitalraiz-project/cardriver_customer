import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/utils/place_address_utils.dart';
import '../../domain/entities/route_option_entity.dart';
import '../../domain/entities/stopover_entity.dart';

class RouteRemoteDataSource {
  static const String _apiKey = ApiEndpoints.googleApiKey;

  Future<List<RouteOptionEntity>> fetchRouteOptions({
    required double originLat,
    required double originLng,
    required double destinationLat,
    required double destinationLng,
  }) async {
    // 1. Try Google Routes API v2 (modern GCP projects)
    final v2Options = await _fetchRoutesApiV2(
      originLat: originLat,
      originLng: originLng,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
    );
    if (v2Options.isNotEmpty) {
      return v2Options;
    }

    // 2. Fallback to Legacy Google Directions API
    final legacyOptions = await _fetchLegacyDirectionsOptions(
      originLat: originLat,
      originLng: originLng,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
    );
    if (legacyOptions.isNotEmpty) {
      return legacyOptions;
    }

    // 3. Fallback to OSRM public road routing so road navigation always renders
    return _fetchOsrmRouteOptions(
      originLat: originLat,
      originLng: originLng,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
    );
  }

  Future<List<RouteCoordinateEntity>> fetchPolylineWithWaypoints({
    required double originLat,
    required double originLng,
    required double destinationLat,
    required double destinationLng,
    required List<StopoverEntity> stopovers,
  }) async {
    // 1. Try Google Routes API v2 with intermediates
    final v2Points = await _fetchRoutesV2PolylineWithWaypoints(
      originLat: originLat,
      originLng: originLng,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
      stopovers: stopovers,
    );
    if (v2Points.isNotEmpty) {
      return v2Points;
    }

    // 2. Fallback to Legacy Directions API
    final waypointsParam = stopovers.isNotEmpty
        ? '&waypoints=${stopovers.map((s) => '${s.lat},${s.lng}').join('|')}'
        : '';
    final uri = Uri.parse(
      'https://maps.googleapis.com/maps/api/directions/json'
      '?origin=$originLat,$originLng'
      '&destination=$destinationLat,$destinationLng'
      '$waypointsParam'
      '&key=$_apiKey',
    );
    final routes = await _fetchDirectionsRoutes(uri);
    if (routes.isNotEmpty) {
      final encoded =
          routes.first['overview_polyline']?['points']?.toString() ?? '';
      final decoded = decodePolyline(encoded);
      if (decoded.isNotEmpty) return decoded;
    }

    // 3. Fallback to OSRM with waypoints
    return _fetchOsrmPolylineWithWaypoints(
      originLat: originLat,
      originLng: originLng,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
      stopovers: stopovers,
    );
  }

  // ─── Google Routes API v2 ──────────────────────────────────────────────────

  Future<List<RouteOptionEntity>> _fetchRoutesApiV2({
    required double originLat,
    required double originLng,
    required double destinationLat,
    required double destinationLng,
  }) async {
    try {
      final uri = Uri.parse(
        'https://routes.googleapis.com/directions/v2:computeRoutes',
      );
      final body = json.encode({
        'origin': {
          'location': {
            'latLng': {'latitude': originLat, 'longitude': originLng},
          },
        },
        'destination': {
          'location': {
            'latLng': {'latitude': destinationLat, 'longitude': destinationLng},
          },
        },
        'travelMode': 'DRIVE',
        'routingPreference': 'TRAFFIC_AWARE',
        'computeAlternativeRoutes': true,
      });

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': _apiKey,
              'X-Goog-FieldMask':
                  'routes.description,routes.distanceMeters,routes.duration,routes.polyline.encodedPolyline,routes.legs.steps.endLocation,routes.legs.steps.navigationInstruction',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        debugPrint(
          'Routes API v2 status ${response.statusCode}: ${response.body}',
        );
        return [];
      }

      final data = json.decode(response.body);
      if (data is! Map || data['routes'] is! List) return [];
      final routes = data['routes'] as List;

      final List<RouteOptionEntity> options = [];
      for (int i = 0; i < routes.length; i++) {
        final route = routes[i];
        if (route is! Map<String, dynamic>) continue;
        final encoded = route['polyline']?['encodedPolyline']?.toString() ?? '';
        final polylinePoints = decodePolyline(encoded);
        if (polylinePoints.isEmpty) continue;

        final distanceMeters = (route['distanceMeters'] as num?)?.toInt() ?? 0;
        final durationStr = route['duration']?.toString() ?? '0s';
        final durationSeconds =
            int.tryParse(durationStr.replaceAll('s', '')) ?? 0;

        final summary = (route['description']?.toString() ?? '').trim();
        final label = i == 0 ? 'Fastest Route' : 'Alternative $i';

        final legs = route['legs'] is List ? route['legs'] as List : const [];
        final steps = (legs.isNotEmpty && legs.first is Map)
            ? ((legs.first as Map)['steps'] as List? ?? const [])
            : const [];

        final stopovers = await _extractV2SuggestedStopovers(
          routeId: 'v2_$i',
          steps: steps,
        );

        options.add(
          RouteOptionEntity(
            id: 'v2_$i',
            routeType: label,
            summary: summary.isNotEmpty ? summary : label,
            distanceText: _formatDistance(distanceMeters),
            durationText: _formatDuration(durationSeconds),
            polylinePoints: polylinePoints,
            suggestedStopovers: stopovers,
          ),
        );
      }

      return options;
    } catch (e) {
      debugPrint('Routes API v2 error: $e');
      return [];
    }
  }

  Future<List<RouteCoordinateEntity>> _fetchRoutesV2PolylineWithWaypoints({
    required double originLat,
    required double originLng,
    required double destinationLat,
    required double destinationLng,
    required List<StopoverEntity> stopovers,
  }) async {
    try {
      final uri = Uri.parse(
        'https://routes.googleapis.com/directions/v2:computeRoutes',
      );
      final body = json.encode({
        'origin': {
          'location': {
            'latLng': {'latitude': originLat, 'longitude': originLng},
          },
        },
        'destination': {
          'location': {
            'latLng': {'latitude': destinationLat, 'longitude': destinationLng},
          },
        },
        if (stopovers.isNotEmpty)
          'intermediates': stopovers
              .map(
                (s) => {
                  'location': {
                    'latLng': {'latitude': s.lat, 'longitude': s.lng},
                  },
                },
              )
              .toList(),
        'travelMode': 'DRIVE',
      });

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': _apiKey,
              'X-Goog-FieldMask': 'routes.polyline.encodedPolyline',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! Map || data['routes'] is! List) return [];
      final routes = data['routes'] as List;
      if (routes.isEmpty) return [];
      final encoded =
          routes.first['polyline']?['encodedPolyline']?.toString() ?? '';
      return decodePolyline(encoded);
    } catch (_) {
      return [];
    }
  }

  Future<List<StopoverEntity>> _extractV2SuggestedStopovers({
    required String routeId,
    required List<dynamic> steps,
  }) async {
    if (steps.length < 3) return [];

    final Set<int> candidateIndices = {
      (steps.length * 0.35).floor().clamp(1, steps.length - 2),
      (steps.length * 0.68).floor().clamp(1, steps.length - 2),
    };

    final List<StopoverEntity> stopovers = [];
    for (final idx in candidateIndices) {
      final step = steps[idx];
      if (step is! Map) continue;
      final latLng = step['endLocation']?['latLng'];
      if (latLng is! Map) continue;
      final lat = (latLng['latitude'] as num?)?.toDouble();
      final lng = (latLng['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;

      final instruction =
          step['navigationInstruction']?['instructions']?.toString() ?? '';
      final address = await _resolveShortPlaceName(
        lat,
        lng,
        fallbackHtml: instruction,
      );

      if (address.isNotEmpty) {
        stopovers.add(
          StopoverEntity(
            id: '${routeId}_stop_$idx',
            address: address,
            lat: lat,
            lng: lng,
          ),
        );
      }
    }

    return stopovers;
  }

  // ─── Legacy Google Directions API ──────────────────────────────────────────

  Future<List<RouteOptionEntity>> _fetchLegacyDirectionsOptions({
    required double originLat,
    required double originLng,
    required double destinationLat,
    required double destinationLng,
  }) async {
    final List<RouteOptionEntity> options = [];

    final primaryUri = Uri.parse(
      'https://maps.googleapis.com/maps/api/directions/json'
      '?origin=$originLat,$originLng'
      '&destination=$destinationLat,$destinationLng'
      '&alternatives=true'
      '&key=$_apiKey',
    );

    final primaryRoutes = await _fetchDirectionsRoutes(primaryUri);
    for (int i = 0; i < primaryRoutes.length; i++) {
      final route = primaryRoutes[i];
      final label = i == 0 ? 'Fastest Route' : 'Alternative $i';
      final parsed = await _parseRouteOption(
        id: 'primary_$i',
        routeType: label,
        routeJson: route,
      );
      if (parsed != null) {
        options.add(parsed);
      }
    }

    final localUri = Uri.parse(
      'https://maps.googleapis.com/maps/api/directions/json'
      '?origin=$originLat,$originLng'
      '&destination=$destinationLat,$destinationLng'
      '&avoid=highways'
      '&key=$_apiKey',
    );

    final localRoutes = await _fetchDirectionsRoutes(localUri);
    if (localRoutes.isNotEmpty) {
      final parsed = await _parseRouteOption(
        id: 'no_highways_0',
        routeType: 'Avoid Highways',
        routeJson: localRoutes.first,
      );
      if (parsed != null) {
        final isDuplicate = options.any(
          (o) =>
              o.summary == parsed.summary &&
              o.distanceText == parsed.distanceText,
        );
        if (!isDuplicate) {
          options.add(parsed);
        }
      }
    }

    return options;
  }

  Future<List<Map<String, dynamic>>> _fetchDirectionsRoutes(Uri uri) async {
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is Map && data['status'] == 'OK' && data['routes'] is List) {
        return List<Map<String, dynamic>>.from(
          (data['routes'] as List).whereType<Map<String, dynamic>>(),
        );
      }
      debugPrint('Legacy Directions status: ${data['status']}');
    } catch (e) {
      debugPrint('Legacy Directions error: $e');
    }
    return [];
  }

  Future<RouteOptionEntity?> _parseRouteOption({
    required String id,
    required String routeType,
    required Map<String, dynamic> routeJson,
  }) async {
    final legs = routeJson['legs'];
    if (legs is! List || legs.isEmpty) return null;
    final leg = legs.first as Map<String, dynamic>;

    final summary = (routeJson['summary']?.toString() ?? '').trim();
    final distanceText = leg['distance']?['text']?.toString() ?? '';
    final durationText = leg['duration']?['text']?.toString() ?? '';
    final encodedPolyline =
        routeJson['overview_polyline']?['points']?.toString() ?? '';
    final polylinePoints = decodePolyline(encodedPolyline);

    final steps = leg['steps'] is List ? leg['steps'] as List : const [];
    final suggestedStopovers = await _extractSuggestedStopovers(
      routeId: id,
      steps: steps,
    );

    return RouteOptionEntity(
      id: id,
      routeType: routeType,
      summary: summary.isNotEmpty ? summary : routeType,
      distanceText: distanceText,
      durationText: durationText,
      polylinePoints: polylinePoints,
      suggestedStopovers: suggestedStopovers,
    );
  }

  Future<List<StopoverEntity>> _extractSuggestedStopovers({
    required String routeId,
    required List<dynamic> steps,
  }) async {
    if (steps.length < 3) return [];

    final Set<int> candidateIndices = {
      (steps.length * 0.35).floor().clamp(1, steps.length - 2),
      (steps.length * 0.68).floor().clamp(1, steps.length - 2),
    };

    final List<StopoverEntity> stopovers = [];
    for (final idx in candidateIndices) {
      final step = steps[idx];
      if (step is! Map) continue;
      final endLoc = step['end_location'];
      if (endLoc is! Map) continue;
      final lat = (endLoc['lat'] as num?)?.toDouble();
      final lng = (endLoc['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;

      final address = await _resolveShortPlaceName(
        lat,
        lng,
        fallbackHtml: step['html_instructions']?.toString() ?? '',
      );

      if (address.isNotEmpty) {
        stopovers.add(
          StopoverEntity(
            id: '${routeId}_stop_$idx',
            address: address,
            lat: lat,
            lng: lng,
          ),
        );
      }
    }

    return stopovers;
  }

  // ─── OSRM Public Road Routing Fallback ─────────────────────────────────────

  Future<List<RouteOptionEntity>> _fetchOsrmRouteOptions({
    required double originLat,
    required double originLng,
    required double destinationLat,
    required double destinationLng,
  }) async {
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '$originLng,$originLat;$destinationLng,$destinationLat'
        '?alternatives=true&overview=full&geometries=polyline&steps=true',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! Map || data['code'] != 'Ok' || data['routes'] is! List) {
        return [];
      }

      final routes = data['routes'] as List;
      final List<RouteOptionEntity> options = [];
      for (int i = 0; i < routes.length; i++) {
        final route = routes[i];
        if (route is! Map) continue;
        final encoded = route['geometry']?.toString() ?? '';
        final polylinePoints = decodePolyline(encoded);
        if (polylinePoints.isEmpty) continue;

        final distanceMeters = (route['distance'] as num?)?.round() ?? 0;
        final durationSeconds = (route['duration'] as num?)?.round() ?? 0;
        final label = i == 0 ? 'Fastest Route' : 'Alternative $i';

        final legs = route['legs'] is List ? route['legs'] as List : const [];
        final summary = (legs.isNotEmpty && legs.first is Map)
            ? ((legs.first as Map)['summary']?.toString() ?? '').trim()
            : '';

        final steps = (legs.isNotEmpty && legs.first is Map)
            ? ((legs.first as Map)['steps'] as List? ?? const [])
            : const [];

        final stopovers = await _extractOsrmSuggestedStopovers(
          routeId: 'osrm_$i',
          steps: steps,
        );

        options.add(
          RouteOptionEntity(
            id: 'osrm_$i',
            routeType: label,
            summary: summary.isNotEmpty ? summary : label,
            distanceText: _formatDistance(distanceMeters),
            durationText: _formatDuration(durationSeconds),
            polylinePoints: polylinePoints,
            suggestedStopovers: stopovers,
          ),
        );
      }
      return options;
    } catch (e) {
      debugPrint('OSRM route error: $e');
      return [];
    }
  }

  Future<List<RouteCoordinateEntity>> _fetchOsrmPolylineWithWaypoints({
    required double originLat,
    required double originLng,
    required double destinationLat,
    required double destinationLng,
    required List<StopoverEntity> stopovers,
  }) async {
    try {
      final coords = <String>[
        '$originLng,$originLat',
        ...stopovers.map((s) => '${s.lng},${s.lat}'),
        '$destinationLng,$destinationLat',
      ].join(';');
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/$coords'
        '?overview=full&geometries=polyline',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! Map || data['code'] != 'Ok' || data['routes'] is! List) {
        return [];
      }
      final routes = data['routes'] as List;
      if (routes.isEmpty) return [];
      final encoded = routes.first['geometry']?.toString() ?? '';
      return decodePolyline(encoded);
    } catch (_) {
      return [];
    }
  }

  Future<List<StopoverEntity>> _extractOsrmSuggestedStopovers({
    required String routeId,
    required List<dynamic> steps,
  }) async {
    if (steps.length < 3) return [];

    final Set<int> candidateIndices = {
      (steps.length * 0.35).floor().clamp(1, steps.length - 2),
      (steps.length * 0.68).floor().clamp(1, steps.length - 2),
    };

    final List<StopoverEntity> stopovers = [];
    for (final idx in candidateIndices) {
      final step = steps[idx];
      if (step is! Map) continue;
      final loc = step['maneuver']?['location'];
      if (loc is! List || loc.length < 2) continue;
      final lng = (loc[0] as num?)?.toDouble();
      final lat = (loc[1] as num?)?.toDouble();
      if (lat == null || lng == null) continue;

      final roadName = step['name']?.toString().trim() ?? '';
      final address = await _resolveShortPlaceName(
        lat,
        lng,
        fallbackHtml: roadName,
      );

      if (address.isNotEmpty) {
        stopovers.add(
          StopoverEntity(
            id: '${routeId}_stop_$idx',
            address: address,
            lat: lat,
            lng: lng,
          ),
        );
      }
    }

    return stopovers;
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  Future<String> _resolveShortPlaceName(
    double lat,
    double lng, {
    required String fallbackHtml,
  }) async {
    try {
      final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/geocode/json'
        '?latlng=$lat,$lng'
        '&key=$_apiKey',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is Map &&
            data['status'] == 'OK' &&
            data['results'] is List &&
            (data['results'] as List).isNotEmpty) {
          final first = (data['results'] as List).first;
          if (first is Map) {
            final components = first['address_components'];
            if (components is List) {
              final builtShort = buildShortAddress(components);
              if (builtShort.isNotEmpty) {
                return builtShort;
              }
            }
            final formatted = first['formatted_address']?.toString() ?? '';
            if (formatted.isNotEmpty) {
              return cleanAddressString(formatted);
            }
          }
        }
      }
    } catch (_) {}

    final stripped = fallbackHtml
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (stripped.isNotEmpty) {
      return stripped.length > 48 ? '${stripped.substring(0, 48)}...' : stripped;
    }
    return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
  }

  String _formatDistance(int meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
    return '$meters m';
  }

  String _formatDuration(int seconds) {
    final minutes = (seconds / 60).round();
    if (minutes >= 60) {
      final hrs = minutes ~/ 60;
      final mins = minutes % 60;
      return mins > 0 ? '$hrs hr $mins min' : '$hrs hr';
    }
    return '$minutes min';
  }

  static List<RouteCoordinateEntity> decodePolyline(String encoded) {
    final List<RouteCoordinateEntity> points = [];
    int index = 0;
    int lat = 0;
    int lng = 0;

    while (index < encoded.length) {
      int b;
      int shift = 0;
      int result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      final int dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        if (index >= encoded.length) break;
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      final int dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      points.add(RouteCoordinateEntity(lat: lat / 1E5, lng: lng / 1E5));
    }

    return points;
  }
}
