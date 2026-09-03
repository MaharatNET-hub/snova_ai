import 'package:flutter/material.dart';

/// Port of `src/lib/vehicle.tsx`.
enum VehicleType { bike, car, van, tow, coldMedium, carwash }

/// The DB stores `cold_medium` with an underscore; Dart uses camelCase.
extension VehicleTypeX on VehicleType {
  String get dbValue => this == VehicleType.coldMedium ? 'cold_medium' : name;

  String get labelKey => switch (this) {
        VehicleType.bike => 'vehicleBike',
        VehicleType.car => 'vehicleCar',
        VehicleType.van => 'vehicleVan',
        VehicleType.tow => 'vehicleTow',
        VehicleType.coldMedium => 'vehicleColdMedium',
        VehicleType.carwash => 'vehicleCarwash',
      };

  String get image => switch (this) {
        VehicleType.bike => 'assets/images/size-scooter.png',
        VehicleType.car => 'assets/images/size-car.png',
        VehicleType.van => 'assets/images/size-van.png',
        VehicleType.tow => 'assets/images/vehicle-tow.png',
        VehicleType.coldMedium => 'assets/images/vehicle-cold-medium.png',
        VehicleType.carwash => 'assets/images/vehicle-carwash.png',
      };

  /// A Material stand-in used where the raster art is too heavy (chips, lists).
  IconData get icon => switch (this) {
        VehicleType.bike => Icons.two_wheeler,
        VehicleType.car => Icons.directions_car,
        VehicleType.van => Icons.airport_shuttle,
        VehicleType.tow => Icons.car_repair,
        VehicleType.coldMedium => Icons.ac_unit,
        VehicleType.carwash => Icons.local_car_wash,
      };

  /// `VEHICLE_GRADIENT` — the shared colour language for markers and chips.
  VehicleGradient get gradient => switch (this) {
        VehicleType.bike => const VehicleGradient(Color(0xFF10B981), Color(0xFF059669)),
        VehicleType.car => const VehicleGradient(Color(0xFF3B82F6), Color(0xFF1D4ED8)),
        VehicleType.van => const VehicleGradient(Color(0xFFF97316), Color(0xFFC2410C)),
        VehicleType.tow => const VehicleGradient(Color(0xFFEF4444), Color(0xFFB91C1C)),
        VehicleType.coldMedium => const VehicleGradient(Color(0xFF38BDF8), Color(0xFF0284C7)),
        VehicleType.carwash => const VehicleGradient(Color(0xFF22D3EE), Color(0xFF0891B2)),
      };
}

class VehicleGradient {
  final Color from;
  final Color to;
  const VehicleGradient(this.from, this.to);

  LinearGradient get linear => LinearGradient(
        colors: [from, to],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// `vehicleGlowShadow` — a soft coloured lift under the element.
  List<BoxShadow> get glow => [
        BoxShadow(color: from.withValues(alpha: 0.45), blurRadius: 22, offset: const Offset(0, 8), spreadRadius: -8),
      ];
}

const List<VehicleType> kVehicleTypes = VehicleType.values;

/// `normalizeVehicleType` — anything unrecognised falls back to `bike`.
VehicleType vehicleTypeFrom(Object? raw) {
  final v = raw?.toString();
  if (v == null) return VehicleType.bike;
  if (v == 'cold_medium' || v == 'coldMedium') return VehicleType.coldMedium;
  for (final t in VehicleType.values) {
    if (t.name == v) return t;
  }
  return VehicleType.bike;
}
