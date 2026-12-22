import 'package:flutter/material.dart';
import '../itineraries/view_models/trips_view_model.dart';
import '../itineraries/views/trips_list_view.dart';
import '../map/view_models/map_view_model.dart';
import '../map/views/explore_map_view.dart';
import '../offline/view_models/offline_view_model.dart';
import '../offline/views/offline_maps_view.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.mapViewModel,
    required this.tripsViewModel,
    required this.offlineViewModel,
  });

  final MapViewModel mapViewModel;
  final TripsViewModel tripsViewModel;
  final OfflineViewModel offlineViewModel;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          ExploreMapView(
            mapViewModel: widget.mapViewModel,
            tripsViewModel: widget.tripsViewModel,
            offlineViewModel: widget.offlineViewModel,
            onOpenTripsTab: () => setState(() => _selectedIndex = 1),
            onOpenOfflineTab: () => setState(() => _selectedIndex = 2),
          ),
          TripsListView(
            tripsViewModel: widget.tripsViewModel,
            mapViewModel: widget.mapViewModel,
            offlineViewModel: widget.offlineViewModel,
            onJumpToMap: () => setState(() => _selectedIndex = 0),
            onOpenOfflineTab: () => setState(() => _selectedIndex = 2),
          ),
          OfflineMapsView(
            offlineViewModel: widget.offlineViewModel,
            tripsViewModel: widget.tripsViewModel,
            mapViewModel: widget.mapViewModel,
            onJumpToMap: () => setState(() => _selectedIndex = 0),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.public_outlined),
            selectedIcon: Icon(Icons.public_rounded),
            label: '3D Globe',
          ),
          NavigationDestination(
            icon: Icon(Icons.luggage_outlined),
            selectedIcon: Icon(Icons.luggage_rounded),
            label: 'Trips',
          ),
          NavigationDestination(
            icon: Icon(Icons.offline_pin_outlined),
            selectedIcon: Icon(Icons.offline_pin_rounded),
            label: 'Offline',
          ),
        ],
      ),
    );
  }
}
