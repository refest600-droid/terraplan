import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

class OfflineMapService {
  Future<void> configureTileLimit([int limit = 15000]) async {
    if (kIsWeb) return;
    try {
      await ml.setOfflineTileCountLimit(limit);
    } catch (_) {
      // Ignore on unsupported test/desktop hosts.
    }
  }

  Future<void> setOfflineMode(bool offline) async {
    if (kIsWeb) return;
    try {
      await ml.setOffline(offline);
    } catch (_) {
      // Ignore on unsupported test/desktop hosts.
    }
  }

  Future<List<ml.OfflineRegion>> listRegions() async {
    if (kIsWeb) return const [];
    try {
      return await ml.getListOfRegions();
    } catch (_) {
      return const [];
    }
  }

  Future<ml.OfflineRegion> downloadRegion({
    required ml.LatLngBounds bounds,
    required String styleUrl,
    required double minZoom,
    required double maxZoom,
    required Map<String, dynamic> metadata,
    required void Function(ml.DownloadRegionStatus status) onEvent,
  }) {
    final definition = ml.OfflineRegionDefinition(
      bounds: bounds,
      mapStyleUrl: styleUrl,
      minZoom: minZoom,
      maxZoom: maxZoom,
      includeIdeographs: false,
    );
    return ml.downloadOfflineRegion(
      definition,
      metadata: metadata,
      onEvent: onEvent,
    );
  }

  Future<void> deleteRegion(int id) async {
    if (kIsWeb) return;
    await ml.deleteOfflineRegion(id);
  }
}
