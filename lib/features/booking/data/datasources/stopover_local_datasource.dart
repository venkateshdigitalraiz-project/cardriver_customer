import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/stopover_entity.dart';
import '../models/stopover_model.dart';

/// Persists stopover locations (lat, lng, state, address) locally using SharedPreferences.
class StopoverLocalDataSource {
  static const String _stopoversKey = 'saved_booking_stopovers';

  Future<void> saveStopovers(List<StopoverEntity> stopovers) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = json.encode(
      stopovers.map((s) => StopoverModel.fromEntity(s).toJson()).toList(),
    );
    await prefs.setString(_stopoversKey, encoded);
  }

  Future<List<StopoverEntity>> getSavedStopovers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_stopoversKey);
    if (raw == null || raw.trim().isEmpty) return [];

    try {
      final decoded = json.decode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (item) => StopoverModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .where((s) => s.address.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> clearStopovers() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_stopoversKey);
  }
}
