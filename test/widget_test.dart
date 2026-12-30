import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terraplan/data/repositories/offline_repository.dart';
import 'package:terraplan/data/repositories/trip_repository.dart';
import 'package:terraplan/data/services/geocoding_service.dart';
import 'package:terraplan/data/services/itinerary_transfer_service.dart';
import 'package:terraplan/data/services/local_storage_service.dart';
import 'package:terraplan/data/services/offline_map_service.dart';
import 'package:terraplan/data/services/update_check_service.dart';
import 'package:terraplan/data/services/world_data_service.dart';
import 'package:terraplan/domain/models/trip_itinerary.dart';
import 'package:terraplan/main.dart';
import 'package:terraplan/ui/features/itineraries/view_models/trips_view_model.dart';
import 'package:terraplan/ui/features/map/view_models/map_view_model.dart';
import 'package:terraplan/ui/features/offline/view_models/offline_view_model.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('TripsViewModel creates, reorders, and persists stops', () async {
    final storage = LocalStorageService();
    final repo = TripRepository(storage: storage);
    final vm = TripsViewModel(repository: repo);

    await vm.load();
    expect(vm.trips, isEmpty);

    final trip = await vm.createTrip(
      name: 'Europe Loop',
      destination: 'Istanbul · Rome',
      startDate: DateTime(2027, 5, 1),
      dayCount: 2,
    );
    expect(vm.trips.length, 1);
    expect(vm.activeTrip?.id, trip.id);

    await vm.addStop(
      tripId: trip.id,
      dayNumber: 1,
      title: 'Hagia Sophia',
      latitude: 41.0086,
      longitude: 28.9802,
      category: StopCategory.sightseeing,
    );
    await vm.addStop(
      tripId: trip.id,
      dayNumber: 1,
      title: 'Galata Tower',
      latitude: 41.0256,
      longitude: 28.9741,
      category: StopCategory.sightseeing,
    );

    expect(vm.activeTrip?.days.first.stops.length, 2);

    await vm.reorderStops(
      tripId: trip.id,
      dayNumber: 1,
      oldIndex: 0,
      newIndex: 2,
    );
    expect(vm.activeTrip?.days.first.stops.first.title, 'Galata Tower');

    // Verify persistence by reloading in a fresh ViewModel.
    final reloaded = TripsViewModel(repository: repo);
    await reloaded.load();
    expect(reloaded.trips.single.name, 'Europe Loop');
    expect(reloaded.trips.single.totalStops, 2);
  });

  test('GeocodingService returns offline world matches across continents', () {
    final service = GeocodingService();
    expect(service.searchOffline('tokyo').first.name, 'Tokyo');
    expect(service.searchOffline('istanbul').first.name, 'Istanbul');
    expect(service.searchOffline('sydney').first.name, 'Sydney');
    expect(service.searchOffline('cairo').first.name, 'Cairo');
    expect(service.searchOffline('rio').first.name, 'Rio de Janeiro');
  });

  testWidgets('TerraPlan renders 3D Globe, Trips, and Offline tabs', (
    tester,
  ) async {
    final storage = LocalStorageService();
    final mapVm = MapViewModel(
      worldDataService: WorldDataService(),
      geocodingService: GeocodingService(),
    );
    final tripsVm = TripsViewModel(repository: TripRepository(storage: storage));
    final offlineVm = OfflineViewModel(
      repository: OfflineRepository(
        mapService: OfflineMapService(),
        storage: storage,
      ),
    );

    await tripsVm.load();

    await tester.pumpWidget(
      TerraPlanApp(
        mapViewModel: mapVm,
        tripsViewModel: tripsVm,
        offlineViewModel: offlineVm,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3D Globe'), findsOneWidget);
    expect(find.text('Trips'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Europe'), findsOneWidget);
    expect(find.text('Asia'), findsOneWidget);

    // Switch to Trips tab and create a sample itinerary.
    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(find.text('Plan Your Next Journey'), findsOneWidget);

    await tester.tap(find.text('Load Example Multi-Continent Trip'));
    await tester.pumpAndSettle();
    expect(find.text('Grand Horizons Tour'), findsOneWidget);

    // Switch to Offline tab.
    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();
    expect(find.text('Offline Mode'), findsOneWidget);
    expect(find.text('Saved On Device'), findsOneWidget);
    expect(find.byIcon(Icons.offline_pin_rounded), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Downloadable Map Packs'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Downloadable Map Packs'), findsOneWidget);
  });

  test('ItineraryTransferService round-trips JSON and GPX 1.1', () {
    const transfer = ItineraryTransferService();
    final trip = TripItinerary(
      id: 'orig-id',
      name: 'Mediterranean Escape',
      destination: 'Istanbul · Rome',
      startDate: DateTime(2027, 6, 15),
      notes: 'Offline travel plan',
      days: const [
        TripDay(
          dayNumber: 1,
          title: 'Istanbul',
          stops: [
            ItineraryStop(
              id: 's1',
              title: 'Hagia Sophia',
              latitude: 41.0086,
              longitude: 28.9802,
              category: StopCategory.sightseeing,
              timeLabel: '09:30',
              notes: 'Bring scarf',
            ),
          ],
        ),
        TripDay(
          dayNumber: 2,
          title: 'Rome',
          stops: [
            ItineraryStop(
              id: 's2',
              title: 'Colosseum',
              latitude: 41.8902,
              longitude: 12.4922,
              category: StopCategory.sightseeing,
              timeLabel: '14:00',
              notes: 'Booked online',
            ),
          ],
        ),
      ],
    );

    // JSON round-trip preserves full structure with fresh IDs.
    final jsonText = transfer.exportTripToJson(trip);
    final fromJson = transfer.importFromString(jsonText);
    expect(fromJson.name, 'Mediterranean Escape');
    expect(fromJson.id, isNot('orig-id'));
    expect(fromJson.days.length, 2);
    expect(fromJson.totalStops, 2);
    expect(fromJson.days[0].stops.first.title, 'Hagia Sophia');
    expect(fromJson.days[1].stops.first.notes, 'Booked online');

    // GPX 1.1 round-trip preserves days, coordinates, times, and notes.
    final gpxText = transfer.exportTripToGpx(trip);
    expect(gpxText, contains('<gpx version="1.1"'));
    final fromGpx = transfer.importFromString(gpxText);
    expect(fromGpx.name, 'Mediterranean Escape');
    expect(fromGpx.days.length, 2);
    expect(fromGpx.days[0].stops.first.timeLabel, '09:30');
    expect(fromGpx.days[0].stops.first.notes, 'Bring scarf');
    expect(fromGpx.days[1].stops.first.latitude, closeTo(41.8902, 0.0001));

    // Reject empty or malformed input cleanly.
    expect(() => transfer.importFromString('   '), throwsFormatException);
  });

  test('AppUpdateInfo flags optional vs mandatory updates accurately', () {
    const upToDate = AppUpdateInfo(
      currentVersion: '1.0.0',
      currentBuild: 2,
      latestVersion: '1.0.0',
      latestBuild: 2,
      minSupportedBuild: 1,
      forceUpdate: false,
      releaseNotes: '',
      androidApkUrl: UpdateCheckService.defaultApkUrl,
      webAppUrl: UpdateCheckService.defaultWebUrl,
    );
    expect(upToDate.isUpdateAvailable, isFalse);
    expect(upToDate.isUpdateRequired, isFalse);

    const optional = AppUpdateInfo(
      currentVersion: '1.0.0',
      currentBuild: 1,
      latestVersion: '1.1.0',
      latestBuild: 2,
      minSupportedBuild: 1,
      forceUpdate: false,
      releaseNotes: 'New continent layers',
      androidApkUrl: UpdateCheckService.defaultApkUrl,
      webAppUrl: UpdateCheckService.defaultWebUrl,
    );
    expect(optional.isUpdateAvailable, isTrue);
    expect(optional.isUpdateRequired, isFalse);

    const mandatory = AppUpdateInfo(
      currentVersion: '1.0.0',
      currentBuild: 1,
      latestVersion: '2.0.0',
      latestBuild: 3,
      minSupportedBuild: 2,
      forceUpdate: false,
      releaseNotes: 'Required update for new inputs',
      androidApkUrl: UpdateCheckService.defaultApkUrl,
      webAppUrl: UpdateCheckService.defaultWebUrl,
    );
    expect(mandatory.isUpdateAvailable, isTrue);
    expect(mandatory.isUpdateRequired, isTrue);

    const forcedFlag = AppUpdateInfo(
      currentVersion: '1.0.0',
      currentBuild: 2,
      latestVersion: '1.0.1',
      latestBuild: 3,
      minSupportedBuild: 1,
      forceUpdate: true,
      releaseNotes: 'Urgent update',
      androidApkUrl: UpdateCheckService.defaultApkUrl,
      webAppUrl: UpdateCheckService.defaultWebUrl,
    );
    expect(forcedFlag.isUpdateRequired, isTrue);
  });
}
