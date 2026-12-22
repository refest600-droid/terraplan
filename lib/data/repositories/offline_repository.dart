import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import '../../domain/models/offline_region_item.dart';
import '../services/local_storage_service.dart';
import '../services/offline_map_service.dart';

class OfflineRepository {
  OfflineRepository({
    required OfflineMapService mapService,
    required LocalStorageService storage,
  }) : _mapService = mapService,
       _storage = storage;

  final OfflineMapService _mapService;
  final LocalStorageService _storage;

  Future<void> initialize() async {
    await _mapService.configureTileLimit(20000);
    final offline = await _storage.loadOfflineMode();
    await _mapService.setOfflineMode(offline);
  }

  Future<bool> loadOfflineMode() => _storage.loadOfflineMode();

  Future<void> setOfflineMode(bool offline) async {
    await _storage.saveOfflineMode(offline);
    await _mapService.setOfflineMode(offline);
  }

  Future<String> loadMapStyleId() => _storage.loadMapStyleId();

  Future<void> saveMapStyleId(String styleId) =>
      _storage.saveMapStyleId(styleId);

  Future<List<DownloadedRegionInfo>> getDownloadedRegions() async {
    final regions = await _mapService.listRegions();
    final sizes = await _storage.loadRegionSizes();
    return regions.map((r) {
      final meta = r.metadata;
      final name = (meta['name'] as String?) ?? 'Saved Region #${r.id}';
      final continent = (meta['continent'] as String?) ?? 'Custom Area';
      final storedBytes =
          sizes['${r.id}'] ?? (meta['bytes'] as num?)?.toInt() ?? 0;
      return DownloadedRegionInfo(
        id: r.id,
        name: name,
        continent: continent,
        bounds: r.definition.bounds,
        minZoom: r.definition.minZoom,
        maxZoom: r.definition.maxZoom,
        styleUrl: r.definition.mapStyleUrl,
        sizeBytes: storedBytes,
        resourceCount: (meta['resources'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  Future<void> recordRegionSize(int regionId, int bytes) async {
    final sizes = await _storage.loadRegionSizes();
    sizes['$regionId'] = bytes;
    await _storage.saveRegionSizes(sizes);
  }

  Future<ml.OfflineRegion> downloadRegion({
    required ml.LatLngBounds bounds,
    required String styleUrl,
    required double minZoom,
    required double maxZoom,
    required String name,
    required String continent,
    required void Function(ml.DownloadRegionStatus status) onEvent,
  }) {
    return _mapService.downloadRegion(
      bounds: bounds,
      styleUrl: styleUrl,
      minZoom: minZoom,
      maxZoom: maxZoom,
      metadata: {
        'name': name,
        'continent': continent,
        'downloadedAt': DateTime.now().toIso8601String(),
      },
      onEvent: onEvent,
    );
  }

  Future<void> deleteRegion(int id) async {
    await _mapService.deleteRegion(id);
    final sizes = await _storage.loadRegionSizes();
    sizes.remove('$id');
    await _storage.saveRegionSizes(sizes);
  }
}
