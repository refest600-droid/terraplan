import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../domain/models/place_result.dart';
import '../../ui/core/map_styles.dart';

class GeocodingService {
  GeocodingService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  List<PlaceSearchResult> searchOffline(String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return MapStyles.offlinePlaces.take(12).toList(growable: false);
    }
    return MapStyles.offlinePlaces
        .where(
          (p) =>
              p.name.toLowerCase().contains(trimmed) ||
              p.subtitle.toLowerCase().contains(trimmed),
        )
        .toList(growable: false);
  }

  Future<List<PlaceSearchResult>> search(
    String query, {
    required bool offlineMode,
  }) async {
    final offlineMatches = searchOffline(query);
    final trimmed = query.trim();
    if (offlineMode || trimmed.length < 2) {
      return offlineMatches;
    }

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': trimmed,
        'format': 'jsonv2',
        'limit': '8',
      });
      final response = await _client
          .get(
            uri,
            headers: const {
              'User-Agent': 'TerraPlanMobileApp/1.0',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) {
        return offlineMatches;
      }

      final data = jsonDecode(response.body) as List<dynamic>;
      final onlineResults = data.map((entry) {
        final map = entry as Map<String, dynamic>;
        final display = (map['display_name'] as String?) ?? trimmed;
        final parts = display.split(',');
        final name = (map['name'] as String?)?.isNotEmpty == true
            ? map['name'] as String
            : parts.first.trim();
        final subtitle = parts.length > 1
            ? parts.skip(1).take(3).map((e) => e.trim()).join(', ')
            : (map['type'] as String?) ?? '';
        return PlaceSearchResult(
          name: name,
          subtitle: subtitle,
          latitude: double.tryParse('${map['lat']}') ?? 0,
          longitude: double.tryParse('${map['lon']}') ?? 0,
        );
      }).toList();

      if (onlineResults.isEmpty) return offlineMatches;
      return onlineResults;
    } catch (_) {
      return offlineMatches;
    }
  }
}
