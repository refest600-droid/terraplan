import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../map/view_models/map_view_model.dart';
import '../../offline/view_models/offline_view_model.dart';
import '../../../../domain/models/trip_itinerary.dart';
import '../view_models/trips_view_model.dart';
import 'transfer_sheets.dart';
import 'trip_detail_view.dart';

class TripsListView extends StatelessWidget {
  const TripsListView({
    super.key,
    required this.tripsViewModel,
    required this.mapViewModel,
    required this.offlineViewModel,
    required this.onJumpToMap,
    required this.onOpenOfflineTab,
  });

  final TripsViewModel tripsViewModel;
  final MapViewModel mapViewModel;
  final OfflineViewModel offlineViewModel;
  final VoidCallback onJumpToMap;
  final VoidCallback onOpenOfflineTab;

  static const List<String> _tripColors = [
    '#0EA5E9',
    '#10B981',
    '#F97316',
    '#8B5CF6',
    '#E11D48',
    '#14B8A6',
  ];

  Future<void> _showCreateTripDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final destCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var startDate = DateTime.now().add(const Duration(days: 7));
    var dayCount = 4;
    var selectedColor = _tripColors.first;
    final formKey = GlobalKey<FormState>();

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'New Trip Itinerary',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Trip Name',
                        hintText: 'e.g. Autumn Europe Loop',
                        prefixIcon: Icon(Icons.luggage_rounded),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: destCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Destination(s)',
                        hintText: 'e.g. Istanbul · Rome · Paris',
                        prefixIcon: Icon(Icons.public_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: startDate,
                                firstDate: DateTime(2024),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setModalState(() => startDate = picked);
                              }
                            },
                            icon: const Icon(Icons.calendar_today_rounded, size: 18),
                            label: Text(DateFormat('MMM d, y').format(startDate)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Row(
                          children: [
                            IconButton.filledTonal(
                              onPressed: dayCount > 1
                                  ? () => setModalState(() => dayCount--)
                                  : null,
                              icon: const Icon(Icons.remove_rounded, size: 18),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '$dayCount d',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton.filledTonal(
                              onPressed: dayCount < 30
                                  ? () => setModalState(() => dayCount++)
                                  : null,
                              icon: const Icon(Icons.add_rounded, size: 18),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: _tripColors.map((hex) {
                        final color = Color(
                          int.parse('FF${hex.substring(1)}', radix: 16),
                        );
                        final selected = selectedColor == hex;
                        return GestureDetector(
                          onTap: () => setModalState(() => selectedColor = hex),
                          child: Container(
                            width: 30,
                            height: 30,
                            margin: const EdgeInsets.only(right: 10),
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: selected
                                  ? Border.all(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes (flights, budget, reminders)',
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () {
                        if (formKey.currentState?.validate() ?? false) {
                          Navigator.of(context).pop(true);
                        }
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Create Itinerary'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (created == true && context.mounted) {
      final trip = await tripsViewModel.createTrip(
        name: nameCtrl.text,
        destination: destCtrl.text,
        startDate: startDate,
        dayCount: dayCount,
        notes: notesCtrl.text,
        colorHex: selectedColor,
      );
      if (context.mounted) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TripDetailView(
              tripId: trip.id,
              tripsViewModel: tripsViewModel,
              mapViewModel: mapViewModel,
              offlineViewModel: offlineViewModel,
              onJumpToMap: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                onJumpToMap();
              },
              onOpenOfflineTab: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                onOpenOfflineTab();
              },
            ),
          ),
        );
      }
    }
  }

  Future<void> _openImportSheet(BuildContext context) async {
    final imported = await showModalBottomSheet<TripItinerary>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ImportTripSheet(
        onImportTrip: (trip) async {
          await tripsViewModel.importTrip(trip);
        },
      ),
    );
    if (imported != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Imported "${imported.name}" (${imported.totalStops} stops).',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Trip Itineraries',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Import JSON / GPX',
            onPressed: () => _openImportSheet(context),
            icon: const Icon(Icons.file_upload_outlined),
          ),
          IconButton(
            tooltip: 'New Trip',
            onPressed: () => _showCreateTripDialog(context),
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: tripsViewModel,
        builder: (context, _) {
          if (tripsViewModel.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          final trips = tripsViewModel.trips;
          if (trips.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        Icons.travel_explore_rounded,
                        size: 38,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Plan Your Next Journey',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'All itineraries, stop notes, and pins are saved offline on your device and drawn right onto your 3D globe.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => _showCreateTripDialog(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Create Your First Trip'),
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: () => tripsViewModel.addSampleItinerary(),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: const Text('Load Example Multi-Continent Trip'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
            itemCount: trips.length,
            itemBuilder: (context, index) {
              final trip = trips[index];
              final isActive = tripsViewModel.activeTrip?.id == trip.id;
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    tripsViewModel.setActiveTrip(trip.id);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TripDetailView(
                          tripId: trip.id,
                          tripsViewModel: tripsViewModel,
                          mapViewModel: mapViewModel,
                          offlineViewModel: offlineViewModel,
                          onJumpToMap: () {
                            Navigator.of(context).popUntil((r) => r.isFirst);
                            onJumpToMap();
                          },
                          onOpenOfflineTab: () {
                            Navigator.of(context).popUntil((r) => r.isFirst);
                            onOpenOfflineTab();
                          },
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: trip.accentColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                trip.name,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: trip.accentColor.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'ACTIVE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: trip.accentColor,
                                  ),
                                ),
                              ),
                            IconButton(
                              tooltip: 'Delete trip',
                              icon: const Icon(Icons.delete_outline_rounded, size: 20),
                              onPressed: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text('Delete "${trip.name}"?'),
                                    content: const Text(
                                      'This removes all days and stops saved in this itinerary.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(true),
                                        child: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  await tripsViewModel.deleteTrip(trip.id);
                                }
                              },
                            ),
                          ],
                        ),
                        if (trip.destination.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 8),
                            child: Text(
                              trip.destination,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _InfoPill(
                              icon: Icons.calendar_today_rounded,
                              label:
                                  '${DateFormat('MMM d').format(trip.startDate)} · ${trip.days.length}d',
                            ),
                            _InfoPill(
                              icon: Icons.place_rounded,
                              label: '${trip.totalStops} stops',
                            ),
                            _InfoPill(
                              icon: Icons.offline_pin_rounded,
                              label: 'Saved locally',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateTripDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Trip'),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: scheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
