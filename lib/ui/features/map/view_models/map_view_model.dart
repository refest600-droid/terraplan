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
    this.switchToMap = false,
  });

  final double latitude;
  final double longitude;
  final double zoom;
  final double tilt;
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

  bool _isGlobeMode = true;
  bool get isGlobeMode => _isGlobeMode;

  bool _is3dTilted = true;
  bool get is3dTilted => _is3dTilted;

  // Shared focus target so Globe and 3D Vector Map stay in sync.
  double _focusLat = 39.0;
  double get focusLat => _focusLat;

  double _focusLng = 30.0;
  double get focusLng => _focusLng;

  double _globeZoom = 1.15;
  double get globeZoom => _globeZoom;

  double _mapZoom = 3.2;
  double get mapZoom => _mapZoom;

  int _cameraMoveVersion = 0;
  int get cameraMoveVersion => _cameraMoveVersion;

  CameraTarget? _pendingMapTarget;
  CameraTarget? get pendingMapTarget => _pendingMapTarget;

  bool _isSearching = false;
  bool get isSearching => _isSearching;

  List<PlaceSearchResult> _searchResults = const [];
  List<PlaceSearchResult> get searchResults => _searchResults;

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

  void toggle3dTilt() {
    _is3dTilted = !_is3dTilted;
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
  }

  void updateMapCamera({
    required double lat,
    required double lng,
    required double zoom,
  }) {
    _focusLat = lat.clamp(-85.0, 85.0);
    _focusLng = ((lng + 180) % 360 + 360) % 360 - 180;
    _mapZoom = zoom.clamp(0.5, 20.0);
  }

  void focusLocation({
    required double latitude,
    required double longitude,
    double? globeZoom,
    double mapZoom = 12.5,
    double tilt = 48.0,
    bool switchToMap = false,
  }) {
    _focusLat = latitude.clamp(-85.0, 85.0);
    _focusLng = longitude;
    if (globeZoom != null) {
      _globeZoom = globeZoom.clamp(0.85, 5.5);
    }
    _mapZoom = mapZoom;
    _is3dTilted = tilt > 5;
    if (switchToMap) {
      _isGlobeMode = false;
    }
    _pendingMapTarget = CameraTarget(
      latitude: latitude,
      longitude: longitude,
      zoom: mapZoom,
      tilt: tilt,
      switchToMap: switchToMap,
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
