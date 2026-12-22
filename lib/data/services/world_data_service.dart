import 'dart:convert';
import 'package:flutter/services.dart';
import '../../domain/models/world_geometry.dart';

class WorldDataService {
  WorldAtlasData? _cache;

  Future<WorldAtlasData> loadWorldAtlas() async {
    if (_cache != null) return _cache!;

    final countriesRaw = await rootBundle.loadString(
      'assets/data/world_countries.json',
    );
    final landRaw = await rootBundle.loadString('assets/data/world_land.json');

    final landJson = jsonDecode(landRaw) as Map<String, dynamic>;
    final countriesJson = jsonDecode(countriesRaw) as Map<String, dynamic>;

    final landPolygons = ((landJson['p'] as List<dynamic>?) ?? const []).map((
      poly,
    ) {
      return (poly as List<dynamic>).map((pt) {
        final pair = pt as List<dynamic>;
        return GeoPoint(
          (pair[0] as num).toDouble(),
          (pair[1] as num).toDouble(),
        );
      }).toList(growable: false);
    }).toList(growable: false);

    final countryRings =
        ((countriesJson['b'] as List<dynamic>?) ?? const []).map((item) {
          final map = item as Map<String, dynamic>;
          final pts = (map['r'] as List<dynamic>).map((pt) {
            final pair = pt as List<dynamic>;
            return GeoPoint(
              (pair[0] as num).toDouble(),
              (pair[1] as num).toDouble(),
            );
          }).toList(growable: false);
          return CountryRing(
            continent: (map['c'] as String?) ?? '',
            points: pts,
          );
        }).toList(growable: false);

    final countryLabels =
        ((countriesJson['l'] as List<dynamic>?) ?? const []).map((item) {
          final map = item as Map<String, dynamic>;
          return CountryLabel(
            name: (map['n'] as String?) ?? '',
            continent: (map['c'] as String?) ?? '',
            lon: (map['x'] as num).toDouble(),
            lat: (map['y'] as num).toDouble(),
            population: (map['pop'] as num?)?.toInt() ?? 0,
          );
        }).toList(growable: false);

    _cache = WorldAtlasData(
      landPolygons: landPolygons,
      countryRings: countryRings,
      countryLabels: countryLabels,
    );
    return _cache!;
  }
}
