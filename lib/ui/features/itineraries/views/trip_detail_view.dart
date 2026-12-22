import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../domain/models/place_result.dart';
import '../../../../domain/models/trip_itinerary.dart';
import '../../map/view_models/map_view_model.dart';
import '../../map/views/place_search_sheet.dart';
import '../../offline/view_models/offline_view_model.dart';
import '../view_models/trips_view_model.dart';
import 'stop_editor_sheet.dart';
import 'transfer_sheets.dart';

class TripDetailView extends StatefulWidget {
  const TripDetailView({
    super.key,
    required this.tripId,
    required this.tripsViewModel,
    required this.mapViewModel,
    required this.offlineViewModel,
    required this.onJumpToMap,
    required this.onOpenOfflineTab,
  });

  final String tripId;
  final TripsViewModel tripsViewModel;
  final MapViewModel mapViewModel;
  final OfflineViewModel offlineViewModel;
  final VoidCallback onJumpToMap;
  final VoidCallback onOpenOfflineTab;

  @override
  State<TripDetailView> createState() => _TripDetailViewState();
}

class _TripDetailViewState extends State<TripDetailView> {
  int _selectedDayIndex = 0;

  Future<void> _addStopViaSearch(TripItinerary trip, TripDay day) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PlaceSearchSheet(
        mapViewModel: widget.mapViewModel,
        offlineMode: widget.offlineViewModel.effectiveOffline,
        onSelectPlace: (place) => _openStopForm(trip, day, place: place),
        onAddToTrip: (place) => _openStopForm(trip, day, place: place),
      ),
    );
  }

  Future<void> _openStopForm(
    TripItinerary trip,
    TripDay day, {
    PlaceSearchResult? place,
    ItineraryStop? editing,
  }) async {
    final result = await showModalBottomSheet<StopEditorResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => StopEditorSheet(
        trips: [trip],
        initialTripId: trip.id,
        initialDayNumber: day.dayNumber,
        initialLat:
            editing?.latitude ?? place?.latitude ?? widget.mapViewModel.focusLat,
        initialLng:
            editing?.longitude ??
            place?.longitude ??
            widget.mapViewModel.focusLng,
        initialTitle: place?.name ?? '',
        initialAddress: place?.subtitle ?? '',
        editingStop: editing,
      ),
    );
    if (result == null) return;

    if (editing != null) {
      await widget.tripsViewModel.updateStop(
        tripId: trip.id,
        dayNumber: day.dayNumber,
        updatedStop: editing.copyWith(
          title: result.title,
          latitude: result.latitude,
          longitude: result.longitude,
          category: result.category,
          timeLabel: result.timeLabel,
          notes: result.notes,
          address: result.address,
        ),
      );
    } else {
      await widget.tripsViewModel.addStop(
        tripId: trip.id,
        dayNumber: result.dayNumber,
        title: result.title,
        latitude: result.latitude,
        longitude: result.longitude,
        category: result.category,
        timeLabel: result.timeLabel,
        notes: result.notes,
        address: result.address,
      );
    }
  }

  Future<void> _addDay(TripItinerary trip) async {
    final titleCtrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add Day ${trip.days.length + 1}'),
        content: TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Day label (optional)',
            hintText: 'e.g. Old Town & Food',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(titleCtrl.text),
            child: const Text('Add Day'),
          ),
        ],
      ),
    );
    if (title == null) return;
    await widget.tripsViewModel.addDay(trip.id, title: title);
    setState(() => _selectedDayIndex = trip.days.length);
  }

  Future<void> _downloadTripOffline(TripItinerary trip) async {
    await widget.offlineViewModel.downloadTripRegion(trip);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.offlineViewModel.statusMessage ?? 'Started offline download.',
        ),
        action: SnackBarAction(
          label: 'Offline',
          onPressed: widget.onOpenOfflineTab,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.tripsViewModel,
      builder: (context, _) {
        final trip = widget.tripsViewModel.getTripById(widget.tripId);
        if (trip == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Trip no longer exists.')),
          );
        }

        if (_selectedDayIndex >= trip.days.length) {
          _selectedDayIndex = trip.days.isEmpty ? 0 : trip.days.length - 1;
        }
        final activeDay = trip.days[_selectedDayIndex];
        final dayDate = trip.startDate.add(
          Duration(days: activeDay.dayNumber - 1),
        );
        final dateFmt = DateFormat('EEE, MMM d');

        return Scaffold(
          appBar: AppBar(
            title: Text(trip.name),
            actions: [
              IconButton(
                tooltip: 'Show on 3D Globe',
                icon: const Icon(Icons.public_rounded),
                onPressed: () async {
                  await widget.tripsViewModel.setActiveTrip(trip.id);
                  if (trip.allStops.isNotEmpty) {
                    final first = trip.allStops.first;
                    widget.mapViewModel.focusLocation(
                      latitude: first.latitude,
                      longitude: first.longitude,
                      globeZoom: 1.75,
                      mapZoom: 11.5,
                    );
                  }
                  widget.mapViewModel.setGlobeMode(true);
                  widget.onJumpToMap();
                },
              ),
              IconButton(
                tooltip: 'Export JSON / GPX',
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ExportTripSheet(trip: trip),
                  );
                },
              ),
              IconButton(
                tooltip: 'Download Trip Area Offline',
                icon: const Icon(Icons.download_for_offline_rounded),
                onPressed: () => _downloadTripOffline(trip),
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Trip summary card
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Card(
                  color: trip.accentColor.withValues(alpha: 0.12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: trip.accentColor,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.route_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                trip.destination.isEmpty
                                    ? 'Multi-Day Itinerary'
                                    : trip.destination,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${DateFormat('MMM d').format(trip.startDate)} – ${DateFormat('MMM d, y').format(trip.endDate)} · ${trip.totalStops} stops',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Day selector chips
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: trip.days.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    if (index == trip.days.length) {
                      return ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Day'),
                        onPressed: () => _addDay(trip),
                      );
                    }
                    final day = trip.days[index];
                    final selected = index == _selectedDayIndex;
                    return ChoiceChip(
                      selected: selected,
                      label: Text(
                        day.title.isEmpty
                            ? 'Day ${day.dayNumber}'
                            : 'D${day.dayNumber} · ${day.title}',
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedDayIndex = index),
                    );
                  },
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Row(
                  children: [
                    Text(
                      'Day ${activeDay.dayNumber} · ${dateFmt.format(dayDate)}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Drag to reorder',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

              // Stops reorderable list
              Expanded(
                child: activeDay.stops.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_location_alt_outlined,
                                size: 48,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No stops planned for Day ${activeDay.dayNumber}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Search a place or add coordinates manually to pin it on your 3D globe.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                children: [
                                  FilledButton.icon(
                                    onPressed: () =>
                                        _addStopViaSearch(trip, activeDay),
                                    icon: const Icon(Icons.search_rounded),
                                    label: const Text('Search Place'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _openStopForm(trip, activeDay),
                                    icon: const Icon(Icons.edit_location_alt_outlined),
                                    label: const Text('Custom Pin'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : ReorderableListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                        itemCount: activeDay.stops.length,
                        onReorderItem: (oldIndex, newIndex) {
                          final adjusted = newIndex > oldIndex ? newIndex + 1 : newIndex;
                          widget.tripsViewModel.reorderStops(
                            tripId: trip.id,
                            dayNumber: activeDay.dayNumber,
                            oldIndex: oldIndex,
                            newIndex: adjusted,
                          );
                        },
                        itemBuilder: (context, index) {
                          final stop = activeDay.stops[index];
                          return Card(
                            key: ValueKey(stop.id),
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: stop.category.color
                                    .withValues(alpha: 0.16),
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    color: stop.category.color,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              title: Text(
                                stop.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    [
                                      stop.category.label,
                                      if (stop.timeLabel.isNotEmpty)
                                        stop.timeLabel,
                                    ].join(' · '),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(color: stop.category.color),
                                  ),
                                  if (stop.notes.isNotEmpty)
                                    Text(
                                      stop.notes,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                              trailing: PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'map') {
                                    await widget.tripsViewModel.setActiveTrip(
                                      trip.id,
                                    );
                                    widget.mapViewModel.focusLocation(
                                      latitude: stop.latitude,
                                      longitude: stop.longitude,
                                      globeZoom: 2.4,
                                      mapZoom: 14.5,
                                      tilt: 52,
                                      switchToMap: true,
                                    );
                                    widget.onJumpToMap();
                                  } else if (action == 'edit') {
                                    await _openStopForm(
                                      trip,
                                      activeDay,
                                      editing: stop,
                                    );
                                  } else if (action == 'delete') {
                                    await widget.tripsViewModel.deleteStop(
                                      tripId: trip.id,
                                      dayNumber: activeDay.dayNumber,
                                      stopId: stop.id,
                                    );
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'map',
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.view_in_ar_rounded),
                                      title: Text('View on 3D Map'),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.edit_rounded),
                                      title: Text('Edit Stop'),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.delete_outline_rounded),
                                      title: Text('Remove'),
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () async {
                                await widget.tripsViewModel.setActiveTrip(
                                  trip.id,
                                );
                                widget.mapViewModel.focusLocation(
                                  latitude: stop.latitude,
                                  longitude: stop.longitude,
                                  globeZoom: 2.3,
                                  mapZoom: 14.5,
                                  tilt: 52,
                                  switchToMap: true,
                                );
                                widget.onJumpToMap();
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _addStopViaSearch(trip, activeDay),
            icon: const Icon(Icons.add_location_alt_rounded),
            label: const Text('Add Stop'),
          ),
        );
      },
    );
  }
}
