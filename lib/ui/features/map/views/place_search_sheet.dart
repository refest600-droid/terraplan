import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../domain/models/place_result.dart';
import '../view_models/map_view_model.dart';

class PlaceSearchSheet extends StatefulWidget {
  const PlaceSearchSheet({
    super.key,
    required this.mapViewModel,
    required this.offlineMode,
    required this.onSelectPlace,
    required this.onAddToTrip,
  });

  final MapViewModel mapViewModel;
  final bool offlineMode;
  final void Function(PlaceSearchResult place) onSelectPlace;
  final void Function(PlaceSearchResult place) onAddToTrip;

  @override
  State<PlaceSearchSheet> createState() => _PlaceSearchSheetState();
}

class _PlaceSearchSheetState extends State<PlaceSearchSheet> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    widget.mapViewModel.clearSearch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      widget.mapViewModel.searchPlaces(value, offlineMode: widget.offlineMode);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Search Places',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: widget.offlineMode
                              ? Colors.amber.withValues(alpha: 0.18)
                              : const Color(0xFF10B981).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          widget.offlineMode
                              ? 'Offline Index'
                              : 'OSM + Offline',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: widget.offlineMode
                                ? Colors.amber.shade800
                                : const Color(0xFF059669),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _controller,
                    autofocus: true,
                    onChanged: _onChanged,
                    decoration: InputDecoration(
                      hintText: 'Search city, landmark, or country…',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _controller.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _controller.clear();
                                widget.mapViewModel.clearSearch();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: widget.mapViewModel,
                builder: (context, _) {
                  if (widget.mapViewModel.isSearching) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final results = widget.mapViewModel.searchResults;
                  if (results.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          widget.offlineMode
                              ? 'No offline matches found. Try a major city or switch online for global OSM search.'
                              : 'No matching places found.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    itemCount: results.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final place = results[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: place.isOfflineMatch
                              ? theme.colorScheme.secondaryContainer
                              : theme.colorScheme.primaryContainer,
                          child: Icon(
                            place.isOfflineMatch
                                ? Icons.offline_pin_rounded
                                : Icons.place_rounded,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          place.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton.filledTonal(
                          tooltip: 'Add to trip',
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onAddToTrip(place);
                          },
                          icon: const Icon(Icons.add_location_alt_rounded, size: 19),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onSelectPlace(place);
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
