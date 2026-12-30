import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../../../../data/services/geocoding_service.dart';
import '../../../../data/services/world_data_service.dart';
import '../../../../domain/models/place_result.dart';
import '../../../../domain/models/world_geometry.dart';

class CameraTarget {
  const CameraTarget({
    required this.latitude,
    required this.longitude,
    this.zoom = 12.5,
    this.tilt = 45.0,
    this.bearing = 0.0,
    this.switchToMap = false,
  });

  final double latitude;
  final double longitude;
  final double zoom;
  final double tilt;
  final double bearing;
  final bool switchToMap;
}

class MapViewModel extends ChangeNotifier {
  MapViewModel({
    required WorldDataService worldDataService,
    required GeocodingService geocodingService,
  }) : _worldDataService = worldDataService,
       _geocodingService = geocodingService;

  final WorldDataService _worldDataService;
  final GeocodingService _geocodingService;

  WorldAtlasData _worldAtlas = WorldAtlasData.empty;
  WorldAtlasData get worldAtlas => _worldAtlas;

  /// On Web, open directly on the live MapLibre 3D globe so spinning and
  /// zooming seamlessly reveals cities, districts, neighborhoods, and streets.
  /// On mobile, open on the offline 3D globe and auto-handoff on zoom-in.
  bool _isGlobeMode = !kIsWeb;
  bool get isGlobeMode => _isGlobeMode;

  /// Controls MapLibre GL JS projection on Web (`globe` vs `mercator`).
  bool _useGlobeProjection = true;
  bool get useGlobeProjection => _useGlobeProjection;

  bool _is3dTilted = !kIsWeb;
  bool get is3dTilted => _is3dTilted;

  // Viewing component toggles
  bool _showBuildings3d = true;
  bool get showBuildings3d => _showBuildings3d;

  bool _showTerrain3d = false;
  bool get showTerrain3d => _showTerrain3d;

  bool _showLabels = true;
  bool get showLabels => _showLabels;

  bool _showRoads = true;
  bool get showRoads => _showRoads;

  bool _showTripOverlay = true;
  bool get showTripOverlay => _showTripOverlay;

  // Shared focus target so Globe and 3D Vector Map stay in sync.
  double _focusLat = 28.0;
  double get focusLat => _focusLat;

  double _focusLng = 20.0;
  double get focusLng => _focusLng;

  double _globeZoom = 1.05;
  double get globeZoom => _globeZoom;

  double _mapZoom = kIsWeb ? 1.85 : 3.2;
  double get mapZoom => _mapZoom;

  int _cameraMoveVersion = 0;
  int get cameraMoveVersion => _cameraMoveVersion;

  CameraTarget? _pendingMapTarget;
  CameraTarget? get pendingMapTarget => _pendingMapTarget;

  bool _isSearching = false;
  bool get isSearching => _isSearching;

  List<PlaceSearchResult> _searchResults = const [];
  List<PlaceSearchResult> get searchResults => _searchResults;

  String get detailLevelLabel {
    final z = _isGlobeMode ? (_globeZoom * 1.45) : _mapZoom;
    if (z < 2.8) return '3D Globe · Continents';
    if (z < 5.8) return 'Countries & Regions';
    if (z < 9.5) return 'Cities & Highways';
    if (z < 12.5) return 'Districts & Suburbs';
    if (z < 15.0) return 'Neighborhoods & Streets';
    return 'Street & 3D Buildings';
  }

  Future<void> loadWorldAtlas() async {
    try {
      _worldAtlas = await _worldDataService.loadWorldAtlas();
      notifyListeners();
    } catch (_) {
      _worldAtlas = WorldAtlasData.empty;
    }
  }

  void setGlobeMode(bool useGlobe) {
    if (_isGlobeMode == useGlobe) return;
    _isGlobeMode = useGlobe;
    notifyListeners();
  }

  void setGlobeProjection(bool enabled) {
    if (_useGlobeProjection == enabled) return;
    _useGlobeProjection = enabled;
    notifyListeners();
  }

  void toggle3dTilt() {
    _is3dTilted = !_is3dTilted;
    notifyListeners();
  }

  void setShowBuildings3d(bool value) {
    if (_showBuildings3d == value) return;
    _showBuildings3d = value;
    notifyListeners();
  }

  void setShowTerrain3d(bool value) {
    if (_showTerrain3d == value) return;
    _showTerrain3d = value;
    notifyListeners();
  }

  void setShowLabels(bool value) {
    if (_showLabels == value) return;
    _showLabels = value;
    notifyListeners();
  }

  void setShowRoads(bool value) {
    if (_showRoads == value) return;
    _showRoads = value;
    notifyListeners();
  }

  void setShowTripOverlay(bool value) {
    if (_showTripOverlay == value) return;
    _showTripOverlay = value;
    notifyListeners();
  }

  void updateGlobeCamera({
    required double lat,
    required double lng,
    required double zoom,
  }) {
    _focusLat = lat.clamp(-85.0, 85.0);
    _focusLng = ((lng + 180) % 360 + 360) % 360 - 180;
    _globeZoom = zoom.clamp(0.85, 5.5);
    notifyListeners();
  }

  void updateMapCamera({
    required double lat,
    required double lng,
    required double zoom,
  }) {
    _focusLat = lat.clamp(-85.0, 85.0);
    _focusLng = ((lng + 180) % 360 + 360) % 360 - 180;
    _mapZoom = zoom.clamp(0.5, 20.0);
    notifyListeners();
  }

  void focusLocation({
    required double latitude,
    required double longitude,
    double? globeZoom,
    double mapZoom = 12.5,
    double tilt = 48.0,
    double bearing = 0.0,
    bool switchToMap = false,
  }) {
    _focusLat = latitude.clamp(-85.0, 85.0);
    _focusLng = longitude;
    if (globeZoom != null) {
      _globeZoom = globeZoom.clamp(0.85, 5.5);
    }
    _mapZoom = mapZoom;
    _is3dTilted = tilt > 5;
    if (kIsWeb) {
      _isGlobeMode = false;
    } else if (switchToMap) {
      _isGlobeMode = false;
    }
    _pendingMapTarget = CameraTarget(
      latitude: latitude,
      longitude: longitude,
      zoom: mapZoom,
      tilt: tilt,
      bearing: bearing,
      switchToMap: switchToMap,
    );
    _cameraMoveVersion++;
    notifyListeners();
  }

  void resetToWorldGlobe() {
    _focusLat = 24.0;
    _focusLng = 18.0;
    _globeZoom = 1.0;
    _mapZoom = kIsWeb ? 1.85 : 2.5;
    _is3dTilted = false;
    _useGlobeProjection = true;
    if (!kIsWeb) {
      _isGlobeMode = true;
    }
    _pendingMapTarget = CameraTarget(
      latitude: _focusLat,
      longitude: _focusLng,
      zoom: _mapZoom,
      tilt: 0.0,
      bearing: 0.0,
    );
    _cameraMoveVersion++;
    notifyListeners();
  }

  CameraTarget? consumePendingMapTarget() {
    final target = _pendingMapTarget;
    _pendingMapTarget = null;
    return target;
  }

  LatLngBounds buildCurrentViewportBounds({double halfSpanDegrees = 0.35}) {
    return LatLngBounds(
      southwest: LatLng(
        (_focusLat - halfSpanDegrees).clamp(-85.0, 85.0),
        (_focusLng - halfSpanDegrees).clamp(-180.0, 180.0),
      ),
      northeast: LatLng(
        (_focusLat + halfSpanDegrees).clamp(-85.0, 85.0),
        (_focusLng + halfSpanDegrees).clamp(-180.0, 180.0),
      ),
    );
  }

  Future<void> searchPlaces(String query, {required bool offlineMode}) async {
    _isSearching = true;
    notifyListeners();
    try {
      _searchResults = await _geocodingService.search(
        query,
        offlineMode: offlineMode,
      );
    } finally {
      _isSearching = false;
      notifyListeners();
    }
  }

  void clearSearch() {
    _searchResults = _geocodingService.searchOffline('');
    notifyListeners();
  }
}
