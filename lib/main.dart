import 'package:flutter/material.dart';
import 'data/repositories/offline_repository.dart';
import 'data/repositories/trip_repository.dart';
import 'data/services/geocoding_service.dart';
import 'data/services/local_storage_service.dart';
import 'data/services/offline_map_service.dart';
import 'data/services/update_check_service.dart';
import 'data/services/world_data_service.dart';
import 'ui/core/theme.dart';
import 'ui/features/home/home_shell.dart';
import 'ui/features/itineraries/view_models/trips_view_model.dart';
import 'ui/features/map/view_models/map_view_model.dart';
import 'ui/features/offline/view_models/offline_view_model.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = LocalStorageService();
  final worldDataService = WorldDataService();
  final geocodingService = GeocodingService();
  final offlineMapService = OfflineMapService();
  final updateCheckService = UpdateCheckService();

  final tripRepository = TripRepository(storage: storage);
  final offlineRepository = OfflineRepository(
    mapService: offlineMapService,
    storage: storage,
  );

  final mapViewModel = MapViewModel(
    worldDataService: worldDataService,
    geocodingService: geocodingService,
  )..loadWorldAtlas();

  final tripsViewModel = TripsViewModel(repository: tripRepository)..load();
  final offlineViewModel = OfflineViewModel(repository: offlineRepository)
    ..initialize();

  runApp(
    TerraPlanApp(
      mapViewModel: mapViewModel,
      tripsViewModel: tripsViewModel,
      offlineViewModel: offlineViewModel,
      updateCheckService: updateCheckService,
    ),
  );
}

class TerraPlanApp extends StatelessWidget {
  const TerraPlanApp({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TerraPlan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: HomeShell(
        mapViewModel: mapViewModel,
        tripsViewModel: tripsViewModel,
        offlineViewModel: offlineViewModel,
        updateCheckService: updateCheckService,
      ),
    );
  }
}
