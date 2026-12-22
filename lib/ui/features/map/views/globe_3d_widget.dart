import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../domain/models/trip_itinerary.dart';
import '../../../../domain/models/world_geometry.dart';

class Globe3dWidget extends StatefulWidget {
  const Globe3dWidget({
    super.key,
    required this.atlas,
    required this.stops,
    required this.centerLat,
    required this.centerLng,
    required this.zoom,
    required this.cameraVersion,
    required this.onCameraChanged,
    required this.onLongPressLocation,
    required this.onStopTapped,
    this.routeColor = const Color(0xFF38BDF8),
  });

  final WorldAtlasData atlas;
  final List<ItineraryStop> stops;
  final double centerLat;
  final double centerLng;
  final double zoom;
  final int cameraVersion;
  final void Function(double lat, double lng, double zoom) onCameraChanged;
  final void Function(double lat, double lng) onLongPressLocation;
  final void Function(ItineraryStop stop) onStopTapped;
  final Color routeColor;

  @override
  State<Globe3dWidget> createState() => _Globe3dWidgetState();
}

class _Globe3dWidgetState extends State<Globe3dWidget>
    with SingleTickerProviderStateMixin {
  late double _lat;
  late double _lng;
  late double _zoom;
  late double _startZoom;
  Offset? _lastFocalPoint;

  late final AnimationController _animController;
  double _animFromLat = 0;
  double _animFromLng = 0;
  double _animFromZoom = 1;
  double _animToLat = 0;
  double _animToLng = 0;
  double _animToZoom = 1;

  Size _lastSize = Size.zero;

  @override
  void initState() {
    super.initState();
    _lat = widget.centerLat;
    _lng = widget.centerLng;
    _zoom = widget.zoom;
    _startZoom = _zoom;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addListener(() {
        final t = Curves.easeInOutCubic.transform(_animController.value);
        var dLng = _animToLng - _animFromLng;
        if (dLng > 180) dLng -= 360;
        if (dLng < -180) dLng += 360;
        setState(() {
          _lat = _animFromLat + (_animToLat - _animFromLat) * t;
          _lng = _normalizeLng(_animFromLng + dLng * t);
          _zoom = _animFromZoom + (_animToZoom - _animFromZoom) * t;
        });
        widget.onCameraChanged(_lat, _lng, _zoom);
      });
  }

  @override
  void didUpdateWidget(covariant Globe3dWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cameraVersion != oldWidget.cameraVersion) {
      _animateTo(widget.centerLat, widget.centerLng, widget.zoom);
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  double _normalizeLng(double lng) => ((lng + 180) % 360 + 360) % 360 - 180;

  void _animateTo(double toLat, double toLng, double toZoom) {
    _animFromLat = _lat;
    _animFromLng = _lng;
    _animFromZoom = _zoom;
    _animToLat = toLat.clamp(-85.0, 85.0);
    _animToLng = _normalizeLng(toLng);
    _animToZoom = toZoom.clamp(0.85, 5.5);
    _animController.forward(from: 0);
  }

  ({double lat, double lng})? _screenToLatLng(Offset localPos) {
    if (_lastSize.isEmpty) return null;
    final cx = _lastSize.width / 2;
    final cy = _lastSize.height / 2;
    final radius = math.min(_lastSize.width, _lastSize.height) * 0.41 * _zoom;
    if (radius <= 0) return null;

    final x = (localPos.dx - cx) / radius;
    final y = (cy - localPos.dy) / radius;
    final rho = math.sqrt(x * x + y * y);
    if (rho > 1.0) return null;
    if (rho < 1e-6) return (lat: _lat, lng: _lng);

    final c = math.asin(rho.clamp(-1.0, 1.0));
    final sinC = math.sin(c);
    final cosC = math.cos(c);
    final phi0 = _lat * math.pi / 180;
    final lam0 = _lng * math.pi / 180;

    final latRad = math.asin(
      (cosC * math.sin(phi0) + (y * sinC * math.cos(phi0)) / rho).clamp(
        -1.0,
        1.0,
      ),
    );
    final lngRad =
        lam0 +
        math.atan2(
          x * sinC,
          rho * math.cos(phi0) * cosC - y * math.sin(phi0) * sinC,
        );

    return (
      lat: latRad * 180 / math.pi,
      lng: _normalizeLng(lngRad * 180 / math.pi),
    );
  }

  ItineraryStop? _hitTestStop(Offset localPos) {
    if (_lastSize.isEmpty || widget.stops.isEmpty) return null;
    final cx = _lastSize.width / 2;
    final cy = _lastSize.height / 2;
    final radius = math.min(_lastSize.width, _lastSize.height) * 0.41 * _zoom;

    ItineraryStop? best;
    double bestDist = 26;
    for (final stop in widget.stops) {
      final p = _projectPoint(stop.latitude, stop.longitude, _lat, _lng);
      if (p.z < 0.0) continue;
      final screen = Offset(cx + radius * p.x, cy - radius * p.y);
      final d = (screen - localPos).distance;
      if (d < bestDist) {
        bestDist = d;
        best = stop;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _lastSize = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (details) {
            _animController.stop();
            _startZoom = _zoom;
            _lastFocalPoint = details.localFocalPoint;
          },
          onScaleUpdate: (details) {
            final prev = _lastFocalPoint;
            _lastFocalPoint = details.localFocalPoint;
            setState(() {
              final nextZoom = (_startZoom * details.scale).clamp(0.85, 5.5);
              if (prev != null) {
                final delta = details.localFocalPoint - prev;
                final degPerPx = 0.34 / _zoom;
                _lng = _normalizeLng(_lng - delta.dx * degPerPx);
                _lat = (_lat + delta.dy * degPerPx).clamp(-85.0, 85.0);
              }
              _zoom = nextZoom;
            });
            widget.onCameraChanged(_lat, _lng, _zoom);
          },
          onTapUp: (details) {
            final hit = _hitTestStop(details.localPosition);
            if (hit != null) {
              widget.onStopTapped(hit);
            }
          },
          onLongPressStart: (details) {
            final coords = _screenToLatLng(details.localPosition);
            if (coords != null) {
              widget.onLongPressLocation(coords.lat, coords.lng);
            }
          },
          child: CustomPaint(
            size: _lastSize,
            painter: _GlobePainter(
              atlas: widget.atlas,
              stops: widget.stops,
              centerLat: _lat,
              centerLng: _lng,
              zoom: _zoom,
              routeColor: widget.routeColor,
            ),
          ),
        );
      },
    );
  }
}

class _ProjectedPoint {
  const _ProjectedPoint(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

_ProjectedPoint _projectPoint(
  double latDeg,
  double lngDeg,
  double centerLatDeg,
  double centerLngDeg,
) {
  final phi = latDeg * math.pi / 180;
  final lam = lngDeg * math.pi / 180;
  final phi0 = centerLatDeg * math.pi / 180;
  final lam0 = centerLngDeg * math.pi / 180;
  final dLam = lam - lam0;
  final cosPhi = math.cos(phi);
  final sinPhi = math.sin(phi);
  final cosPhi0 = math.cos(phi0);
  final sinPhi0 = math.sin(phi0);
  final cosDLam = math.cos(dLam);

  final x = cosPhi * math.sin(dLam);
  final y = cosPhi0 * sinPhi - sinPhi0 * cosPhi * cosDLam;
  final z = sinPhi0 * sinPhi + cosPhi0 * cosPhi * cosDLam;
  return _ProjectedPoint(x, y, z);
}

class _GlobePainter extends CustomPainter {
  _GlobePainter({
    required this.atlas,
    required this.stops,
    required this.centerLat,
    required this.centerLng,
    required this.zoom,
    required this.routeColor,
  });

  final WorldAtlasData atlas;
  final List<ItineraryStop> stops;
  final double centerLat;
  final double centerLng;
  final double zoom;
  final Color routeColor;

  static final List<_Star> _stars = _generateStars(120);

  static const Map<String, Color> _continentColors = {
    'North America': Color(0xFF4F8A6B),
    'South America': Color(0xFF3E8E63),
    'Europe': Color(0xFF6B9B78),
    'Africa': Color(0xFFB39C6D),
    'Asia': Color(0xFF7D9A72),
    'Oceania': Color(0xFF9C8D64),
    'Antarctica': Color(0xFFD7E5F0),
  };

  static const List<({String name, double lat, double lng})> _continentLabels =
      [
        (name: 'NORTH AMERICA', lat: 46, lng: -102),
        (name: 'SOUTH AMERICA', lat: -16, lng: -59),
        (name: 'EUROPE', lat: 51, lng: 14),
        (name: 'AFRICA', lat: 5, lng: 20),
        (name: 'ASIA', lat: 42, lng: 88),
        (name: 'OCEANIA', lat: -24, lng: 136),
        (name: 'ANTARCTICA', lat: -80, lng: 15),
      ];

  static List<_Star> _generateStars(int count) {
    final rng = math.Random(42);
    return List.generate(
      count,
      (_) => _Star(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        radius: 0.5 + rng.nextDouble() * 1.4,
        alpha: 0.25 + rng.nextDouble() * 0.65,
      ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = math.min(size.width, size.height) * 0.41 * zoom;
    final center = Offset(cx, cy);

    // 1. Deep space backdrop
    final bgRect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.2, -0.35),
        radius: 1.15,
        colors: [
          Color(0xFF0A1D37),
          Color(0xFF040B16),
          Color(0xFF02060C),
        ],
      ).createShader(bgRect);
    canvas.drawRect(bgRect, bgPaint);

    // 2. Deterministic starfield
    final starPaint = Paint();
    for (final star in _stars) {
      starPaint.color = Colors.white.withValues(alpha: star.alpha);
      canvas.drawCircle(
        Offset(star.x * size.width, star.y * size.height),
        star.radius,
        starPaint,
      );
    }

    // 3. Atmospheric glow halo
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF38BDF8).withValues(alpha: 0.38),
          const Color(0xFF0EA5E9).withValues(alpha: 0.14),
          Colors.transparent,
        ],
        stops: const [0.76, 0.90, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.24));
    canvas.drawCircle(center, radius * 1.24, haloPaint);

    // 4. Clip to globe disc
    final globePath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.save();
    canvas.clipPath(globePath);

    // 5. Shaded ocean sphere
    final oceanPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 1.15,
        colors: const [
          Color(0xFF1D6FA3),
          Color(0xFF0F4C7A),
          Color(0xFF0A2E52),
          Color(0xFF051A33),
        ],
        stops: const [0.0, 0.45, 0.78, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, oceanPaint);

    // 6. Subtle latitude / longitude graticule
    _drawGraticule(canvas, center, radius);

    // 7. Continents & countries (horizon-clipped for zero artifacts)
    _drawContinents(canvas, center, radius);

    // 8. Great-circle route arcs connecting trip stops
    _drawRouteArcs(canvas, center, radius);

    // 9. Spherical sunlight shading & subtle rim darkening
    final shadePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.38, -0.42),
        radius: 1.05,
        colors: [
          Colors.white.withValues(alpha: 0.12),
          Colors.transparent,
          Colors.black.withValues(alpha: 0.34),
        ],
        stops: const [0.0, 0.56, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, shadePaint);

    canvas.restore();

    // 10. Crisp atmospheric inner rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.45);
    canvas.drawCircle(center, radius, rimPaint);

    // 11. Labels on visible hemisphere
    _drawLabels(canvas, center, radius);

    // 12. Itinerary stop pins on visible hemisphere
    _drawStopMarkers(canvas, center, radius);
  }

  void _drawGraticule(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.white.withValues(alpha: 0.11);

    for (var lat = -60.0; lat <= 60.0; lat += 30.0) {
      final path = Path();
      bool penDown = false;
      for (var lng = -180.0; lng <= 180.0; lng += 5.0) {
        final p = _projectPoint(lat, lng, centerLat, centerLng);
        if (p.z >= 0) {
          final sx = center.dx + radius * p.x;
          final sy = center.dy - radius * p.y;
          if (!penDown) {
            path.moveTo(sx, sy);
            penDown = true;
          } else {
            path.lineTo(sx, sy);
          }
        } else {
          penDown = false;
        }
      }
      canvas.drawPath(path, paint);
    }

    for (var lng = -180.0; lng < 180.0; lng += 30.0) {
      final path = Path();
      bool penDown = false;
      for (var lat = -85.0; lat <= 85.0; lat += 5.0) {
        final p = _projectPoint(lat, lng, centerLat, centerLng);
        if (p.z >= 0) {
          final sx = center.dx + radius * p.x;
          final sy = center.dy - radius * p.y;
          if (!penDown) {
            path.moveTo(sx, sy);
            penDown = true;
          } else {
            path.lineTo(sx, sy);
          }
        } else {
          penDown = false;
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  void _drawContinents(Canvas canvas, Offset center, double radius) {
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (zoom > 1.8 ? 0.9 : 0.6)
      ..color = Colors.white.withValues(alpha: 0.28);

    final fillPaint = Paint()..style = PaintingStyle.fill;

    for (final ring in atlas.countryRings) {
      final pts = ring.points;
      if (pts.length < 3) continue;

      final projected = <_ProjectedPoint>[];
      var anyVisible = false;
      for (final gp in pts) {
        final p = _projectPoint(gp.lat, gp.lon, centerLat, centerLng);
        if (p.z >= 0) anyVisible = true;
        projected.add(p);
      }
      if (!anyVisible) continue;

      // Project back-hemisphere vertices radially onto the horizon rim
      // so visible continents clip smoothly along Earth's curved limb.
      final path = Path();
      for (var i = 0; i < projected.length; i++) {
        final cur = projected[i];
        double px = cur.x;
        double py = cur.y;
        if (cur.z < 0) {
          final len = math.sqrt(px * px + py * py);
          if (len > 1e-6) {
            px /= len;
            py /= len;
          } else {
            px = 1;
            py = 0;
          }
        }
        final sx = center.dx + radius * px;
        final sy = center.dy - radius * py;
        if (i == 0) {
          path.moveTo(sx, sy);
        } else {
          path.lineTo(sx, sy);
        }
      }
      path.close();

      fillPaint.color = _continentColors[ring.continent] ?? const Color(0xFF6B9B78);
      canvas.drawPath(path, fillPaint);

      // Draw only front-facing border edges to avoid rim stroke artifacts.
      final borderPath = Path();
      var penDown = false;
      for (var i = 0; i < projected.length; i++) {
        final cur = projected[i];
        if (cur.z >= 0) {
          final sx = center.dx + radius * cur.x;
          final sy = center.dy - radius * cur.y;
          if (!penDown) {
            borderPath.moveTo(sx, sy);
            penDown = true;
          } else {
            borderPath.lineTo(sx, sy);
          }
        } else {
          penDown = false;
        }
      }
      canvas.drawPath(borderPath, borderPaint);
    }
  }

  void _drawRouteArcs(Canvas canvas, Offset center, double radius) {
    if (stops.length < 2) return;
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..color = routeColor.withValues(alpha: 0.35);

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = routeColor;

    for (var i = 0; i < stops.length - 1; i++) {
      final a = stops[i];
      final b = stops[i + 1];
      final path = Path();
      bool penDown = false;
      const steps = 40;
      for (var s = 0; s <= steps; s++) {
        final t = s / steps;
        final coord = _slerpLatLng(
          a.latitude,
          a.longitude,
          b.latitude,
          b.longitude,
          t,
        );
        final p = _projectPoint(coord.lat, coord.lng, centerLat, centerLng);
        if (p.z >= 0) {
          // Subtle altitude lift along mid-flight great-circle arc.
          final lift = 1.0 + math.sin(t * math.pi) * 0.035;
          final sx = center.dx + radius * p.x * lift;
          final sy = center.dy - radius * p.y * lift;
          if (!penDown) {
            path.moveTo(sx, sy);
            penDown = true;
          } else {
            path.lineTo(sx, sy);
          }
        } else {
          penDown = false;
        }
      }
      canvas.drawPath(path, glowPaint);
      canvas.drawPath(path, linePaint);
    }
  }

  void _drawLabels(Canvas canvas, Offset center, double radius) {
    // Always show continents at low/medium zoom.
    if (zoom < 2.2) {
      for (final c in _continentLabels) {
        final p = _projectPoint(c.lat, c.lng, centerLat, centerLng);
        if (p.z < 0.22) continue;
        final pos = Offset(center.dx + radius * p.x, center.dy - radius * p.y);
        final alpha = ((p.z - 0.15) / 0.85).clamp(0.0, 1.0);
        _paintText(
          canvas,
          c.name,
          pos,
          TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.92 * alpha),
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.75 * alpha),
                blurRadius: 4,
              ),
            ],
          ),
        );
      }
    }

    // Show major country names when zoomed in.
    if (zoom >= 1.6) {
      for (final label in atlas.countryLabels) {
        if (zoom < 2.4 && label.population < 25000000) continue;
        final p = _projectPoint(label.lat, label.lon, centerLat, centerLng);
        if (p.z < 0.30) continue;
        final pos = Offset(center.dx + radius * p.x, center.dy - radius * p.y);
        if ((pos - center).distance > radius * 0.92) continue;
        _paintText(
          canvas,
          label.name,
          pos,
          TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.88),
            shadows: const [Shadow(color: Colors.black87, blurRadius: 3)],
          ),
        );
      }
    }
  }

  void _drawStopMarkers(Canvas canvas, Offset center, double radius) {
    for (var i = 0; i < stops.length; i++) {
      final stop = stops[i];
      final p = _projectPoint(stop.latitude, stop.longitude, centerLat, centerLng);
      if (p.z < 0.02) continue;
      final pos = Offset(center.dx + radius * p.x, center.dy - radius * p.y);

      // Glow ring
      canvas.drawCircle(
        pos,
        14,
        Paint()..color = stop.category.color.withValues(alpha: 0.28),
      );
      // Outer white stroke
      canvas.drawCircle(pos, 9.5, Paint()..color = Colors.white);
      // Category colored core
      canvas.drawCircle(pos, 7.5, Paint()..color = stop.category.color);
      // Index label
      _paintText(
        canvas,
        '${i + 1}',
        pos,
        const TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      );
    }
  }

  void _paintText(Canvas canvas, String text, Offset center, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  ({double lat, double lng}) _slerpLatLng(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
    double t,
  ) {
    final p1 = _toVec3(lat1, lng1);
    final p2 = _toVec3(lat2, lng2);
    final dot = (p1.x * p2.x + p1.y * p2.y + p1.z * p2.z).clamp(-1.0, 1.0);
    final omega = math.acos(dot);
    if (omega < 1e-5) {
      return (lat: lat1 + (lat2 - lat1) * t, lng: lng1 + (lng2 - lng1) * t);
    }
    final sinOmega = math.sin(omega);
    final w1 = math.sin((1 - t) * omega) / sinOmega;
    final w2 = math.sin(t * omega) / sinOmega;
    final x = w1 * p1.x + w2 * p2.x;
    final y = w1 * p1.y + w2 * p2.y;
    final z = w1 * p1.z + w2 * p2.z;
    final lat = math.atan2(z, math.sqrt(x * x + y * y)) * 180 / math.pi;
    final lng = math.atan2(y, x) * 180 / math.pi;
    return (lat: lat, lng: lng);
  }

  ({double x, double y, double z}) _toVec3(double latDeg, double lngDeg) {
    final phi = latDeg * math.pi / 180;
    final lam = lngDeg * math.pi / 180;
    return (
      x: math.cos(phi) * math.cos(lam),
      y: math.cos(phi) * math.sin(lam),
      z: math.sin(phi),
    );
  }

  @override
  bool shouldRepaint(covariant _GlobePainter oldDelegate) {
    return oldDelegate.centerLat != centerLat ||
        oldDelegate.centerLng != centerLng ||
        oldDelegate.zoom != zoom ||
        oldDelegate.atlas != atlas ||
        oldDelegate.stops != stops ||
        oldDelegate.routeColor != routeColor;
  }
}

class _Star {
  const _Star({
    required this.x,
    required this.y,
    required this.radius,
    required this.alpha,
  });

  final double x;
  final double y;
  final double radius;
  final double alpha;
}
