import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../data/repositories/trip_repository.dart';
import '../../../../domain/models/trip_itinerary.dart';

class TripsViewModel extends ChangeNotifier {
  TripsViewModel({required TripRepository repository})
    : _repository = repository;

  final TripRepository _repository;
  final Uuid _uuid = const Uuid();

  List<TripItinerary> _trips = [];
  List<TripItinerary> get trips => List.unmodifiable(_trips);

  String? _activeTripId;
  String? get activeTripId => _activeTripId;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  TripItinerary? get activeTrip {
    if (_trips.isEmpty) return null;
    if (_activeTripId == null) return _trips.first;
    return _trips.firstWhere(
      (t) => t.id == _activeTripId,
      orElse: () => _trips.first,
    );
  }

  TripItinerary? getTripById(String id) {
    for (final trip in _trips) {
      if (trip.id == id) return trip;
    }
    return null;
  }

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      _trips = await _repository.loadTrips();
      final savedActiveId = await _repository.loadActiveTripId();
      if (savedActiveId != null && _trips.any((t) => t.id == savedActiveId)) {
        _activeTripId = savedActiveId;
      } else {
        _activeTripId = _trips.isNotEmpty ? _trips.first.id : null;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setActiveTrip(String id) async {
    if (_activeTripId == id) return;
    _activeTripId = id;
    notifyListeners();
    await _repository.saveActiveTripId(id);
  }

  Future<TripItinerary> createTrip({
    required String name,
    required String destination,
    required DateTime startDate,
    required int dayCount,
    String notes = '',
    String colorHex = '#0EA5E9',
  }) async {
    final safeDays = dayCount.clamp(1, 30);
    final trip = TripItinerary(
      id: _uuid.v4(),
      name: name.trim(),
      destination: destination.trim(),
      startDate: DateTime(startDate.year, startDate.month, startDate.day),
      days: List.generate(
        safeDays,
        (index) => TripDay(dayNumber: index + 1),
      ),
      notes: notes.trim(),
      colorHex: colorHex,
    );
    _trips = [trip, ..._trips];
    _activeTripId = trip.id;
    notifyListeners();
    await _persist();
    return trip;
  }

  Future<void> updateTrip(TripItinerary updated) async {
    _trips = _trips.map((t) => t.id == updated.id ? updated : t).toList();
    notifyListeners();
    await _persist();
  }

  Future<void> deleteTrip(String id) async {
    _trips = _trips.where((t) => t.id != id).toList();
    if (_activeTripId == id) {
      _activeTripId = _trips.isNotEmpty ? _trips.first.id : null;
    }
    notifyListeners();
    await _persist();
  }

  Future<TripItinerary> importTrip(TripItinerary imported) async {
    _trips = [imported, ..._trips];
    _activeTripId = imported.id;
    notifyListeners();
    await _persist();
    return imported;
  }

  Future<void> addDay(String tripId, {String title = ''}) async {
    final trip = getTripById(tripId);
    if (trip == null) return;
    final nextNum = trip.days.length + 1;
    final updated = trip.copyWith(
      days: [
        ...trip.days,
        TripDay(dayNumber: nextNum, title: title.trim()),
      ],
    );
    await updateTrip(updated);
  }

  Future<void> addStop({
    required String tripId,
    required int dayNumber,
    required String title,
    required double latitude,
    required double longitude,
    StopCategory category = StopCategory.sightseeing,
    String timeLabel = '',
    String notes = '',
    String address = '',
  }) async {
    final trip = getTripById(tripId);
    if (trip == null) return;

    final stop = ItineraryStop(
      id: _uuid.v4(),
      title: title.trim(),
      latitude: latitude,
      longitude: longitude,
      category: category,
      timeLabel: timeLabel.trim(),
      notes: notes.trim(),
      address: address.trim(),
    );

    final updatedDays = trip.days.map((day) {
      if (day.dayNumber != dayNumber) return day;
      return day.copyWith(stops: [...day.stops, stop]);
    }).toList();

    await updateTrip(trip.copyWith(days: updatedDays));
  }

  Future<void> updateStop({
    required String tripId,
    required int dayNumber,
    required ItineraryStop updatedStop,
  }) async {
    final trip = getTripById(tripId);
    if (trip == null) return;

    final updatedDays = trip.days.map((day) {
      if (day.dayNumber != dayNumber) return day;
      return day.copyWith(
        stops: day.stops
            .map((s) => s.id == updatedStop.id ? updatedStop : s)
            .toList(),
      );
    }).toList();

    await updateTrip(trip.copyWith(days: updatedDays));
  }

  Future<void> deleteStop({
    required String tripId,
    required int dayNumber,
    required String stopId,
  }) async {
    final trip = getTripById(tripId);
    if (trip == null) return;

    final updatedDays = trip.days.map((day) {
      if (day.dayNumber != dayNumber) return day;
      return day.copyWith(
        stops: day.stops.where((s) => s.id != stopId).toList(),
      );
    }).toList();

    await updateTrip(trip.copyWith(days: updatedDays));
  }

  Future<void> reorderStops({
    required String tripId,
    required int dayNumber,
    required int oldIndex,
    required int newIndex,
  }) async {
    final trip = getTripById(tripId);
    if (trip == null) return;

    final updatedDays = trip.days.map((day) {
      if (day.dayNumber != dayNumber) return day;
      final list = List<ItineraryStop>.from(day.stops);
      final targetIndex = newIndex > oldIndex ? newIndex - 1 : newIndex;
      final item = list.removeAt(oldIndex);
      list.insert(targetIndex, item);
      return day.copyWith(stops: list);
    }).toList();

    await updateTrip(trip.copyWith(days: updatedDays));
  }

  Future<TripItinerary> addSampleItinerary() async {
    final now = DateTime.now();
    final trip = TripItinerary(
      id: _uuid.v4(),
      name: 'Grand Horizons Tour',
      destination: 'Istanbul · Rome · Tokyo',
      startDate: DateTime(now.year, now.month, now.day).add(const Duration(days: 7)),
      colorHex: '#0EA5E9',
      notes: 'Sample multi-continent itinerary saved offline.',
      days: [
        TripDay(
          dayNumber: 1,
          title: 'Istanbul',
          stops: [
            ItineraryStop(
              id: _uuid.v4(),
              title: 'Hagia Sophia',
              latitude: 41.0086,
              longitude: 28.9802,
              category: StopCategory.sightseeing,
              timeLabel: '09:30',
              notes: 'Morning visit in Sultanahmet',
            ),
            ItineraryStop(
              id: _uuid.v4(),
              title: 'Galata Tower',
              latitude: 41.0256,
              longitude: 28.9741,
              category: StopCategory.sightseeing,
              timeLabel: '16:00',
              notes: 'Sunset panoramic view across the Bosphorus',
            ),
          ],
        ),
        TripDay(
          dayNumber: 2,
          title: 'Rome',
          stops: [
            ItineraryStop(
              id: _uuid.v4(),
              title: 'Colosseum',
              latitude: 41.8902,
              longitude: 12.4922,
              category: StopCategory.sightseeing,
              timeLabel: '10:00',
              notes: 'Timed entry ticket saved in notes',
            ),
            ItineraryStop(
              id: _uuid.v4(),
              title: 'Trevi Fountain',
              latitude: 41.9009,
              longitude: 12.4833,
              category: StopCategory.food,
              timeLabel: '19:30',
              notes: 'Gelato & evening walk',
            ),
          ],
        ),
        TripDay(
          dayNumber: 3,
          title: 'Tokyo',
          stops: [
            ItineraryStop(
              id: _uuid.v4(),
              title: 'Senso-ji Temple',
              latitude: 35.7148,
              longitude: 139.7967,
              category: StopCategory.sightseeing,
              timeLabel: '08:30',
              notes: 'Asakusa historic temple district',
            ),
            ItineraryStop(
              id: _uuid.v4(),
              title: 'Shibuya Crossing',
              latitude: 35.6595,
              longitude: 139.7004,
              category: StopCategory.custom,
              timeLabel: '20:00',
              notes: 'Night skyline & dinner',
            ),
          ],
        ),
      ],
    );
    _trips = [trip, ..._trips];
    _activeTripId = trip.id;
    notifyListeners();
    await _persist();
    return trip;
  }

  Future<void> _persist() async {
    await _repository.saveTrips(_trips);
    await _repository.saveActiveTripId(_activeTripId);
  }
}
