import 'dart:math' as math;

import '../models/enums.dart';
import '../models/models.dart';
import '../models/settings.dart';

/// Port of `src/lib/stops.ts` — multi-stop delivery helpers.
class Stop {
  final String address;
  final double lat;
  final double lng;
  final String? recipientName;
  final String? recipientPhone;
  final String? details;
  final List<String> photos;

  const Stop({
    required this.address,
    required this.lat,
    required this.lng,
    this.recipientName,
    this.recipientPhone,
    this.details,
    this.photos = const [],
  });

  /// `stopKey` — 5-decimal identity so a stop survives a round trip.
  String get key => '${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}';
}

/// `stopsHaversineKm`
double haversineKm(double aLat, double aLng, double bLat, double bLng) {
  const r = 6371.0;
  double toRad(double v) => v * math.pi / 180;
  final dLat = toRad(bLat - aLat);
  final dLng = toRad(bLng - aLng);
  final s = math.pow(math.sin(dLat / 2), 2) +
      math.cos(toRad(aLat)) * math.cos(toRad(bLat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(s.toDouble()));
}

/// `stopSurcharge` — a handling fee per additional drop-off point.
double stopSurcharge(int count, PlatformSettings s) =>
    (math.max(0, count) * (s.baseFare / 2).ceil()).toDouble();

/// `calcMultiStopFare`
double calcMultiStopFare({
  required double distanceKm,
  required PackageSize size,
  required PlatformSettings settings,
  int extraStopCount = 0,
}) {
  if (distanceKm == 0) return 0;
  return calcFare(distanceKm: distanceKm, size: size, settings: settings) +
      stopSurcharge(extraStopCount, settings);
}

/// `orderStops` — every drop-off in sequence: the primary one, then extras.
List<Stop> orderStops(Order o) {
  final list = <Stop>[];
  if (o.dropoffLat != null && o.dropoffLng != null) {
    list.add(Stop(
      address: o.dropoff,
      lat: o.dropoffLat!,
      lng: o.dropoffLng!,
      recipientName: o.recipientName.isEmpty ? null : o.recipientName,
      recipientPhone: o.recipientPhone.isEmpty ? null : o.recipientPhone,
      details: o.packageDetails.isEmpty ? null : o.packageDetails,
      photos: o.customerPhotos,
    ));
  }
  list.addAll(o.extraStops.map((e) => Stop(address: e.address, lat: e.lat, lng: e.lng)));
  return list;
}

class PlannedStop {
  final Stop stop;
  final String letter;
  final double? km;
  final bool done;
  const PlannedStop({required this.stop, required this.letter, this.km, required this.done});

  String get key => stop.key;
}

/// Nearest-neighbour chain: walk from `from`, always hopping to the closest
/// remaining stop, so the order follows a real route rather than raw distance.
List<({Stop stop, double? km})> _chainNearest(List<Stop> items, ({double lat, double lng})? from) {
  if (from == null) return items.map((s) => (stop: s, km: null)).toList();
  final remaining = [...items];
  final out = <({Stop stop, double? km})>[];
  var cursor = from;
  while (remaining.isNotEmpty) {
    var bestIdx = 0;
    var bestKm = haversineKm(cursor.lat, cursor.lng, remaining[0].lat, remaining[0].lng);
    for (var i = 1; i < remaining.length; i++) {
      final km = haversineKm(cursor.lat, cursor.lng, remaining[i].lat, remaining[i].lng);
      if (km < bestKm) {
        bestKm = km;
        bestIdx = i;
      }
    }
    final picked = remaining.removeAt(bestIdx);
    out.add((stop: picked, km: (bestKm * 10).round() / 10));
    cursor = (lat: picked.lat, lng: picked.lng);
  }
  return out;
}

/// `stopPlan` — pending stops chained nearest-first and lettered B, C, D…
/// (pickup is always A), with completed stops listed after them.
List<PlannedStop> stopPlan(
  Order order, {
  ({double lat, double lng})? driverPos,
  Set<String> done = const {},
}) {
  final all = orderStops(order);
  final pending = all.where((s) => !done.contains(s.key)).toList();
  final finished = all.where((s) => done.contains(s.key)).toList();

  final lettered = <PlannedStop>[];
  final chained = _chainNearest(pending, driverPos);
  for (var i = 0; i < chained.length; i++) {
    lettered.add(PlannedStop(
      stop: chained[i].stop,
      km: chained[i].km,
      letter: String.fromCharCode(66 + i),
      done: false,
    ));
  }

  return [
    ...lettered,
    ...finished.map((s) => PlannedStop(stop: s, letter: '✓', done: true)),
  ];
}

/// `sequencedStops` — the same chain but lettered from A, for previews.
List<PlannedStop> sequencedStops(Order order, {({double lat, double lng})? driverPos}) {
  final chained = _chainNearest(orderStops(order), driverPos);
  return [
    for (var i = 0; i < chained.length; i++)
      PlannedStop(
        stop: chained[i].stop,
        km: chained[i].km,
        letter: String.fromCharCode(65 + i),
        done: false,
      ),
  ];
}

/// `orderedStopPhotos` — every stop photo flattened in route order.
List<({String path, String letter, String address, int index})> orderedStopPhotos(
  Order order, {
  ({double lat, double lng})? driverPos,
}) {
  final plan = stopPlan(order, driverPos: driverPos);
  final out = <({String path, String letter, String address, int index})>[];
  for (final item in plan) {
    for (var i = 0; i < item.stop.photos.length; i++) {
      out.add((
        path: item.stop.photos[i],
        letter: item.letter,
        address: item.stop.address,
        index: i + 1,
      ));
    }
  }
  return out;
}
