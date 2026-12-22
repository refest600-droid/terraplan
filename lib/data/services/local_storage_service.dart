import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  static const String _tripsKey = 'terraplan_trips_v1';
  static const String _activeTripIdKey = 'terraplan_active_trip_id_v1';
  static const String _offlineModeKey = 'terraplan_offline_mode_v1';
  static const String _mapStyleIdKey = 'terraplan_map_style_id_v1';
  static const String _regionSizesKey = 'terraplan_region_sizes_v1';

  Future<List<Map<String, dynamic>>> loadTripsJson() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_tripsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> saveTripsJson(List<Map<String, dynamic>> trips) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tripsKey, jsonEncode(trips));
  }

  Future<String?> loadActiveTripId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeTripIdKey);
  }

  Future<void> saveActiveTripId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_activeTripIdKey);
    } else {
      await prefs.setString(_activeTripIdKey, id);
    }
  }

  Future<bool> loadOfflineMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_offlineModeKey) ?? false;
  }

  Future<void> saveOfflineMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_offlineModeKey, enabled);
  }

  Future<String> loadMapStyleId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_mapStyleIdKey) ?? 'liberty';
  }

  Future<void> saveMapStyleId(String styleId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_mapStyleIdKey, styleId);
  }

  Future<Map<String, int>> loadRegionSizes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_regionSizesKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
  }

  Future<void> saveRegionSizes(Map<String, int> sizes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_regionSizesKey, jsonEncode(sizes));
  }
}
