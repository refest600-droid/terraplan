import 'package:flutter/material.dart';

enum StopCategory {
  sightseeing('Sightseeing', Icons.landscape_rounded, Color(0xFF0EA5E9)),
  food('Food & Cafe', Icons.restaurant_rounded, Color(0xFFF97316)),
  stay('Stay', Icons.hotel_rounded, Color(0xFF8B5CF6)),
  transit('Transit', Icons.flight_takeoff_rounded, Color(0xFF14B8A6)),
  nature('Nature', Icons.park_rounded, Color(0xFF22C55E)),
  custom('Custom Pin', Icons.place_rounded, Color(0xFFE11D48));

  const StopCategory(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  static StopCategory fromName(String? value) {
    return StopCategory.values.firstWhere(
      (c) => c.name == value,
      orElse: () => StopCategory.custom,
    );
  }
}

class ItineraryStop {
  const ItineraryStop({
    required this.id,
    required this.title,
    required this.latitude,
    required this.longitude,
    this.category = StopCategory.sightseeing,
    this.timeLabel = '',
    this.notes = '',
    this.address = '',
  });

  final String id;
  final String title;
  final double latitude;
  final double longitude;
  final StopCategory category;
  final String timeLabel;
  final String notes;
  final String address;

  ItineraryStop copyWith({
    String? id,
    String? title,
    double? latitude,
    double? longitude,
    StopCategory? category,
    String? timeLabel,
    String? notes,
    String? address,
  }) {
    return ItineraryStop(
      id: id ?? this.id,
      title: title ?? this.title,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      category: category ?? this.category,
      timeLabel: timeLabel ?? this.timeLabel,
      notes: notes ?? this.notes,
      address: address ?? this.address,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'latitude': latitude,
    'longitude': longitude,
    'category': category.name,
    'timeLabel': timeLabel,
    'notes': notes,
    'address': address,
  };

  factory ItineraryStop.fromJson(Map<String, dynamic> json) {
    return ItineraryStop(
      id: json['id'] as String,
      title: json['title'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      category: StopCategory.fromName(json['category'] as String?),
      timeLabel: (json['timeLabel'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
    );
  }
}

class TripDay {
  const TripDay({
    required this.dayNumber,
    this.title = '',
    this.stops = const [],
  });

  final int dayNumber;
  final String title;
  final List<ItineraryStop> stops;

  TripDay copyWith({
    int? dayNumber,
    String? title,
    List<ItineraryStop>? stops,
  }) {
    return TripDay(
      dayNumber: dayNumber ?? this.dayNumber,
      title: title ?? this.title,
      stops: stops ?? this.stops,
    );
  }

  Map<String, dynamic> toJson() => {
    'dayNumber': dayNumber,
    'title': title,
    'stops': stops.map((s) => s.toJson()).toList(),
  };

  factory TripDay.fromJson(Map<String, dynamic> json) {
    final rawStops = (json['stops'] as List<dynamic>?) ?? const [];
    return TripDay(
      dayNumber: (json['dayNumber'] as num).toInt(),
      title: (json['title'] as String?) ?? '',
      stops: rawStops
          .map((e) => ItineraryStop.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class TripItinerary {
  const TripItinerary({
    required this.id,
    required this.name,
    required this.destination,
    required this.startDate,
    required this.days,
    this.notes = '',
    this.colorHex = '#0EA5E9',
  });

  final String id;
  final String name;
  final String destination;
  final DateTime startDate;
  final List<TripDay> days;
  final String notes;
  final String colorHex;

  int get totalStops => days.fold(0, (sum, day) => sum + day.stops.length);

  DateTime get endDate =>
      startDate.add(Duration(days: days.isEmpty ? 0 : days.length - 1));

  List<ItineraryStop> get allStops =>
      days.expand((day) => day.stops).toList(growable: false);

  Color get accentColor {
    final hex = colorHex.replaceFirst('#', '');
    if (hex.length == 6) {
      return Color(int.parse('FF$hex', radix: 16));
    }
    return const Color(0xFF0EA5E9);
  }

  TripItinerary copyWith({
    String? id,
    String? name,
    String? destination,
    DateTime? startDate,
    List<TripDay>? days,
    String? notes,
    String? colorHex,
  }) {
    return TripItinerary(
      id: id ?? this.id,
      name: name ?? this.name,
      destination: destination ?? this.destination,
      startDate: startDate ?? this.startDate,
      days: days ?? this.days,
      notes: notes ?? this.notes,
      colorHex: colorHex ?? this.colorHex,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'destination': destination,
    'startDate': startDate.toIso8601String(),
    'days': days.map((d) => d.toJson()).toList(),
    'notes': notes,
    'colorHex': colorHex,
  };

  factory TripItinerary.fromJson(Map<String, dynamic> json) {
    final rawDays = (json['days'] as List<dynamic>?) ?? const [];
    return TripItinerary(
      id: json['id'] as String,
      name: json['name'] as String,
      destination: (json['destination'] as String?) ?? '',
      startDate: DateTime.tryParse((json['startDate'] as String?) ?? '') ??
          DateTime.now(),
      days: rawDays
          .map((e) => TripDay.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      notes: (json['notes'] as String?) ?? '',
      colorHex: (json['colorHex'] as String?) ?? '#0EA5E9',
    );
  }
}
