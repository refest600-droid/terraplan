import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import '../../../../data/repositories/offline_repository.dart';
import '../../../../domain/models/offline_region_item.dart';
import '../../../../domain/models/trip_itinerary.dart';
import '../../../core/map_styles.dart';

class OfflineViewModel extends ChangeNotifier {
  OfflineViewModel({required OfflineRepository repository})
    : _repository = repository;

  final OfflineRepository _repository;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  bool _isOfflineMode = false;
  bool get isOfflineMode => _isOfflineMode;

  bool _hasNetwork = true;
  bool get hasNetwork => _hasNetwork;

  bool get effectiveOffline => _isOfflineMode || !_hasNetwork;

  String _activeStyleId = 'hybrid';
  String get activeStyleId => _activeStyleId;

  MapStyleOption get activeStyle => MapStyles.options.firstWhere(
    (s) => s.id == _activeStyleId,
    orElse: () => MapStyles.options.first,
  );

  List<DownloadedRegionInfo> _downloadedRegions = [];
  List<DownloadedRegionInfo> get downloadedRegions =>
      List.unmodifiable(_downloadedRegions);

  final Map<String, DownloadProgressState> _activeDownloads = {};
  Map<String, DownloadProgressState> get activeDownloads =>
      Map.unmodifiable(_activeDownloads);

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  bool _isLoadingRegions = false;
  bool get isLoadingRegions => _isLoadingRegions;

  int get totalStoredBytes =>
      _downloadedRegions.fold(0, (sum, r) => sum + r.sizeBytes);

  String get formattedTotalStorage {
    final bytes = totalStoredBytes;
    if (bytes <= 0) return '0 MB';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> initialize() async {
    await _repository.initialize();
    _isOfflineMode = await _repository.loadOfflineMode();
    _activeStyleId = await _repository.loadMapStyleId();
    notifyListeners();

    await _listenConnectivity();
    await refreshRegions();
  }

  Future<void> _listenConnectivity() async {
    try {
      final connectivity = Connectivity();
      final current = await connectivity.checkConnectivity();
      _hasNetwork = current.any((r) => r != ConnectivityResult.none);
      notifyListeners();

      _connectivitySub = connectivity.onConnectivityChanged.listen((results) {
        final connected = results.any((r) => r != ConnectivityResult.none);
        if (connected != _hasNetwork) {
          _hasNetwork = connected;
          notifyListeners();
        }
      });
    } catch (_) {
      _hasNetwork = true;
    }
  }

  Future<void> setOfflineMode(bool offline) async {
    _isOfflineMode = offline;
    _statusMessage = offline
        ? 'Offline mode enabled — reading cached maps & 3D globe only.'
        : 'Online mode enabled — live 3D tiles available.';
    notifyListeners();
    await _repository.setOfflineMode(offline);
  }

  Future<void> setMapStyle(String styleId) async {
    _activeStyleId = styleId;
    notifyListeners();
    await _repository.saveMapStyleId(styleId);
  }

  Future<void> refreshRegions() async {
    _isLoadingRegions = true;
    notifyListeners();
    try {
      _downloadedRegions = await _repository.getDownloadedRegions();
    } finally {
      _isLoadingRegions = false;
      notifyListeners();
    }
  }

  void clearStatusMessage() {
    _statusMessage = null;
    notifyListeners();
  }

  Future<void> downloadPreset(OfflinePreset preset) async {
    await downloadCustomRegion(
      regionKey: preset.id,
      name: preset.name,
      continent: preset.continent,
      bounds: preset.bounds,
      minZoom: preset.minZoom,
      maxZoom: preset.maxZoom,
    );
  }

  Future<void> downloadTripRegion(TripItinerary trip) async {
    final stops = trip.allStops;
    if (stops.isEmpty) {
      _statusMessage = 'Add at least one stop to "${trip.name}" first.';
      notifyListeners();
      return;
    }
    var minLat = stops.first.latitude;
    var maxLat = stops.first.latitude;
    var minLng = stops.first.longitude;
    var maxLng = stops.first.longitude;
    for (final s in stops) {
      if (s.latitude < minLat) minLat = s.latitude;
      if (s.latitude > maxLat) maxLat = s.latitude;
      if (s.longitude < minLng) minLng = s.longitude;
      if (s.longitude > maxLng) maxLng = s.longitude;
    }
    const pad = 0.25;
    final latSpan = (maxLat - minLat).abs();
    final lngSpan = (maxLng - minLng).abs();
    // Guard against huge intercontinental bounding boxes downloading millions of tiles.
    final maxZoom = (latSpan > 8 || lngSpan > 8) ? 7.0 : 12.0;
    final minZoom = (latSpan > 8 || lngSpan > 8) ? 2.0 : 6.0;

    final bounds = ml.LatLngBounds(
      southwest: ml.LatLng((minLat - pad).clamp(-85.0, 85.0), (minLng - pad).clamp(-180.0, 180.0)),
      northeast: ml.LatLng((maxLat + pad).clamp(-85.0, 85.0), (maxLng + pad).clamp(-180.0, 180.0)),
    );

    await downloadCustomRegion(
      regionKey: 'trip_${trip.id}',
      name: '${trip.name} Pack',
      continent: trip.destination.isEmpty ? 'Saved Trip' : trip.destination,
      bounds: bounds,
      minZoom: minZoom,
      maxZoom: maxZoom,
    );
  }

  Future<void> downloadCustomRegion({
    required String regionKey,
    required String name,
    required String continent,
    required ml.LatLngBounds bounds,
    double minZoom = 5,
    double maxZoom = 13,
  }) async {
    if (_activeDownloads.containsKey(regionKey)) return;
    if (kIsWeb) {
      _statusMessage = 'Offline tile downloads are supported on Android and iOS.';
      notifyListeners();
      return;
    }

    _activeDownloads[regionKey] = DownloadProgressState(
      regionKey: regionKey,
      label: name,
      progress: 0,
    );
    _statusMessage = 'Starting offline download for $name…';
    notifyListeners();

    int? createdRegionId;
    int lastBytes = 0;

    try {
      final region = await _repository.downloadRegion(
        bounds: bounds,
        styleUrl: activeStyle.offlineStyleUrl,
        minZoom: minZoom,
        maxZoom: maxZoom,
        name: name,
        continent: continent,
        onEvent: (status) async {
          if (status is ml.InProgress) {
            lastBytes = status.completedResourceSize;
            _activeDownloads[regionKey] = DownloadProgressState(
              regionKey: regionKey,
              label: name,
              progress: status.progress.clamp(0.0, 100.0),
              completedResources: status.completedResourceCount,
              requiredResources: status.requiredResourceCount,
              bytesDownloaded: status.completedResourceSize,
            );
            notifyListeners();
          } else if (status is ml.Success) {
            _activeDownloads.remove(regionKey);
            if (createdRegionId != null && lastBytes > 0) {
              await _repository.recordRegionSize(createdRegionId, lastBytes);
            }
            _statusMessage = '$name is now saved for offline use.';
            await refreshRegions();
          } else if (status is ml.Error) {
            _activeDownloads.remove(regionKey);
            _statusMessage =
                'Could not download $name: ${status.cause.message ?? status.cause.code}';
            notifyListeners();
          }
        },
      );
      createdRegionId = region.id;
    } catch (e) {
      _activeDownloads.remove(regionKey);
      _statusMessage = 'Download failed for $name: $e';
      notifyListeners();
    }
  }

  Future<void> deleteRegion(DownloadedRegionInfo region) async {
    try {
      await _repository.deleteRegion(region.id);
      _statusMessage = 'Deleted offline region "${region.name}".';
      await refreshRegions();
    } catch (e) {
      _statusMessage = 'Failed to delete region: $e';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }
}
