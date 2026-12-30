import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../../domain/models/offline_region_item.dart';
import '../../domain/models/place_result.dart';

class MapStyleOption {
  const MapStyleOption({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.subtitle,
    required this.styleString,
    required this.offlineStyleUrl,
    required this.icon,
    required this.isDark,
    this.isRaster = false,
  });

  final String id;
  final String name;
  final String shortLabel;
  final String subtitle;

  /// Either an HTTPS style URL or an inline MapLibre v8 JSON string.
  final String styleString;

  /// Always an HTTPS OpenFreeMap style URL used by native offline downloads.
  final String offlineStyleUrl;
  final IconData icon;
  final bool isDark;
  final bool isRaster;
}

class ContinentPreset {
  const ContinentPreset({
    required this.name,
    required this.lat,
    required this.lng,
    required this.globeZoom,
    required this.mapZoom,
  });

  final String name;
  final double lat;
  final double lng;
  final double globeZoom;
  final double mapZoom;
}

class MapStyles {
  const MapStyles._();

  static const String libertyUrl = 'https://tiles.openfreemap.org/styles/liberty';
  static const String brightUrl = 'https://tiles.openfreemap.org/styles/bright';
  static const String positronUrl = 'https://tiles.openfreemap.org/styles/positron';
  static const String darkUrl = 'https://tiles.openfreemap.org/styles/dark';
  static const String fiordUrl = 'https://tiles.openfreemap.org/styles/fiord';

  static const String satelliteTilesUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  static const String referenceLabelsUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}';
  static const String referenceRoadsUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}';
  static const String terrainDemUrl =
      'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png';

  static final String hybridStyleJson = jsonEncode({
    'version': 8,
    'name': 'TerraPlan Satellite Hybrid',
    'sources': {
      'satellite': {
        'type': 'raster',
        'tiles': [satelliteTilesUrl],
        'tileSize': 256,
        'maxzoom': 19,
        'attribution': 'Imagery © Esri',
      },
      'ref_roads': {
        'type': 'raster',
        'tiles': [referenceRoadsUrl],
        'tileSize': 256,
        'maxzoom': 19,
      },
      'ref_labels': {
        'type': 'raster',
        'tiles': [referenceLabelsUrl],
        'tileSize': 256,
        'maxzoom': 19,
      },
    },
    'layers': [
      {
        'id': 'satellite-base',
        'type': 'raster',
        'source': 'satellite',
        'paint': {'raster-fade-duration': 150},
      },
      {
        'id': 'hybrid-roads',
        'type': 'raster',
        'source': 'ref_roads',
        'paint': {'raster-opacity': 0.9, 'raster-fade-duration': 150},
      },
      {
        'id': 'hybrid-labels',
        'type': 'raster',
        'source': 'ref_labels',
        'paint': {'raster-opacity': 0.98, 'raster-fade-duration': 150},
      },
    ],
  });

  static final String satelliteStyleJson = jsonEncode({
    'version': 8,
    'name': 'TerraPlan Satellite',
    'sources': {
      'satellite': {
        'type': 'raster',
        'tiles': [satelliteTilesUrl],
        'tileSize': 256,
        'maxzoom': 19,
        'attribution': 'Imagery © Esri',
      },
    },
    'layers': [
      {
        'id': 'satellite-base',
        'type': 'raster',
        'source': 'satellite',
        'paint': {'raster-fade-duration': 150},
      },
    ],
  });

  static final List<MapStyleOption> options = [
    MapStyleOption(
      id: 'hybrid',
      name: 'Satellite Hybrid',
      shortLabel: 'Hybrid',
      subtitle: 'Real imagery + roads, cities & districts',
      styleString: hybridStyleJson,
      offlineStyleUrl: libertyUrl,
      icon: Icons.satellite_alt_rounded,
      isDark: true,
      isRaster: true,
    ),
    MapStyleOption(
      id: 'liberty',
      name: 'Street 3D (2026)',
      shortLabel: '3D Streets',
      subtitle: '2026 OSM districts, neighborhoods & 3D buildings',
      styleString: libertyUrl,
      offlineStyleUrl: libertyUrl,
      icon: Icons.location_city_rounded,
      isDark: false,
    ),
    MapStyleOption(
      id: 'satellite',
      name: 'Satellite',
      shortLabel: 'Satellite',
      subtitle: 'Pure global satellite Earth imagery',
      styleString: satelliteStyleJson,
      offlineStyleUrl: libertyUrl,
      icon: Icons.terrain_rounded,
      isDark: true,
      isRaster: true,
    ),
    MapStyleOption(
      id: 'bright',
      name: 'Classic Bright',
      shortLabel: 'Bright',
      subtitle: 'Crisp road, transit & neighborhood atlas',
      styleString: brightUrl,
      offlineStyleUrl: brightUrl,
      icon: Icons.map_rounded,
      isDark: false,
    ),
    MapStyleOption(
      id: 'positron',
      name: 'Minimal Light',
      shortLabel: 'Light',
      subtitle: 'Clean pale cartographic reference map',
      styleString: positronUrl,
      offlineStyleUrl: positronUrl,
      icon: Icons.wb_sunny_outlined,
      isDark: false,
    ),
    MapStyleOption(
      id: 'fiord',
      name: 'Dark Night',
      shortLabel: 'Dark',
      subtitle: 'Deep slate night view for glowing routes',
      styleString: fiordUrl,
      offlineStyleUrl: fiordUrl,
      icon: Icons.dark_mode_rounded,
      isDark: true,
    ),
  ];

  static const List<ContinentPreset> continents = [
    ContinentPreset(name: 'World', lat: 24.0, lng: 18.0, globeZoom: 1.0, mapZoom: 1.85),
    ContinentPreset(name: 'Europe', lat: 49.0, lng: 14.0, globeZoom: 1.55, mapZoom: 4.0),
    ContinentPreset(name: 'Asia', lat: 34.0, lng: 98.0, globeZoom: 1.25, mapZoom: 3.1),
    ContinentPreset(name: 'Africa', lat: 4.0, lng: 21.0, globeZoom: 1.35, mapZoom: 3.2),
    ContinentPreset(name: 'N. America', lat: 40.0, lng: -98.0, globeZoom: 1.3, mapZoom: 3.1),
    ContinentPreset(name: 'S. America', lat: -15.0, lng: -60.0, globeZoom: 1.4, mapZoom: 3.2),
    ContinentPreset(name: 'Oceania', lat: -25.0, lng: 135.0, globeZoom: 1.55, mapZoom: 3.8),
    ContinentPreset(name: 'Antarctica', lat: -78.0, lng: 15.0, globeZoom: 1.35, mapZoom: 2.3),
  ];

  static final List<OfflinePreset> offlinePresets = [
    OfflinePreset(
      id: 'istanbul',
      name: 'Istanbul',
      continent: 'Europe / Asia',
      bounds: LatLngBounds(
        southwest: const LatLng(40.82, 28.60),
        northeast: const LatLng(41.22, 29.38),
      ),
      estimatedMb: 28,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'cappadocia',
      name: 'Cappadocia',
      continent: 'Asia',
      bounds: LatLngBounds(
        southwest: const LatLng(38.45, 34.62),
        northeast: const LatLng(38.80, 35.08),
      ),
      estimatedMb: 12,
      minZoom: 7,
      maxZoom: 13,
    ),
    OfflinePreset(
      id: 'rome',
      name: 'Rome',
      continent: 'Europe',
      bounds: LatLngBounds(
        southwest: const LatLng(41.76, 12.34),
        northeast: const LatLng(42.02, 12.64),
      ),
      estimatedMb: 24,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'paris',
      name: 'Paris',
      continent: 'Europe',
      bounds: LatLngBounds(
        southwest: const LatLng(48.74, 2.18),
        northeast: const LatLng(48.98, 2.52),
      ),
      estimatedMb: 26,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'london',
      name: 'London',
      continent: 'Europe',
      bounds: LatLngBounds(
        southwest: const LatLng(51.34, -0.35),
        northeast: const LatLng(51.66, 0.14),
      ),
      estimatedMb: 32,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'tokyo',
      name: 'Tokyo',
      continent: 'Asia',
      bounds: LatLngBounds(
        southwest: const LatLng(35.52, 139.55),
        northeast: const LatLng(35.84, 139.92),
      ),
      estimatedMb: 36,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'new_york',
      name: 'New York City',
      continent: 'North America',
      bounds: LatLngBounds(
        southwest: const LatLng(40.55, -74.18),
        northeast: const LatLng(40.90, -73.75),
      ),
      estimatedMb: 30,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'cairo',
      name: 'Cairo & Giza',
      continent: 'Africa',
      bounds: LatLngBounds(
        southwest: const LatLng(29.88, 31.05),
        northeast: const LatLng(30.22, 31.48),
      ),
      estimatedMb: 18,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'rio',
      name: 'Rio de Janeiro',
      continent: 'South America',
      bounds: LatLngBounds(
        southwest: const LatLng(-23.08, -43.45),
        northeast: const LatLng(-22.78, -43.05),
      ),
      estimatedMb: 20,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'sydney',
      name: 'Sydney',
      continent: 'Oceania',
      bounds: LatLngBounds(
        southwest: const LatLng(-34.02, 150.95),
        northeast: const LatLng(-33.72, 151.34),
      ),
      estimatedMb: 22,
      minZoom: 6,
      maxZoom: 14,
    ),
    OfflinePreset(
      id: 'world_overview',
      name: 'World Continents Overview',
      continent: 'All Continents',
      bounds: LatLngBounds(
        southwest: const LatLng(-75.0, -175.0),
        northeast: const LatLng(75.0, 175.0),
      ),
      estimatedMb: 15,
      minZoom: 0,
      maxZoom: 3,
    ),
  ];

  static const List<PlaceSearchResult> offlinePlaces = [
    PlaceSearchResult(name: 'Istanbul', subtitle: 'Türkiye · Europe/Asia', latitude: 41.0082, longitude: 28.9784, isOfflineMatch: true),
    PlaceSearchResult(name: 'Ankara', subtitle: 'Türkiye · Asia', latitude: 39.9334, longitude: 32.8597, isOfflineMatch: true),
    PlaceSearchResult(name: 'Cappadocia (Göreme)', subtitle: 'Türkiye · Asia', latitude: 38.6431, longitude: 34.8289, isOfflineMatch: true),
    PlaceSearchResult(name: 'Antalya', subtitle: 'Türkiye · Asia', latitude: 36.8969, longitude: 30.7133, isOfflineMatch: true),
    PlaceSearchResult(name: 'İzmir', subtitle: 'Türkiye · Asia', latitude: 38.4237, longitude: 27.1428, isOfflineMatch: true),
    PlaceSearchResult(name: 'London', subtitle: 'United Kingdom · Europe', latitude: 51.5072, longitude: -0.1276, isOfflineMatch: true),
    PlaceSearchResult(name: 'Paris', subtitle: 'France · Europe', latitude: 48.8566, longitude: 2.3522, isOfflineMatch: true),
    PlaceSearchResult(name: 'Rome', subtitle: 'Italy · Europe', latitude: 41.9028, longitude: 12.4964, isOfflineMatch: true),
    PlaceSearchResult(name: 'Barcelona', subtitle: 'Spain · Europe', latitude: 41.3874, longitude: 2.1686, isOfflineMatch: true),
    PlaceSearchResult(name: 'Amsterdam', subtitle: 'Netherlands · Europe', latitude: 52.3676, longitude: 4.9041, isOfflineMatch: true),
    PlaceSearchResult(name: 'Berlin', subtitle: 'Germany · Europe', latitude: 52.5200, longitude: 13.4050, isOfflineMatch: true),
    PlaceSearchResult(name: 'Prague', subtitle: 'Czechia · Europe', latitude: 50.0755, longitude: 14.4378, isOfflineMatch: true),
    PlaceSearchResult(name: 'Vienna', subtitle: 'Austria · Europe', latitude: 48.2082, longitude: 16.3738, isOfflineMatch: true),
    PlaceSearchResult(name: 'Athens', subtitle: 'Greece · Europe', latitude: 37.9838, longitude: 23.7275, isOfflineMatch: true),
    PlaceSearchResult(name: 'Lisbon', subtitle: 'Portugal · Europe', latitude: 38.7223, longitude: -9.1393, isOfflineMatch: true),
    PlaceSearchResult(name: 'Zurich', subtitle: 'Switzerland · Europe', latitude: 47.3769, longitude: 8.5417, isOfflineMatch: true),
    PlaceSearchResult(name: 'Reykjavik', subtitle: 'Iceland · Europe', latitude: 64.1466, longitude: -21.9426, isOfflineMatch: true),
    PlaceSearchResult(name: 'Tokyo', subtitle: 'Japan · Asia', latitude: 35.6762, longitude: 139.6503, isOfflineMatch: true),
    PlaceSearchResult(name: 'Kyoto', subtitle: 'Japan · Asia', latitude: 35.0116, longitude: 135.7681, isOfflineMatch: true),
    PlaceSearchResult(name: 'Seoul', subtitle: 'South Korea · Asia', latitude: 37.5665, longitude: 126.9780, isOfflineMatch: true),
    PlaceSearchResult(name: 'Bangkok', subtitle: 'Thailand · Asia', latitude: 13.7563, longitude: 100.5018, isOfflineMatch: true),
    PlaceSearchResult(name: 'Singapore', subtitle: 'Singapore · Asia', latitude: 1.3521, longitude: 103.8198, isOfflineMatch: true),
    PlaceSearchResult(name: 'Bali (Ubud)', subtitle: 'Indonesia · Asia', latitude: -8.5069, longitude: 115.2625, isOfflineMatch: true),
    PlaceSearchResult(name: 'Dubai', subtitle: 'UAE · Asia', latitude: 25.2048, longitude: 55.2708, isOfflineMatch: true),
    PlaceSearchResult(name: 'Mumbai', subtitle: 'India · Asia', latitude: 19.0760, longitude: 72.8777, isOfflineMatch: true),
    PlaceSearchResult(name: 'New Delhi', subtitle: 'India · Asia', latitude: 28.6139, longitude: 77.2090, isOfflineMatch: true),
    PlaceSearchResult(name: 'Beijing', subtitle: 'China · Asia', latitude: 39.9042, longitude: 116.4074, isOfflineMatch: true),
    PlaceSearchResult(name: 'Hong Kong', subtitle: 'China · Asia', latitude: 22.3193, longitude: 114.1694, isOfflineMatch: true),
    PlaceSearchResult(name: 'New York City', subtitle: 'United States · North America', latitude: 40.7128, longitude: -74.0060, isOfflineMatch: true),
    PlaceSearchResult(name: 'San Francisco', subtitle: 'United States · North America', latitude: 37.7749, longitude: -122.4194, isOfflineMatch: true),
    PlaceSearchResult(name: 'Los Angeles', subtitle: 'United States · North America', latitude: 34.0522, longitude: -118.2437, isOfflineMatch: true),
    PlaceSearchResult(name: 'Chicago', subtitle: 'United States · North America', latitude: 41.8781, longitude: -87.6298, isOfflineMatch: true),
    PlaceSearchResult(name: 'Miami', subtitle: 'United States · North America', latitude: 25.7617, longitude: -80.1918, isOfflineMatch: true),
    PlaceSearchResult(name: 'Toronto', subtitle: 'Canada · North America', latitude: 43.6532, longitude: -79.3832, isOfflineMatch: true),
    PlaceSearchResult(name: 'Vancouver', subtitle: 'Canada · North America', latitude: 49.2827, longitude: -123.1207, isOfflineMatch: true),
    PlaceSearchResult(name: 'Mexico City', subtitle: 'Mexico · North America', latitude: 19.4326, longitude: -99.1332, isOfflineMatch: true),
    PlaceSearchResult(name: 'Rio de Janeiro', subtitle: 'Brazil · South America', latitude: -22.9068, longitude: -43.1729, isOfflineMatch: true),
    PlaceSearchResult(name: 'São Paulo', subtitle: 'Brazil · South America', latitude: -23.5505, longitude: -46.6333, isOfflineMatch: true),
    PlaceSearchResult(name: 'Buenos Aires', subtitle: 'Argentina · South America', latitude: -34.6037, longitude: -58.3816, isOfflineMatch: true),
    PlaceSearchResult(name: 'Lima', subtitle: 'Peru · South America', latitude: -12.0464, longitude: -77.0428, isOfflineMatch: true),
    PlaceSearchResult(name: 'Cusco / Machu Picchu', subtitle: 'Peru · South America', latitude: -13.5319, longitude: -71.9675, isOfflineMatch: true),
    PlaceSearchResult(name: 'Santiago', subtitle: 'Chile · South America', latitude: -33.4489, longitude: -70.6693, isOfflineMatch: true),
    PlaceSearchResult(name: 'Bogotá', subtitle: 'Colombia · South America', latitude: 4.7110, longitude: -74.0721, isOfflineMatch: true),
    PlaceSearchResult(name: 'Cairo', subtitle: 'Egypt · Africa', latitude: 30.0444, longitude: 31.2357, isOfflineMatch: true),
    PlaceSearchResult(name: 'Marrakech', subtitle: 'Morocco · Africa', latitude: 31.6295, longitude: -7.9811, isOfflineMatch: true),
    PlaceSearchResult(name: 'Cape Town', subtitle: 'South Africa · Africa', latitude: -33.9249, longitude: 18.4241, isOfflineMatch: true),
    PlaceSearchResult(name: 'Nairobi', subtitle: 'Kenya · Africa', latitude: -1.2921, longitude: 36.8219, isOfflineMatch: true),
    PlaceSearchResult(name: 'Lagos', subtitle: 'Nigeria · Africa', latitude: 6.5244, longitude: 3.3792, isOfflineMatch: true),
    PlaceSearchResult(name: 'Johannesburg', subtitle: 'South Africa · Africa', latitude: -26.2041, longitude: 28.0473, isOfflineMatch: true),
    PlaceSearchResult(name: 'Zanzibar', subtitle: 'Tanzania · Africa', latitude: -6.1659, longitude: 39.2026, isOfflineMatch: true),
    PlaceSearchResult(name: 'Sydney', subtitle: 'Australia · Oceania', latitude: -33.8688, longitude: 151.2093, isOfflineMatch: true),
    PlaceSearchResult(name: 'Melbourne', subtitle: 'Australia · Oceania', latitude: -37.8136, longitude: 144.9631, isOfflineMatch: true),
    PlaceSearchResult(name: 'Auckland', subtitle: 'New Zealand · Oceania', latitude: -36.8509, longitude: 174.7645, isOfflineMatch: true),
    PlaceSearchResult(name: 'Queenstown', subtitle: 'New Zealand · Oceania', latitude: -45.0312, longitude: 168.6626, isOfflineMatch: true),
    PlaceSearchResult(name: 'Fiji (Suva)', subtitle: 'Fiji · Oceania', latitude: -18.1416, longitude: 178.4419, isOfflineMatch: true),
    PlaceSearchResult(name: 'McMurdo Station', subtitle: 'Ross Island · Antarctica', latitude: -77.8463, longitude: 166.6682, isOfflineMatch: true),
  ];
}
