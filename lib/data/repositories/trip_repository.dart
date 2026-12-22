import '../../domain/models/trip_itinerary.dart';
import '../services/local_storage_service.dart';

class TripRepository {
  TripRepository({required LocalStorageService storage}) : _storage = storage;

  final LocalStorageService _storage;

  Future<List<TripItinerary>> loadTrips() async {
    final rawList = await _storage.loadTripsJson();
    return rawList.map(TripItinerary.fromJson).toList();
  }

  Future<void> saveTrips(List<TripItinerary> trips) async {
    await _storage.saveTripsJson(trips.map((t) => t.toJson()).toList());
  }

  Future<String?> loadActiveTripId() => _storage.loadActiveTripId();

  Future<void> saveActiveTripId(String? id) => _storage.saveActiveTripId(id);
}
