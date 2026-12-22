import 'package:maplibre_gl/maplibre_gl.dart';

class OfflinePreset {
  const OfflinePreset({
    required this.id,
    required this.name,
    required this.continent,
    required this.bounds,
    required this.estimatedMb,
    this.minZoom = 4,
    this.maxZoom = 13,
  });

  final String id;
  final String name;
  final String continent;
  final LatLngBounds bounds;
  final double estimatedMb;
  final double minZoom;
  final double maxZoom;

  LatLng get center => LatLng(
    (bounds.southwest.latitude + bounds.northeast.latitude) / 2,
    (bounds.southwest.longitude + bounds.northeast.longitude) / 2,
  );
}

class DownloadProgressState {
  const DownloadProgressState({
    required this.regionKey,
    required this.label,
    required this.progress,
    this.completedResources = 0,
    this.requiredResources = 0,
    this.bytesDownloaded = 0,
  });

  final String regionKey;
  final String label;
  final double progress; // 0.0 to 100.0
  final int completedResources;
  final int requiredResources;
  final int bytesDownloaded;
}

class DownloadedRegionInfo {
  const DownloadedRegionInfo({
    required this.id,
    required this.name,
    required this.continent,
    required this.bounds,
    required this.minZoom,
    required this.maxZoom,
    required this.styleUrl,
    this.sizeBytes = 0,
    this.resourceCount = 0,
    this.isComplete = true,
  });

  final int id;
  final String name;
  final String continent;
  final LatLngBounds bounds;
  final double minZoom;
  final double maxZoom;
  final String styleUrl;
  final int sizeBytes;
  final int resourceCount;
  final bool isComplete;

  String get formattedSize {
    if (sizeBytes <= 0) return 'Cached';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
