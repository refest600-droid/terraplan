class GeoPoint {
  const GeoPoint(this.lon, this.lat);

  final double lon;
  final double lat;
}

class CountryRing {
  const CountryRing({
    required this.continent,
    required this.points,
  });

  final String continent;
  final List<GeoPoint> points;
}

class CountryLabel {
  const CountryLabel({
    required this.name,
    required this.continent,
    required this.lon,
    required this.lat,
    required this.population,
  });

  final String name;
  final String continent;
  final double lon;
  final double lat;
  final int population;
}

class WorldAtlasData {
  const WorldAtlasData({
    required this.landPolygons,
    required this.countryRings,
    required this.countryLabels,
  });

  final List<List<GeoPoint>> landPolygons;
  final List<CountryRing> countryRings;
  final List<CountryLabel> countryLabels;

  static const WorldAtlasData empty = WorldAtlasData(
    landPolygons: [],
    countryRings: [],
    countryLabels: [],
  );
}
