import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';
import '../../domain/models/trip_itinerary.dart';

enum ExportFormat { json, gpx }

class SavedExportFile {
  const SavedExportFile({
    required this.name,
    required this.path,
    required this.format,
    required this.modifiedAt,
    required this.sizeBytes,
  });

  final String name;
  final String path;
  final ExportFormat format;
  final DateTime modifiedAt;
  final int sizeBytes;
}

class ItineraryTransferService {
  const ItineraryTransferService();

  static const Uuid _uuid = Uuid();

  /// Exports a [TripItinerary] as formatted JSON preserving all days, stops,
  /// categories, times, notes, and accent color.
  String exportTripToJson(TripItinerary trip) {
    final payload = <String, dynamic>{
      'format': 'terraplan-itinerary',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'trip': trip.toJson(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Exports a [TripItinerary] as GPX 1.1 containing waypoints (`<wpt>`) and
  /// an ordered track (`<trk>`/`<trkseg>`/`<trkpt>`) compatible with standard
  /// GPS and mapping apps.
  String exportTripToGpx(TripItinerary trip) {
    final builder = XmlBuilder();
    builder.processing('xml', 'version="1.0" encoding="UTF-8"');
    builder.element(
      'gpx',
      attributes: {
        'version': '1.1',
        'creator': 'TerraPlan',
        'xmlns': 'http://www.topografix.com/GPX/1/1',
      },
      nest: () {
        builder.element(
          'metadata',
          nest: () {
            builder.element('name', nest: trip.name);
            if (trip.destination.isNotEmpty || trip.notes.isNotEmpty) {
              builder.element(
                'desc',
                nest: [
                  if (trip.destination.isNotEmpty) trip.destination,
                  if (trip.notes.isNotEmpty) trip.notes,
                ].join(' — '),
              );
            }
            builder.element('time', nest: trip.startDate.toUtc().toIso8601String());
          },
        );

        for (final day in trip.days) {
          for (final stop in day.stops) {
            builder.element(
              'wpt',
              attributes: {
                'lat': stop.latitude.toStringAsFixed(6),
                'lon': stop.longitude.toStringAsFixed(6),
              },
              nest: () {
                builder.element('name', nest: stop.title);
                final descParts = [
                  'Day ${day.dayNumber}',
                  stop.category.label,
                  if (stop.timeLabel.isNotEmpty) stop.timeLabel,
                  if (stop.notes.isNotEmpty) stop.notes,
                ];
                builder.element('desc', nest: descParts.join(' | '));
                builder.element('type', nest: stop.category.name);
              },
            );
          }
        }

        final allStops = trip.allStops;
        if (allStops.isNotEmpty) {
          builder.element(
            'trk',
            nest: () {
              builder.element('name', nest: trip.name);
              for (final day in trip.days) {
                if (day.stops.isEmpty) continue;
                builder.element(
                  'trkseg',
                  nest: () {
                    for (final stop in day.stops) {
                      builder.element(
                        'trkpt',
                        attributes: {
                          'lat': stop.latitude.toStringAsFixed(6),
                          'lon': stop.longitude.toStringAsFixed(6),
                        },
                        nest: () {
                          builder.element('name', nest: stop.title);
                        },
                      );
                    }
                  },
                );
              }
            },
          );
        }
      },
    );

    return builder.buildDocument().toXmlString(pretty: true);
  }

  /// Imports a trip from either JSON (TerraPlan envelope or raw trip JSON)
  /// or GPX 1.1 XML content. Always assigns fresh IDs so imports never collide
  /// with existing saved trips.
  TripItinerary importFromString(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Input is empty. Paste JSON or GPX content.');
    }

    if (trimmed.startsWith('<')) {
      return importTripFromGpx(trimmed);
    }
    return importTripFromJson(trimmed);
  }

  TripItinerary importTripFromJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object for trip import.');
    }

    final tripMap = decoded['trip'] is Map
        ? Map<String, dynamic>.from(decoded['trip'] as Map)
        : decoded;

    if (tripMap['name'] is! String || (tripMap['name'] as String).trim().isEmpty) {
      throw const FormatException('Trip JSON must include a non-empty "name".');
    }

    final parsed = TripItinerary.fromJson(tripMap);
    final days = parsed.days.isEmpty
        ? [const TripDay(dayNumber: 1)]
        : parsed.days
              .asMap()
              .entries
              .map(
                (entry) => TripDay(
                  dayNumber: entry.key + 1,
                  title: entry.value.title,
                  stops: entry.value.stops
                      .map((s) => s.copyWith(id: _uuid.v4()))
                      .toList(),
                ),
              )
              .toList();

    return parsed.copyWith(id: _uuid.v4(), days: days);
  }

  TripItinerary importTripFromGpx(String rawGpx) {
    final doc = XmlDocument.parse(rawGpx);
    final gpxEl = doc.rootElement;
    if (gpxEl.name.local != 'gpx') {
      throw const FormatException('Not a valid GPX document (<gpx> root missing).');
    }

    final meta = gpxEl.getElement('metadata');
    final trk = gpxEl.getElement('trk');
    final name =
        meta?.getElement('name')?.innerText.trim().nullIfEmpty ??
        trk?.getElement('name')?.innerText.trim().nullIfEmpty ??
        'Imported GPX Trip';
    final desc = meta?.getElement('desc')?.innerText.trim() ?? '';
    final timeRaw = meta?.getElement('time')?.innerText.trim() ?? '';
    final startDate = DateTime.tryParse(timeRaw) ?? DateTime.now();

    final dayStops = <int, List<ItineraryStop>>{};
    final wpts = gpxEl.findAllElements('wpt').toList();

    if (wpts.isNotEmpty) {
      for (final wpt in wpts) {
        final lat = double.tryParse(wpt.getAttribute('lat') ?? '');
        final lon = double.tryParse(wpt.getAttribute('lon') ?? '');
        if (lat == null || lon == null) continue;

        final stopName =
            wpt.getElement('name')?.innerText.trim().nullIfEmpty ?? 'Waypoint';
        final rawDesc = wpt.getElement('desc')?.innerText.trim() ?? '';
        final rawType = wpt.getElement('type')?.innerText.trim();

        var dayNum = 1;
        var timeLabel = '';
        var notes = rawDesc;

        // Parse TerraPlan's exported "Day X | Category | Time | Notes" metadata.
        final parts = rawDesc.split('|').map((p) => p.trim()).toList();
        if (parts.isNotEmpty && parts.first.startsWith('Day ')) {
          final parsedDay = int.tryParse(parts.first.substring(4).trim());
          if (parsedDay != null && parsedDay >= 1 && parsedDay <= 60) {
            dayNum = parsedDay;
          }
          final remaining = parts.skip(1).toList();
          if (remaining.isNotEmpty &&
              StopCategory.values.any((c) => c.label == remaining.first)) {
            remaining.removeAt(0);
          }
          if (remaining.isNotEmpty &&
              RegExp(r'^\d{1,2}:\d{2}').hasMatch(remaining.first)) {
            timeLabel = remaining.removeAt(0);
          }
          notes = remaining.join(' | ');
        }

        final stop = ItineraryStop(
          id: _uuid.v4(),
          title: stopName,
          latitude: lat.clamp(-85.0, 85.0),
          longitude: lon.clamp(-180.0, 180.0),
          category: StopCategory.fromName(rawType),
          timeLabel: timeLabel,
          notes: notes,
        );
        dayStops.putIfAbsent(dayNum, () => []).add(stop);
      }
    } else {
      // Fallback: import trackpoints or route points if no <wpt> nodes exist.
      final trkSegs = gpxEl.findAllElements('trkseg').toList();
      if (trkSegs.isNotEmpty) {
        for (var i = 0; i < trkSegs.length; i++) {
          final pts = trkSegs[i].findElements('trkpt');
          var idx = 1;
          for (final pt in pts) {
            final lat = double.tryParse(pt.getAttribute('lat') ?? '');
            final lon = double.tryParse(pt.getAttribute('lon') ?? '');
            if (lat == null || lon == null) continue;
            dayStops.putIfAbsent(i + 1, () => []).add(
              ItineraryStop(
                id: _uuid.v4(),
                title:
                    pt.getElement('name')?.innerText.trim().nullIfEmpty ??
                    'Point $idx',
                latitude: lat.clamp(-85.0, 85.0),
                longitude: lon.clamp(-180.0, 180.0),
                category: StopCategory.custom,
              ),
            );
            idx++;
          }
        }
      } else {
        final rtePts = gpxEl.findAllElements('rtept').toList();
        var idx = 1;
        for (final pt in rtePts) {
          final lat = double.tryParse(pt.getAttribute('lat') ?? '');
          final lon = double.tryParse(pt.getAttribute('lon') ?? '');
          if (lat == null || lon == null) continue;
          dayStops.putIfAbsent(1, () => []).add(
            ItineraryStop(
              id: _uuid.v4(),
              title:
                  pt.getElement('name')?.innerText.trim().nullIfEmpty ??
                  'Route Stop $idx',
              latitude: lat.clamp(-85.0, 85.0),
              longitude: lon.clamp(-180.0, 180.0),
              category: StopCategory.sightseeing,
            ),
          );
          idx++;
        }
      }
    }

    if (dayStops.isEmpty) {
      throw const FormatException('No waypoints, route points, or track points found in GPX.');
    }

    final sortedKeys = dayStops.keys.toList()..sort();
    final days = sortedKeys
        .map((dayNum) => TripDay(dayNumber: dayNum, stops: dayStops[dayNum]!))
        .toList();

    return TripItinerary(
      id: _uuid.v4(),
      name: name,
      destination: '',
      startDate: DateTime(startDate.year, startDate.month, startDate.day),
      days: days,
      notes: desc,
    );
  }

  Future<Directory> _getExportsDirectory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/terraplan_exports');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> saveExportToFile(TripItinerary trip, ExportFormat format) async {
    final dir = await _getExportsDirectory();
    final slug = trip.name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final safeSlug = slug.isEmpty ? 'trip' : slug;
    final ext = format == ExportFormat.json ? 'json' : 'gpx';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/${safeSlug}_$timestamp.$ext');
    final content = format == ExportFormat.json
        ? exportTripToJson(trip)
        : exportTripToGpx(trip);
    return file.writeAsString(content);
  }

  Future<List<SavedExportFile>> listSavedExports() async {
    try {
      final dir = await _getExportsDirectory();
      final files = await dir.list().toList();
      final results = <SavedExportFile>[];
      for (final entity in files) {
        if (entity is! File) continue;
        final lower = entity.path.toLowerCase();
        if (!lower.endsWith('.json') && !lower.endsWith('.gpx')) continue;
        final stat = await entity.stat();
        final name = entity.path.split(Platform.pathSeparator).last;
        results.add(
          SavedExportFile(
            name: name,
            path: entity.path,
            format: lower.endsWith('.gpx')
                ? ExportFormat.gpx
                : ExportFormat.json,
            modifiedAt: stat.modified,
            sizeBytes: stat.size,
          ),
        );
      }
      results.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
      return results;
    } catch (_) {
      return const [];
    }
  }

  Future<String> readExportFile(String path) => File(path).readAsString();
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
