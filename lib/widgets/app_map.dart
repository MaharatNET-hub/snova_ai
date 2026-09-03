import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../core/theme.dart';
import '../models/vehicle.dart';

/// A pin the map should draw.
class MapPin {
  final double lat;
  final double lng;
  final Color color;
  final IconData icon;
  final String? label;
  final VehicleType? vehicle;
  final VoidCallback? onTap;

  const MapPin({
    required this.lat,
    required this.lng,
    this.color = AppColors.primary,
    this.icon = Icons.place,
    this.label,
    this.vehicle,
    this.onTap,
  });
}

/// Port of `GoogleLiveMap` / `SwiftMap` onto an open tile source. Google Maps
/// needs a billed browser key; OSM tiles keep the port runnable anywhere, and
/// the marker/route language is preserved.
class AppMap extends StatefulWidget {
  final List<MapPin> pins;
  final List<({double lat, double lng})> route;
  final double height;
  final ({double lat, double lng})? center;
  final double zoom;
  final void Function(double lat, double lng)? onLongPress;
  final bool interactive;

  const AppMap({
    super.key,
    this.pins = const [],
    this.route = const [],
    this.height = 260,
    this.center,
    this.zoom = 12,
    this.onLongPress,
    this.interactive = true,
  });

  @override
  State<AppMap> createState() => _AppMapState();
}

class _AppMapState extends State<AppMap> {
  final MapController _controller = MapController();
  bool _tilesFailed = false;

  LatLng get _center {
    if (widget.center != null) return LatLng(widget.center!.lat, widget.center!.lng);
    if (widget.pins.isNotEmpty) {
      final lat = widget.pins.map((p) => p.lat).reduce((a, b) => a + b) / widget.pins.length;
      final lng = widget.pins.map((p) => p.lng).reduce((a, b) => a + b) / widget.pins.length;
      return LatLng(lat, lng);
    }
    // Cairo — the same fallback area `stringToLatLng` maps demo addresses into.
    return const LatLng(30.05, 31.28);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kRadius),
        child: Stack(
          children: [
            if (_tilesFailed)
              Positioned.fill(child: _FallbackGrid(pins: widget.pins, route: widget.route))
            else
              FlutterMap(
                mapController: _controller,
                options: MapOptions(
                  initialCenter: _center,
                  initialZoom: widget.zoom,
                  interactionOptions: InteractionOptions(
                    flags: widget.interactive ? InteractiveFlag.all : InteractiveFlag.none,
                  ),
                  onLongPress: widget.onLongPress == null
                      ? null
                      : (_, p) => widget.onLongPress!(p.latitude, p.longitude),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.snova.snova_ai',
                    errorTileCallback: (_, __, ___) {
                      // One failure means the whole source is unreachable —
                      // switch to the painted fallback rather than show grey.
                      if (!_tilesFailed && mounted) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) setState(() => _tilesFailed = true);
                        });
                      }
                    },
                  ),
                  if (widget.route.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: widget.route.map((p) => LatLng(p.lat, p.lng)).toList(),
                          strokeWidth: 4,
                          color: AppColors.primary.withValues(alpha: 0.8),
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      for (final p in widget.pins)
                        Marker(
                          point: LatLng(p.lat, p.lng),
                          width: 74,
                          height: 62,
                          alignment: Alignment.topCenter,
                          child: _PinWidget(pin: p),
                        ),
                    ],
                  ),
                ],
              ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                color: Colors.white70,
                child: const Text(
                  '© OpenStreetMap',
                  style: TextStyle(fontSize: 8, color: AppColors.slate600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinWidget extends StatelessWidget {
  final MapPin pin;
  const _PinWidget({required this.pin});

  @override
  Widget build(BuildContext context) {
    final gradient = pin.vehicle?.gradient;
    return GestureDetector(
      onTap: pin.onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: gradient == null ? pin.color : null,
              gradient: gradient?.linear,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: (gradient?.from ?? pin.color).withValues(alpha: 0.45),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(pin.vehicle?.icon ?? pin.icon, size: 16, color: Colors.white),
          ),
          if (pin.label != null)
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                boxShadow: kShadowSoft,
              ),
              child: Text(
                pin.label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}

/// Painted stand-in used when tiles cannot be fetched (offline, blocked host).
/// It keeps relative positions so the pins still tell the right story.
class _FallbackGrid extends StatelessWidget {
  final List<MapPin> pins;
  final List<({double lat, double lng})> route;
  const _FallbackGrid({required this.pins, required this.route});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GridPainter(pins: pins, route: route),
      child: const SizedBox.expand(),
    );
  }
}

class _GridPainter extends CustomPainter {
  final List<MapPin> pins;
  final List<({double lat, double lng})> route;
  _GridPainter({required this.pins, required this.route});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFEFF3F8));

    final grid = Paint()
      ..color = AppColors.slate200
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 34) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 34) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final points = [
      ...pins.map((p) => (lat: p.lat, lng: p.lng)),
      ...route,
    ];
    if (points.isEmpty) return;

    final lats = points.map((p) => p.lat).toList();
    final lngs = points.map((p) => p.lng).toList();
    final minLat = lats.reduce(math.min), maxLat = lats.reduce(math.max);
    final minLng = lngs.reduce(math.min), maxLng = lngs.reduce(math.max);
    final spanLat = math.max(maxLat - minLat, 0.004);
    final spanLng = math.max(maxLng - minLng, 0.004);

    Offset project(double lat, double lng) => Offset(
          28 + (lng - minLng) / spanLng * (size.width - 56),
          size.height - 28 - (lat - minLat) / spanLat * (size.height - 56),
        );

    if (route.length > 1) {
      final path = Path()..moveTo(project(route[0].lat, route[0].lng).dx, project(route[0].lat, route[0].lng).dy);
      for (final p in route.skip(1)) {
        final o = project(p.lat, p.lng);
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.primary.withValues(alpha: 0.8)
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke,
      );
    }

    for (final p in pins) {
      final o = project(p.lat, p.lng);
      final color = p.vehicle?.gradient.from ?? p.color;
      canvas.drawCircle(o, 9, Paint()..color = Colors.white);
      canvas.drawCircle(o, 7, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.pins != pins || old.route != route;
}
