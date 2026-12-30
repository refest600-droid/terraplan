import 'package:flutter/material.dart';
import '../../../data/services/update_check_service.dart';
import '../itineraries/view_models/trips_view_model.dart';
import '../itineraries/views/trips_list_view.dart';
import '../map/view_models/map_view_model.dart';
import '../map/views/explore_map_view.dart';
import '../offline/view_models/offline_view_model.dart';
import '../offline/views/offline_maps_view.dart';
import '../updates/update_dialog.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.mapViewModel,
    required this.tripsViewModel,
    required this.offlineViewModel,
    this.updateCheckService,
  });

  final MapViewModel mapViewModel;
  final TripsViewModel tripsViewModel;
  final OfflineViewModel offlineViewModel;
  final UpdateCheckService? updateCheckService;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.updateCheckService != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdates());
    }
  }

  Future<void> _checkForUpdates() async {
    if (widget.offlineViewModel.isOfflineMode) return;
    final info = await widget.updateCheckService?.checkForUpdates();
    if (!mounted || info == null || !info.isUpdateAvailable) return;
    await AppUpdateDialog.show(context, info);
  }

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
            updateCheckService: widget.updateCheckService,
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
