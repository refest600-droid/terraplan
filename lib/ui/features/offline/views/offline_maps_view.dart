import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../data/services/update_check_service.dart';
import '../../../core/map_styles.dart';
import '../../itineraries/view_models/trips_view_model.dart';
import '../../map/view_models/map_view_model.dart';
import '../../updates/update_dialog.dart';
import '../view_models/offline_view_model.dart';

class OfflineMapsView extends StatelessWidget {
  const OfflineMapsView({
    super.key,
    required this.offlineViewModel,
    required this.tripsViewModel,
    required this.mapViewModel,
    required this.onJumpToMap,
    this.updateCheckService,
  });

  final OfflineViewModel offlineViewModel;
  final TripsViewModel tripsViewModel;
  final MapViewModel mapViewModel;
  final VoidCallback onJumpToMap;
  final UpdateCheckService? updateCheckService;

  Future<void> _manualUpdateCheck(BuildContext context) async {
    final service = updateCheckService ?? UpdateCheckService();
    final info = await service.checkForUpdates();
    if (!context.mounted) return;
    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not reach update server. Check your connection.'),
        ),
      );
      return;
    }
    if (info.isUpdateAvailable) {
      await AppUpdateDialog.show(context, info);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'You are up to date (v${info.currentVersion}, build ${info.currentBuild}).',
          ),
        ),
      );
    }
  }

  Future<void> _openExternal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Offline Maps',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh cached regions',
            onPressed: offlineViewModel.refreshRegions,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([offlineViewModel, tripsViewModel]),
        builder: (context, _) {
          final downloads = offlineViewModel.activeDownloads.values.toList();
          final regions = offlineViewModel.downloadedRegions;
          final activeTrip = tripsViewModel.activeTrip;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
            children: [
              // Offline Mode Toggle & Storage Banner
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: CircleAvatar(
                          backgroundColor: offlineViewModel.isOfflineMode
                              ? Colors.amber.withValues(alpha: 0.2)
                              : const Color(0xFF10B981).withValues(alpha: 0.16),
                          child: Icon(
                            offlineViewModel.isOfflineMode
                                ? Icons.airplanemode_active_rounded
                                : Icons.wifi_rounded,
                            color: offlineViewModel.isOfflineMode
                                ? Colors.amber.shade800
                                : const Color(0xFF059669),
                          ),
                        ),
                        title: const Text(
                          'Offline Mode',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          offlineViewModel.hasNetwork
                              ? 'When enabled, maps load strictly from device cache.'
                              : 'No internet detected — using cached regions & 3D globe.',
                        ),
                        value: offlineViewModel.isOfflineMode,
                        onChanged: offlineViewModel.setOfflineMode,
                      ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _StorageMetric(
                              label: 'Downloaded Packs',
                              value: '${regions.length}',
                            ),
                          ),
                          Expanded(
                            child: _StorageMetric(
                              label: 'Map Cache Used',
                              value: offlineViewModel.formattedTotalStorage,
                            ),
                          ),
                          Expanded(
                            child: _StorageMetric(
                              label: '3D Continents',
                              value: 'Bundled',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              if (offlineViewModel.statusMessage != null) ...[
                const SizedBox(height: 10),
                Card(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.info_outline_rounded, size: 20),
                    title: Text(offlineViewModel.statusMessage!),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: offlineViewModel.clearStatusMessage,
                    ),
                  ),
                ),
              ],

              // Active Downloads
              if (downloads.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'Downloading Now',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ...downloads.map(
                  (d) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.downloading_rounded, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  d.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text('${d.progress.toStringAsFixed(0)}%'),
                            ],
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(value: d.progress / 100.0),
                          if (d.requiredResources > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                '${d.completedResources} / ${d.requiredResources} tiles · ${(d.bytesDownloaded / (1024 * 1024)).toStringAsFixed(1)} MB',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],

              // Quick download active trip area
              if (activeTrip != null && activeTrip.allStops.isNotEmpty) ...[
                const SizedBox(height: 18),
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer
                      .withValues(alpha: 0.6),
                  child: ListTile(
                    leading: const Icon(Icons.luggage_rounded),
                    title: Text(
                      'Download "${activeTrip.name}" Area',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Cache ${activeTrip.totalStops} itinerary stops for offline travel.',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () =>
                          offlineViewModel.downloadTripRegion(activeTrip),
                      child: const Text('Save'),
                    ),
                  ),
                ),
              ],

              // Saved regions on device
              const SizedBox(height: 20),
              Text(
                'Saved On Device',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (regions.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      'No offline map packs saved yet. Your 3D Globe with all 7 continents is always bundled offline — download any city pack below for offline streets & 3D buildings.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ...regions.map(
                  (region) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.offline_pin_rounded),
                      ),
                      title: Text(
                        region.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${region.continent} · ${region.formattedSize} · z${region.minZoom.toInt()}–${region.maxZoom.toInt()}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Delete region',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => offlineViewModel.deleteRegion(region),
                      ),
                      onTap: () {
                        final centerLat =
                            (region.bounds.southwest.latitude +
                                region.bounds.northeast.latitude) /
                            2;
                        final centerLng =
                            (region.bounds.southwest.longitude +
                                region.bounds.northeast.longitude) /
                            2;
                        mapViewModel.focusLocation(
                          latitude: centerLat,
                          longitude: centerLng,
                          mapZoom: region.maxZoom >= 12 ? 12.0 : 3.0,
                          tilt: 48,
                          switchToMap: true,
                        );
                        onJumpToMap();
                      },
                    ),
                  ),
                ),

              // Curated city & continent packs
              const SizedBox(height: 22),
              Text(
                'Downloadable Map Packs',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'OpenStreetMap / OpenFreeMap vector tiles — free & offline-friendly.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              ...MapStyles.offlinePresets.map((preset) {
                final isDownloading = offlineViewModel.activeDownloads
                    .containsKey(preset.id);
                final alreadySaved = regions.any(
                  (r) => r.name.toLowerCase() == preset.name.toLowerCase(),
                );
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: alreadySaved
                          ? const Color(0xFF10B981).withValues(alpha: 0.16)
                          : Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: Icon(
                        alreadySaved
                            ? Icons.check_circle_rounded
                            : Icons.public_rounded,
                        color: alreadySaved ? const Color(0xFF059669) : null,
                      ),
                    ),
                    title: Text(
                      preset.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${preset.continent} · ~${preset.estimatedMb.toInt()} MB · z${preset.minZoom.toInt()}–${preset.maxZoom.toInt()}',
                    ),
                    trailing: isDownloading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : FilledButton.tonalIcon(
                            onPressed: alreadySaved
                                ? () {
                                    mapViewModel.focusLocation(
                                      latitude: preset.center.latitude,
                                      longitude: preset.center.longitude,
                                      mapZoom: preset.maxZoom >= 12 ? 12.0 : 2.5,
                                      switchToMap: true,
                                    );
                                    onJumpToMap();
                                  }
                                : () => offlineViewModel.downloadPreset(preset),
                            icon: Icon(
                              alreadySaved
                                  ? Icons.map_rounded
                                  : Icons.download_rounded,
                              size: 18,
                            ),
                            label: Text(alreadySaved ? 'Open' : 'Get'),
                          ),
                  ),
                );
              }),
              const SizedBox(height: 18),
              Text(
                'App Updates & Links',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.system_update_rounded),
                      title: const Text('Check for App Updates'),
                      subtitle: const Text(
                        'Checks latest version manifest and prompts if a new build is live.',
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () => _manualUpdateCheck(context),
                        child: const Text('Check'),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.public_rounded),
                      title: const Text('Open Web Browser Version'),
                      subtitle: const Text(UpdateCheckService.defaultWebUrl),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                      onTap: () =>
                          _openExternal(UpdateCheckService.defaultWebUrl),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.android_rounded),
                      title: const Text('Download Latest Android APK'),
                      subtitle: const Text('ARM64 release build'),
                      trailing: const Icon(Icons.download_rounded, size: 18),
                      onTap: () =>
                          _openExternal(UpdateCheckService.defaultApkUrl),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StorageMetric extends StatelessWidget {
  const _StorageMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
