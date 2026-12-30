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
  static const String _terrainSourceId = 'terraplan_terrain_dem';

  static const List<String> _vectorLabelLayers = [
    'waterway_line_label',
    'water_name_point_label',
    'water_name_line_label',
    'poi_r20',
    'poi_r7',
    'poi_r1',
    'poi_transit',
    'highway-name-path',
    'highway-name-minor',
    'highway-name-major',
    'highway-shield-non-us',
    'highway-shield-us-interstate',
    'road_shield_us',
    'airport',
    'label_other',
    'label_village',
    'label_town',
    'label_state',
    'label_city',
    'label_city_capital',
    'label_country_3',
    'label_country_2',
    'label_country_1',
    'hybrid-labels',
  ];

  static const List<String> _vectorRoadLayers = [
    'road_motorway_link_casing',
    'road_service_track_casing',
    'road_link_casing',
    'road_minor_casing',
    'road_secondary_tertiary_casing',
    'road_trunk_primary_casing',
    'road_motorway_casing',
    'road_path_pedestrian',
    'road_motorway_link',
    'road_service_track',
    'road_link',
    'road_minor',
    'road_secondary_tertiary',
    'road_trunk_primary',
    'road_motorway',
    'road_major_rail',
    'road_transit_rail',
    'hybrid-roads',
  ];

  ml.MapLibreMapController? _mapController;
  bool _styleLoaded = false;
  bool _sourcesAdded = false;
  bool _terrainSourceAdded = false;
  int _lastAppliedMoveVersion = -1;
  String? _lastStyleId;
  bool _lastProjectionGlobe = true;
  bool _lastShowBuildings = true;
  bool _lastShowTerrain = false;
  bool _lastShowLabels = true;
  bool _lastShowRoads = true;
  bool _lastShowTripOverlay = true;

  @override
  void initState() {
    super.initState();
    _lastStyleId = widget.offlineViewModel.activeStyleId;
    _lastProjectionGlobe = widget.mapViewModel.useGlobeProjection;
    _lastShowBuildings = widget.mapViewModel.showBuildings3d;
    _lastShowTerrain = widget.mapViewModel.showTerrain3d;
    _lastShowLabels = widget.mapViewModel.showLabels;
    _lastShowRoads = widget.mapViewModel.showRoads;
    _lastShowTripOverlay = widget.mapViewModel.showTripOverlay;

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
    final vm = widget.mapViewModel;
    if (!vm.isGlobeMode &&
        _mapController != null &&
        vm.cameraMoveVersion != _lastAppliedMoveVersion) {
      unawaited(_applyPendingCameraTarget());
    }

    if (_styleLoaded && _mapController != null) {
      if (kIsWeb && vm.useGlobeProjection != _lastProjectionGlobe) {
        _lastProjectionGlobe = vm.useGlobeProjection;
        unawaited(_applyProjectionAndSky());
      }
      if (vm.showBuildings3d != _lastShowBuildings ||
          vm.showLabels != _lastShowLabels ||
          vm.showRoads != _lastShowRoads ||
          vm.showTripOverlay != _lastShowTripOverlay) {
        _lastShowBuildings = vm.showBuildings3d;
        _lastShowLabels = vm.showLabels;
        _lastShowRoads = vm.showRoads;
        _lastShowTripOverlay = vm.showTripOverlay;
        unawaited(_applyLayerVisibility());
      }
      if (vm.showTerrain3d != _lastShowTerrain) {
        _lastShowTerrain = vm.showTerrain3d;
        unawaited(_applyTerrain());
      }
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
      _terrainSourceAdded = false;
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
            bearing: target.bearing,
          ),
        ),
      );
    } catch (_) {
      // Ignore if controller detached mid-animation.
    }
  }

  Future<void> _applyProjectionAndSky() async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    try {
      if (kIsWeb) {
        final useGlobe = widget.mapViewModel.useGlobeProjection;
        await controller.setProjection(useGlobe ? 'globe' : 'mercator');
        if (useGlobe) {
          await controller.setSky(
            const ml.SkyProperties(
              skyColor: '#0B1E3B',
              horizonColor: '#38BDF8',
              fogColor: '#93C5FD',
              fogGroundBlend: 0.25,
              horizonFogBlend: 0.65,
              skyHorizonBlend: 0.72,
              atmosphereBlend: 0.9,
            ),
          );
        }
      }
    } catch (_) {
      // Projection/sky not supported on this engine build.
    }
  }

  Future<void> _applyTerrain() async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    try {
      if (widget.mapViewModel.showTerrain3d) {
        if (!_terrainSourceAdded) {
          await controller.addSource(
            _terrainSourceId,
            const ml.RasterDemSourceProperties(
              tiles: [MapStyles.terrainDemUrl],
              tileSize: 256,
              maxzoom: 14,
              encoding: 'terrarium',
            ),
          );
          _terrainSourceAdded = true;
        }
        await controller.setTerrain(
          const ml.TerrainProperties(
            source: _terrainSourceId,
            exaggeration: 1.45,
          ),
        );
      } else {
        await controller.setTerrain(null);
      }
    } catch (_) {
      // Terrain optional if blocked by GPU/network.
    }
  }

  Future<void> _applyLayerVisibility() async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;

    Future<void> trySet(String layerId, bool visible) async {
      try {
        await controller.setLayerVisibility(layerId, visible);
      } catch (_) {
        // Layer not present in current style.
      }
    }

    await trySet('building-3d', widget.mapViewModel.showBuildings3d);
    for (final id in _vectorLabelLayers) {
      await trySet(id, widget.mapViewModel.showLabels);
    }
    for (final id in _vectorRoadLayers) {
      await trySet(id, widget.mapViewModel.showRoads);
    }
    await trySet(_routeLayerId, widget.mapViewModel.showTripOverlay);
    await trySet(_stopsLayerId, widget.mapViewModel.showTripOverlay);
  }

  Future<void> _onMapStyleLoaded() async {
    final controller = _mapController;
    if (controller == null) return;
    _styleLoaded = true;
    _sourcesAdded = false;
    _terrainSourceAdded = false;

    await _applyProjectionAndSky();

    try {
      await controller.setLight(
        const ml.LightProperties(
          anchor: 'viewport',
          position: [1.15, 210, 35],
          intensity: 0.5,
        ),
      );
    } catch (_) {}

    await _syncTripOverlays();
    await _applyLayerVisibility();
    if (widget.mapViewModel.showTerrain3d) {
      await _applyTerrain();
    }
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
            lineColor: '#38BDF8',
            lineWidth: 4.0,
            lineOpacity: 0.92,
            lineCap: 'round',
            lineJoin: 'round',
          ),
        );
        await controller.addGeoJsonSource(_stopsSourceId, stopsGeoJson);
        await controller.addCircleLayer(
          _stopsSourceId,
          _stopsLayerId,
          const ml.CircleLayerProperties(
            circleRadius: 8.5,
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
    } catch (_) {}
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
        SnackBar(
          content: Text('Saved "${result.title}" to Day ${result.dayNumber}.'),
        ),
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
            globeZoom: 2.3,
            mapZoom: 12.8,
            tilt: 50,
            switchToMap: true,
          );
        },
        onAddToTrip: (PlaceSearchResult place) {
          widget.mapViewModel.focusLocation(
            latitude: place.latitude,
            longitude: place.longitude,
            globeZoom: 2.3,
            mapZoom: 13.0,
            tilt: 50,
            switchToMap: true,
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

  void _openViewingOptionsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: Listenable.merge([
            widget.mapViewModel,
            widget.offlineViewModel,
          ]),
          builder: (context, _) {
            final vm = widget.mapViewModel;
            final currentStyleId = widget.offlineViewModel.activeStyleId;
            return SafeArea(
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.72,
                minChildSize: 0.45,
                maxChildSize: 0.92,
                builder: (context, scrollController) {
                  return ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Text(
                        'Viewing Options & Layers',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Live 2026 OpenFreeMap/OSM vector data & global satellite imagery — free, no API key.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Map Type',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 2.15,
                        children: MapStyles.options.map((style) {
                          final selected = style.id == currentStyleId;
                          return Material(
                            color: selected
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () =>
                                  widget.offlineViewModel.setMapStyle(style.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.transparent,
                                    width: 1.8,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      style.icon,
                                      size: 20,
                                      color: selected
                                          ? Theme.of(context)
                                                .colorScheme
                                                .primary
                                          : null,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            style.shortLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            style.isRaster ? 'Imagery' : 'Vector',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        '3D & Map Components',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (kIsWeb)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.public_rounded),
                          title: const Text('3D Globe Projection'),
                          subtitle: const Text('Spinning spherical Earth vs flat Mercator'),
                          value: vm.useGlobeProjection,
                          onChanged: vm.setGlobeProjection,
                        ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.location_city_rounded),
                        title: const Text('3D Buildings'),
                        subtitle: const Text('Extruded buildings in Street 3D view'),
                        value: vm.showBuildings3d,
                        onChanged: vm.setShowBuildings3d,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.landscape_rounded),
                        title: const Text('3D Terrain & Mountains'),
                        subtitle: const Text('Global elevation relief (streams online)'),
                        value: vm.showTerrain3d,
                        onChanged: (value) {
                          vm.setShowTerrain3d(value);
                          if (value) {
                            unawaited(_zoomToTiltIfFlat());
                          }
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.label_outline_rounded),
                        title: const Text('City, District & Neighborhood Labels'),
                        value: vm.showLabels,
                        onChanged: vm.setShowLabels,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.alt_route_rounded),
                        title: const Text('Roads, Highways & Transit'),
                        value: vm.showRoads,
                        onChanged: vm.setShowRoads,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.luggage_rounded),
                        title: const Text('Active Trip Route & Pins'),
                        value: vm.showTripOverlay,
                        onChanged: vm.setShowTripOverlay,
                      ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _zoomToTiltIfFlat() async {
    final controller = _mapController;
    if (controller == null || widget.mapViewModel.is3dTilted) return;
    widget.mapViewModel.toggle3dTilt();
    try {
      await controller.animateCamera(
        ml.CameraUpdate.newCameraPosition(
          ml.CameraPosition(
            target: ml.LatLng(
              widget.mapViewModel.focusLat,
              widget.mapViewModel.focusLng,
            ),
            zoom: widget.mapViewModel.mapZoom < 7
                ? 8.5
                : widget.mapViewModel.mapZoom,
            tilt: 52.0,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> _downloadCurrentArea() async {
    final bounds = widget.mapViewModel.buildCurrentViewportBounds(
      halfSpanDegrees: 0.28,
    );
    final label =
        'Area (${widget.mapViewModel.focusLat.toStringAsFixed(2)}, ${widget.mapViewModel.focusLng.toStringAsFixed(2)})';
    await widget.offlineViewModel.downloadCustomRegion(
      regionKey:
          'viewport_${widget.mapViewModel.focusLat.toStringAsFixed(2)}_${widget.mapViewModel.focusLng.toStringAsFixed(2)}',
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

  Future<void> _zoomBy(double delta) async {
    final vm = widget.mapViewModel;
    if (vm.isGlobeMode) {
      final next = (vm.globeZoom + delta * 0.45).clamp(0.85, 5.5);
      if (!kIsWeb && next >= 2.45) {
        vm.focusLocation(
          latitude: vm.focusLat,
          longitude: vm.focusLng,
          globeZoom: next,
          mapZoom: 6.2,
          tilt: 45,
          switchToMap: true,
        );
      } else {
        vm.focusLocation(
          latitude: vm.focusLat,
          longitude: vm.focusLng,
          globeZoom: next,
          mapZoom: vm.mapZoom,
          tilt: 0,
        );
      }
      return;
    }

    final controller = _mapController;
    if (controller == null) return;
    try {
      await controller.animateCamera(
        delta > 0 ? ml.CameraUpdate.zoomIn() : ml.CameraUpdate.zoomOut(),
      );
    } catch (_) {}
  }

  Future<void> _toggleTilt() async {
    widget.mapViewModel.toggle3dTilt();
    final controller = _mapController;
    if (controller == null) return;
    final targetTilt = widget.mapViewModel.is3dTilted ? 55.0 : 0.0;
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
                          widget.offlineViewModel.setMapStyle('liberty');
                          widget.mapViewModel.focusLocation(
                            latitude: stop.latitude,
                            longitude: stop.longitude,
                            mapZoom: 15.5,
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.mapViewModel,
        widget.tripsViewModel,
        widget.offlineViewModel,
      ]),
      builder: (context, _) {
        final vm = widget.mapViewModel;
        final isGlobe = vm.isGlobeMode;
        final activeTrip = widget.tripsViewModel.activeTrip;
        final stops = activeTrip?.allStops ?? const <ItineraryStop>[];
        final isOffline = widget.offlineViewModel.effectiveOffline;
        final activeStyle = widget.offlineViewModel.activeStyle;

        return Stack(
          children: [
            // Cosmic deep-space background so the 3D globe floats cleanly
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.2, -0.3),
                    radius: 1.25,
                    colors: [
                      Color(0xFF0A1D37),
                      Color(0xFF040B16),
                      Color(0xFF02060C),
                    ],
                  ),
                ),
              ),
            ),

            // Base map layer
            Positioned.fill(
              child: isGlobe
                  ? Globe3dWidget(
                      atlas: vm.worldAtlas,
                      stops: stops,
                      centerLat: vm.focusLat,
                      centerLng: vm.focusLng,
                      zoom: vm.globeZoom,
                      cameraVersion: vm.cameraMoveVersion,
                      routeColor:
                          activeTrip?.accentColor ?? const Color(0xFF38BDF8),
                      onCameraChanged: (lat, lng, zoom) {
                        vm.updateGlobeCamera(lat: lat, lng: lng, zoom: zoom);
                        // Seamless zoom handoff on mobile into live 2026 vector map
                        if (!kIsWeb && zoom >= 2.55 && !isOffline) {
                          vm.focusLocation(
                            latitude: lat,
                            longitude: lng,
                            globeZoom: zoom,
                            mapZoom: 6.5,
                            tilt: 42,
                            switchToMap: true,
                          );
                        }
                      },
                      onLongPressLocation: (lat, lng) =>
                          _openPinCreator(lat: lat, lng: lng),
                      onStopTapped: _showStopPreview,
                    )
                  : _buildMapLibreView(),
            ),

            // Top floating search, quick view switcher & continent jump bar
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
                      shadowColor: Colors.black38,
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
                                      : 'Search any city, district, street…',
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
                    const SizedBox(height: 8),
                    // Quick style selector chips (Hybrid, 3D Streets, Satellite, Bright, Light, Dark)
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: MapStyles.options.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final style = MapStyles.options[index];
                          final selected = style.id == activeStyle.id;
                          return ChoiceChip(
                            selected: selected,
                            visualDensity: VisualDensity.compact,
                            avatar: Icon(
                              style.icon,
                              size: 14,
                              color: selected ? Colors.white : null,
                            ),
                            label: Text(
                              style.shortLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? Colors.white : null,
                              ),
                            ),
                            selectedColor: const Color(0xFF0284C7),
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .surface
                                .withValues(alpha: 0.9),
                            onSelected: (_) =>
                                widget.offlineViewModel.setMapStyle(style.id),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Continents quick-jump strip
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: MapStyles.continents.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final c = MapStyles.continents[index];
                          return ActionChip(
                            label: Text(
                              c.name,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .surface
                                .withValues(alpha: 0.86),
                            onPressed: () {
                              if (c.name == 'World') {
                                vm.resetToWorldGlobe();
                              } else {
                                vm.focusLocation(
                                  latitude: c.lat,
                                  longitude: c.lng,
                                  globeZoom: c.globeZoom,
                                  mapZoom: c.mapZoom,
                                  tilt: isGlobe ? 0 : 28,
                                );
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Live zoom detail HUD pill (left side above trip card)
            Positioned(
              left: 14,
              bottom: 84,
              child: Material(
                elevation: 3,
                borderRadius: BorderRadius.circular(999),
                color: Colors.black.withValues(alpha: 0.62),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.public_rounded,
                        size: 14,
                        color: Color(0xFF38BDF8),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${vm.detailLevelLabel}  ·  ${vm.focusLat.toStringAsFixed(2)}°, ${vm.focusLng.toStringAsFixed(2)}°',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Right floating action stack
            Positioned(
              right: 14,
              bottom: 84,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MapFab(
                    tooltip: 'All Viewing Options & Layers',
                    icon: Icons.layers_rounded,
                    highlight: true,
                    label: 'Layers',
                    onTap: _openViewingOptionsSheet,
                  ),
                  const SizedBox(height: 8),
                  _MapFab(
                    tooltip: kIsWeb
                        ? (vm.useGlobeProjection
                              ? 'Switch to Flat Map'
                              : 'Switch to 3D Globe')
                        : (isGlobe
                              ? 'Open Live 2026 Map'
                              : 'Switch to 3D Globe'),
                    icon: (kIsWeb ? vm.useGlobeProjection : isGlobe)
                        ? Icons.map_rounded
                        : Icons.public_rounded,
                    label: (kIsWeb ? vm.useGlobeProjection : isGlobe)
                        ? 'Flat'
                        : 'Globe',
                    onTap: () {
                      if (kIsWeb) {
                        vm.setGlobeProjection(!vm.useGlobeProjection);
                      } else {
                        vm.setGlobeMode(!isGlobe);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  if (!isGlobe) ...[
                    _MapFab(
                      tooltip: 'Toggle 3D tilt',
                      icon: Icons.view_in_ar_rounded,
                      label: vm.is3dTilted ? '3D' : '2D',
                      onTap: _toggleTilt,
                    ),
                    const SizedBox(height: 8),
                  ],
                  _MapFab(
                    tooltip: 'Zoom in',
                    icon: Icons.add_rounded,
                    onTap: () => _zoomBy(1.0),
                  ),
                  const SizedBox(height: 6),
                  _MapFab(
                    tooltip: 'Zoom out',
                    icon: Icons.remove_rounded,
                    onTap: () => _zoomBy(-1.0),
                  ),
                  const SizedBox(height: 8),
                  _MapFab(
                    tooltip: 'Reset to World 3D Globe',
                    icon: Icons.zoom_out_map_rounded,
                    onTap: vm.resetToWorldGlobe,
                  ),
                  if (!kIsWeb && !isGlobe) ...[
                    const SizedBox(height: 8),
                    _MapFab(
                      tooltip: 'Save this area offline',
                      icon: Icons.download_for_offline_rounded,
                      onTap: _downloadCurrentArea,
                    ),
                  ],
                  const SizedBox(height: 8),
                  _MapFab(
                    tooltip: 'Drop custom pin at center',
                    icon: Icons.add_location_alt_rounded,
                    onTap: () => _openPinCreator(
                      lat: vm.focusLat,
                      lng: vm.focusLng,
                    ),
                  ),
                ],
              ),
            ),

            // Bottom active trip pill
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
                            color: (activeTrip?.accentColor ??
                                    const Color(0xFF0EA5E9))
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            activeTrip == null
                                ? Icons.route_rounded
                                : Icons.luggage_rounded,
                            color: activeTrip?.accentColor ??
                                const Color(0xFF0EA5E9),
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
                                    ? 'Spin globe & zoom in to streets'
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
    final activeStyle = widget.offlineViewModel.activeStyle;
    return ml.MapLibreMap(
      key: ValueKey('map_${activeStyle.id}'),
      styleString: activeStyle.styleString,
      initialCameraPosition: ml.CameraPosition(
        target: ml.LatLng(
          widget.mapViewModel.focusLat,
          widget.mapViewModel.focusLng,
        ),
        zoom: widget.mapViewModel.mapZoom,
        tilt: widget.mapViewModel.is3dTilted ? 45.0 : 0.0,
      ),
      minMaxZoomPreference: const ml.MinMaxZoomPreference(0.8, 19.0),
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
          // Smooth return to spinning 3D globe when zoomed far out on mobile
          if (!kIsWeb && cam.zoom < 1.85) {
            widget.mapViewModel.setGlobeMode(true);
          }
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
    final bg = highlight
        ? const Color(0xFF0284C7)
        : scheme.surface.withValues(alpha: 0.94);
    final fg = highlight ? Colors.white : scheme.onSurface;

    return Tooltip(
      message: tooltip,
      child: Material(
        elevation: 5,
        shadowColor: Colors.black38,
        borderRadius: BorderRadius.circular(14),
        color: bg,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: label == null ? 10 : 9,
              vertical: 8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: fg, size: 20),
                if (label != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    label!,
                    style: TextStyle(
                      fontSize: 9.5,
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
