import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import '../../../../domain/models/place_result.dart';
import '../../../../domain/models/trip_itinerary.dart';
import '../../../core/map_styles.dart';
import '../../itineraries/view_models/trips_view_model.dart';
import '../../itineraries/views/stop_editor_sheet.dart';
import '../../offline/view_models/offline_view_model.dart';
import '../view_models/map_view_model.dart';
import 'globe_3d_widget.dart';
import 'place_search_sheet.dart';

class ExploreMapView extends StatefulWidget {
  const ExploreMapView({
    super.key,
    required this.mapViewModel,
    required this.tripsViewModel,
    required this.offlineViewModel,
    required this.onOpenOfflineTab,
    required this.onOpenTripsTab,
  });

  final MapViewModel mapViewModel;
  final TripsViewModel tripsViewModel;
  final OfflineViewModel offlineViewModel;
  final VoidCallback onOpenOfflineTab;
  final VoidCallback onOpenTripsTab;

  @override
  State<ExploreMapView> createState() => _ExploreMapViewState();
}

class _ExploreMapViewState extends State<ExploreMapView> {
  static const String _routeSourceId = 'terraplan_route_source';
  static const String _routeLayerId = 'terraplan_route_layer';
  static const String _stopsSourceId = 'terraplan_stops_source';
  static const String _stopsLayerId = 'terraplan_stops_layer';

  ml.MapLibreMapController? _mapController;
  bool _styleLoaded = false;
  bool _sourcesAdded = false;
  int _lastAppliedMoveVersion = -1;
  String? _lastStyleId;

  @override
  void initState() {
    super.initState();
    _lastStyleId = widget.offlineViewModel.activeStyleId;
    widget.mapViewModel.addListener(_onMapStateChanged);
    widget.tripsViewModel.addListener(_onTripsChanged);
    widget.offlineViewModel.addListener(_onOfflineChanged);
  }

  @override
  void dispose() {
    widget.mapViewModel.removeListener(_onMapStateChanged);
    widget.tripsViewModel.removeListener(_onTripsChanged);
    widget.offlineViewModel.removeListener(_onOfflineChanged);
    super.dispose();
  }

  void _onMapStateChanged() {
    if (!widget.mapViewModel.isGlobeMode &&
        _mapController != null &&
        widget.mapViewModel.cameraMoveVersion != _lastAppliedMoveVersion) {
      _applyPendingCameraTarget();
    }
  }

  void _onTripsChanged() {
    if (_styleLoaded && _mapController != null) {
      unawaited(_syncTripOverlays());
    }
  }

  void _onOfflineChanged() {
    final nextStyle = widget.offlineViewModel.activeStyleId;
    if (nextStyle != _lastStyleId) {
      _lastStyleId = nextStyle;
      _styleLoaded = false;
      _sourcesAdded = false;
    }
  }

  Future<void> _applyPendingCameraTarget() async {
    final controller = _mapController;
    if (controller == null) return;
    final target = widget.mapViewModel.consumePendingMapTarget();
    if (target == null) return;
    _lastAppliedMoveVersion = widget.mapViewModel.cameraMoveVersion;
    try {
      await controller.animateCamera(
        ml.CameraUpdate.newCameraPosition(
          ml.CameraPosition(
            target: ml.LatLng(target.latitude, target.longitude),
            zoom: target.zoom,
            tilt: target.tilt,
          ),
        ),
      );
    } catch (_) {
      // Ignore if controller detached mid-animation.
    }
  }

  Future<void> _onMapStyleLoaded() async {
    final controller = _mapController;
    if (controller == null) return;
    _styleLoaded = true;
    _sourcesAdded = false;

    try {
      await controller.setLight(
        const ml.LightProperties(
          anchor: 'viewport',
          position: [1.15, 210, 35],
          intensity: 0.45,
        ),
      );
    } catch (_) {
      // Optional visual enhancement.
    }

    await _syncTripOverlays();
    await _applyPendingCameraTarget();
  }

  Future<void> _syncTripOverlays() async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;

    final activeTrip = widget.tripsViewModel.activeTrip;
    final stops = activeTrip?.allStops ?? const <ItineraryStop>[];

    final routeGeoJson = <String, dynamic>{
      'type': 'FeatureCollection',
      'features': stops.length >= 2
          ? [
              {
                'type': 'Feature',
                'properties': {'name': activeTrip?.name ?? 'Route'},
                'geometry': {
                  'type': 'LineString',
                  'coordinates': stops
                      .map((s) => [s.longitude, s.latitude])
                      .toList(),
                },
              },
            ]
          : <Map<String, dynamic>>[],
    };

    final stopsGeoJson = <String, dynamic>{
      'type': 'FeatureCollection',
      'features': [
        for (var i = 0; i < stops.length; i++)
          {
            'type': 'Feature',
            'properties': {
              'title': stops[i].title,
              'index': i + 1,
              'color': _hexColor(stops[i].category.color),
            },
            'geometry': {
              'type': 'Point',
              'coordinates': [stops[i].longitude, stops[i].latitude],
            },
          },
      ],
    };

    try {
      if (!_sourcesAdded) {
        await controller.addGeoJsonSource(_routeSourceId, routeGeoJson);
        await controller.addLineLayer(
          _routeSourceId,
          _routeLayerId,
          const ml.LineLayerProperties(
            lineColor: '#0EA5E9',
            lineWidth: 4.0,
            lineOpacity: 0.88,
            lineCap: 'round',
            lineJoin: 'round',
          ),
        );
        await controller.addGeoJsonSource(_stopsSourceId, stopsGeoJson);
        await controller.addCircleLayer(
          _stopsSourceId,
          _stopsLayerId,
          const ml.CircleLayerProperties(
            circleRadius: 8.0,
            circleColor: ['get', 'color'],
            circleStrokeWidth: 2.5,
            circleStrokeColor: '#FFFFFF',
          ),
        );
        _sourcesAdded = true;
      } else {
        await controller.setGeoJsonSource(_routeSourceId, routeGeoJson);
        await controller.setGeoJsonSource(_stopsSourceId, stopsGeoJson);
      }
    } catch (_) {
      // Ignore transient style reload races.
    }
  }

  String _hexColor(Color c) {
    final value = c.toARGB32() & 0xFFFFFF;
    return '#${value.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Future<void> _openPinCreator({
    required double lat,
    required double lng,
    String initialTitle = '',
    String initialAddress = '',
  }) async {
    var trips = widget.tripsViewModel.trips;
    if (trips.isEmpty) {
      final created = await widget.tripsViewModel.createTrip(
        name: 'My Trip',
        destination: initialTitle.isNotEmpty ? initialTitle : 'Global Route',
        startDate: DateTime.now(),
        dayCount: 3,
      );
      trips = [created];
    }

    if (!mounted) return;
    final activeTrip = widget.tripsViewModel.activeTrip ?? trips.first;
    final result = await showModalBottomSheet<StopEditorResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => StopEditorSheet(
        trips: trips,
        initialTripId: activeTrip.id,
        initialDayNumber: activeTrip.days.first.dayNumber,
        initialLat: lat,
        initialLng: lng,
        initialTitle: initialTitle,
        initialAddress: initialAddress,
      ),
    );
    if (result == null) return;
    await widget.tripsViewModel.addStop(
      tripId: result.tripId,
      dayNumber: result.dayNumber,
      title: result.title,
      latitude: result.latitude,
      longitude: result.longitude,
      category: result.category,
      timeLabel: result.timeLabel,
      notes: result.notes,
      address: result.address,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved "${result.title}" to Day ${result.dayNumber}.')),
      );
    }
  }

  void _openSearch() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PlaceSearchSheet(
        mapViewModel: widget.mapViewModel,
        offlineMode: widget.offlineViewModel.effectiveOffline,
        onSelectPlace: (PlaceSearchResult place) {
          widget.mapViewModel.focusLocation(
            latitude: place.latitude,
            longitude: place.longitude,
            globeZoom: 2.2,
            mapZoom: 12.2,
            tilt: 50,
            switchToMap: !widget.mapViewModel.isGlobeMode,
          );
        },
        onAddToTrip: (PlaceSearchResult place) {
          widget.mapViewModel.focusLocation(
            latitude: place.latitude,
            longitude: place.longitude,
            globeZoom: 2.2,
            mapZoom: 12.5,
            tilt: 50,
          );
          _openPinCreator(
            lat: place.latitude,
            lng: place.longitude,
            initialTitle: place.name,
            initialAddress: place.subtitle,
          );
        },
      ),
    );
  }

  void _openStylePicker() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        final current = widget.offlineViewModel.activeStyleId;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Map Layer & Style',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Powered by OpenFreeMap / OpenStreetMap (free, no API key)',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                RadioGroup<String>(
                  groupValue: current,
                  onChanged: (val) {
                    if (val != null) {
                      widget.offlineViewModel.setMapStyle(val);
                    }
                    Navigator.of(context).pop();
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: MapStyles.options
                        .map(
                          (style) => RadioListTile<String>(
                            value: style.id,
                            title: Text(style.name),
                            subtitle: Text(style.subtitle),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _downloadCurrentArea() async {
    final bounds = widget.mapViewModel.buildCurrentViewportBounds(
      halfSpanDegrees: 0.28,
    );
    final label =
        'Area (${widget.mapViewModel.focusLat.toStringAsFixed(2)}, ${widget.mapViewModel.focusLng.toStringAsFixed(2)})';
    await widget.offlineViewModel.downloadCustomRegion(
      regionKey: 'viewport_${widget.mapViewModel.focusLat.toStringAsFixed(2)}_${widget.mapViewModel.focusLng.toStringAsFixed(2)}',
      name: label,
      continent: 'Custom Viewport',
      bounds: bounds,
      minZoom: 6,
      maxZoom: 13,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Queued offline download for $label.'),
          action: SnackBarAction(
            label: 'Manage',
            onPressed: widget.onOpenOfflineTab,
          ),
        ),
      );
    }
  }

  void _showStopPreview(ItineraryStop stop) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: stop.category.color.withValues(alpha: 0.16),
                      child: Icon(stop.category.icon, color: stop.category.color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stop.title,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            [
                              stop.category.label,
                              if (stop.timeLabel.isNotEmpty) stop.timeLabel,
                            ].join(' · '),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (stop.notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(stop.notes),
                ],
                const SizedBox(height: 10),
                Text(
                  '${stop.latitude.toStringAsFixed(4)}, ${stop.longitude.toStringAsFixed(4)}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.mapViewModel.focusLocation(
                            latitude: stop.latitude,
                            longitude: stop.longitude,
                            mapZoom: 15.0,
                            tilt: 55.0,
                            switchToMap: true,
                          );
                        },
                        icon: const Icon(Icons.view_in_ar_rounded),
                        label: const Text('Zoom 3D Buildings'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onOpenTripsTab();
                      },
                      icon: const Icon(Icons.list_alt_rounded),
                      label: const Text('Itinerary'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _toggleTilt() async {
    widget.mapViewModel.toggle3dTilt();
    final controller = _mapController;
    if (controller == null) return;
    final targetTilt = widget.mapViewModel.is3dTilted ? 52.0 : 0.0;
    try {
      await controller.animateCamera(
        ml.CameraUpdate.newCameraPosition(
          ml.CameraPosition(
            target: ml.LatLng(
              widget.mapViewModel.focusLat,
              widget.mapViewModel.focusLng,
            ),
            zoom: widget.mapViewModel.mapZoom,
            tilt: targetTilt,
          ),
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.mapViewModel,
        widget.tripsViewModel,
        widget.offlineViewModel,
      ]),
      builder: (context, _) {
        final isGlobe = widget.mapViewModel.isGlobeMode;
        final activeTrip = widget.tripsViewModel.activeTrip;
        final stops = activeTrip?.allStops ?? const <ItineraryStop>[];
        final isOffline = widget.offlineViewModel.effectiveOffline;

        return Stack(
          children: [
            // Base map layer: either Offline-Ready 3D Globe or Native MapLibre 3D Vector Map
            Positioned.fill(
              child: isGlobe
                  ? Globe3dWidget(
                      atlas: widget.mapViewModel.worldAtlas,
                      stops: stops,
                      centerLat: widget.mapViewModel.focusLat,
                      centerLng: widget.mapViewModel.focusLng,
                      zoom: widget.mapViewModel.globeZoom,
                      cameraVersion: widget.mapViewModel.cameraMoveVersion,
                      routeColor: activeTrip?.accentColor ?? const Color(0xFF38BDF8),
                      onCameraChanged: (lat, lng, zoom) {
                        widget.mapViewModel.updateGlobeCamera(
                          lat: lat,
                          lng: lng,
                          zoom: zoom,
                        );
                      },
                      onLongPressLocation: (lat, lng) =>
                          _openPinCreator(lat: lat, lng: lng),
                      onStopTapped: _showStopPreview,
                    )
                  : _buildMapLibreView(),
            ),

            // Top floating search & mode bar
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      elevation: 6,
                      shadowColor: Colors.black26,
                      borderRadius: BorderRadius.circular(18),
                      color: Theme.of(context).colorScheme.surface
                          .withValues(alpha: 0.94),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: _openSearch,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isOffline
                                      ? 'Search offline places…'
                                      : 'Search continents, cities, landmarks…',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isOffline)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'OFFLINE',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Continents quick-jump strip
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: MapStyles.continents.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final c = MapStyles.continents[index];
                          return ActionChip(
                            label: Text(
                              c.name,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .surface
                                .withValues(alpha: 0.9),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                            onPressed: () {
                              widget.mapViewModel.focusLocation(
                                latitude: c.lat,
                                longitude: c.lng,
                                globeZoom: c.globeZoom,
                                mapZoom: c.mapZoom,
                                tilt: isGlobe ? 48 : 35,
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Right floating action stack
            Positioned(
              right: 14,
              bottom: 108,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MapFab(
                    tooltip: isGlobe
                        ? 'Switch to Live 3D Vector Map'
                        : 'Switch to 3D Globe',
                    icon: isGlobe ? Icons.map_rounded : Icons.public_rounded,
                    highlight: true,
                    label: isGlobe ? '3D Map' : 'Globe',
                    onTap: () => widget.mapViewModel.setGlobeMode(!isGlobe),
                  ),
                  const SizedBox(height: 10),
                  if (!isGlobe) ...[
                    _MapFab(
                      tooltip: 'Toggle 3D tilt',
                      icon: Icons.view_in_ar_rounded,
                      label: widget.mapViewModel.is3dTilted ? '3D' : '2D',
                      onTap: _toggleTilt,
                    ),
                    const SizedBox(height: 10),
                    _MapFab(
                      tooltip: 'Change map style',
                      icon: Icons.layers_rounded,
                      onTap: _openStylePicker,
                    ),
                    const SizedBox(height: 10),
                    _MapFab(
                      tooltip: 'Save this area offline',
                      icon: Icons.download_for_offline_rounded,
                      onTap: _downloadCurrentArea,
                    ),
                    const SizedBox(height: 10),
                  ],
                  _MapFab(
                    tooltip: 'Drop custom pin at center',
                    icon: Icons.add_location_alt_rounded,
                    onTap: () => _openPinCreator(
                      lat: widget.mapViewModel.focusLat,
                      lng: widget.mapViewModel.focusLng,
                    ),
                  ),
                ],
              ),
            ),

            // Bottom active trip pill & hint
            Positioned(
              left: 14,
              right: 84,
              bottom: 16,
              child: Material(
                elevation: 4,
                shadowColor: Colors.black26,
                borderRadius: BorderRadius.circular(18),
                color: Theme.of(context).colorScheme.surface
                    .withValues(alpha: 0.94),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: widget.onOpenTripsTab,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: (activeTrip?.accentColor ?? const Color(0xFF0EA5E9))
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            activeTrip == null
                                ? Icons.route_rounded
                                : Icons.luggage_rounded,
                            color: activeTrip?.accentColor ?? const Color(0xFF0EA5E9),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activeTrip?.name ?? 'No Active Trip Yet',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                activeTrip == null
                                    ? 'Long-press map to pin a stop'
                                    : '${activeTrip.days.length} days · ${activeTrip.totalStops} stops',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMapLibreView() {
    if (kIsWeb) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Live MapLibre 3D vector view with offline storage runs natively on Android and iOS.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      );
    }

    return ml.MapLibreMap(
      key: ValueKey('map_${widget.offlineViewModel.activeStyleId}'),
      styleString: widget.offlineViewModel.activeStyle.url,
      initialCameraPosition: ml.CameraPosition(
        target: ml.LatLng(
          widget.mapViewModel.focusLat,
          widget.mapViewModel.focusLng,
        ),
        zoom: widget.mapViewModel.mapZoom,
        tilt: widget.mapViewModel.is3dTilted ? 45.0 : 0.0,
      ),
      compassEnabled: true,
      rotateGesturesEnabled: true,
      tiltGesturesEnabled: true,
      trackCameraPosition: true,
      onMapCreated: (controller) {
        _mapController = controller;
      },
      onStyleLoadedCallback: _onMapStyleLoaded,
      onCameraIdle: () {
        final cam = _mapController?.cameraPosition;
        if (cam != null) {
          widget.mapViewModel.updateMapCamera(
            lat: cam.target.latitude,
            lng: cam.target.longitude,
            zoom: cam.zoom,
          );
        }
      },
      onMapLongClick: (_, latLng) {
        _openPinCreator(lat: latLng.latitude, lng: latLng.longitude);
      },
    );
  }
}

class _MapFab extends StatelessWidget {
  const _MapFab({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.label,
    this.highlight = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = highlight ? scheme.primary : scheme.surface.withValues(alpha: 0.94);
    final fg = highlight ? scheme.onPrimary : scheme.onSurface;

    return Tooltip(
      message: tooltip,
      child: Material(
        elevation: 5,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(16),
        color: bg,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: label == null ? 12 : 10,
              vertical: 10,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: fg, size: 22),
                if (label != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    label!,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
