import 'enums.dart';
import 'vehicle.dart';

/// `VehiclePricing` — fields controlled independently per vehicle type.
class VehiclePricing {
  final double baseFare;
  final double perKm;
  final double minFare;
  final double dayFare;

  const VehiclePricing({
    required this.baseFare,
    required this.perKm,
    required this.minFare,
    required this.dayFare,
  });

  factory VehiclePricing.fromJson(Map<String, dynamic> j, VehiclePricing d) => VehiclePricing(
        baseFare: _num(j['base_fare'], d.baseFare),
        perKm: _num(j['per_km'], d.perKm),
        minFare: _num(j['min_fare'], d.minFare),
        dayFare: _num(j['day_fare'], d.dayFare),
      );

  Map<String, dynamic> toJson() =>
      {'base_fare': baseFare, 'per_km': perKm, 'min_fare': minFare, 'day_fare': dayFare};

  VehiclePricing copyWith({double? baseFare, double? perKm, double? minFare, double? dayFare}) =>
      VehiclePricing(
        baseFare: baseFare ?? this.baseFare,
        perKm: perKm ?? this.perKm,
        minFare: minFare ?? this.minFare,
        dayFare: dayFare ?? this.dayFare,
      );
}

double _num(Object? v, double fallback) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}

/// `DEFAULT_VEHICLE_PRICING`
const Map<VehicleType, VehiclePricing> kDefaultVehiclePricing = {
  VehicleType.bike: VehiclePricing(baseFare: 10, perKm: 2, minFare: 12, dayFare: 10),
  VehicleType.car: VehiclePricing(baseFare: 14, perKm: 2.5, minFare: 18, dayFare: 30),
  VehicleType.van: VehiclePricing(baseFare: 20, perKm: 3.5, minFare: 30, dayFare: 40),
  VehicleType.tow: VehiclePricing(baseFare: 60, perKm: 5, minFare: 90, dayFare: 40),
  VehicleType.coldMedium: VehiclePricing(baseFare: 25, perKm: 4, minFare: 40, dayFare: 40),
  VehicleType.carwash: VehiclePricing(baseFare: 0, perKm: 0, minFare: 0, dayFare: 0),
};

/// A car wash service option with an admin-managed price.
class CarWashService {
  final String name;
  final double price;
  const CarWashService(this.name, this.price);

  factory CarWashService.fromJson(Map<String, dynamic> j) =>
      CarWashService(j['name']?.toString().trim() ?? '', _num(j['price'], 0));

  Map<String, dynamic> toJson() => {'name': name, 'price': price};
}

const List<String> kDefaultPackageTypes = [
  'ملابس', 'ورود', 'صيدلية', 'مستندات', 'هدية', 'طعام', 'إلكترونيات',
];

const List<String> kDefaultCarWashTypes = [
  'غسيل خارجي', 'غسيل من الداخل', 'الداخل والخارج', 'بوليش', 'تلميع وتشميع', 'تنظيف المحرك',
];

const List<CarWashService> kDefaultCarWashServices = [
  CarWashService('غسيل خارجي', 40),
  CarWashService('غسيل من الداخل', 50),
  CarWashService('الداخل والخارج', 80),
  CarWashService('بوليش', 150),
  CarWashService('تلميع وتشميع', 120),
  CarWashService('تنظيف المحرك', 60),
];

/// `PlatformSettings` — the single admin-managed configuration row (id = 1).
class PlatformSettings {
  final double driverShare;
  final double baseFare;
  final double perKm;
  final String currency;
  final double concurrentBonus;
  final String? termsPdfUrl;
  final String? tutorialVideoUrl;
  final String? tutorialVideoUrlAr;
  final String? tutorialVideoUrlEn;
  final String? tutorialVideoUrlUr;
  final double normalDiscount;
  final double bikeMaxKm;
  final List<String> packageTypes;
  final List<String> carwashTypes;
  final List<CarWashService> carwashServices;
  final Map<VehicleType, VehiclePricing> vehiclePricing;
  final int maxActiveOrders;
  final int pickupDeadlineMinutes;
  final double deliveryMinutesPerKm;
  final int speedRewardPoints;
  final bool speedChallengeEnabled;

  const PlatformSettings({
    required this.driverShare,
    required this.baseFare,
    required this.perKm,
    required this.currency,
    required this.concurrentBonus,
    this.termsPdfUrl,
    this.tutorialVideoUrl,
    this.tutorialVideoUrlAr,
    this.tutorialVideoUrlEn,
    this.tutorialVideoUrlUr,
    required this.normalDiscount,
    required this.bikeMaxKm,
    required this.packageTypes,
    required this.carwashTypes,
    required this.carwashServices,
    required this.vehiclePricing,
    required this.maxActiveOrders,
    required this.pickupDeadlineMinutes,
    required this.deliveryMinutesPerKm,
    required this.speedRewardPoints,
    required this.speedChallengeEnabled,
  });

  /// `DEFAULT_SETTINGS`
  static const PlatformSettings defaults = PlatformSettings(
    driverShare: 0.8,
    baseFare: 10,
    perKm: 2,
    currency: 'AED',
    concurrentBonus: 0.1,
    normalDiscount: 0.15,
    bikeMaxKm: 40,
    packageTypes: kDefaultPackageTypes,
    carwashTypes: kDefaultCarWashTypes,
    carwashServices: kDefaultCarWashServices,
    vehiclePricing: kDefaultVehiclePricing,
    maxActiveOrders: 2,
    pickupDeadlineMinutes: 30,
    deliveryMinutesPerKm: 1,
    speedRewardPoints: 10,
    speedChallengeEnabled: true,
  );

  factory PlatformSettings.fromJson(Map<String, dynamic> j) {
    const d = PlatformSettings.defaults;

    final pkg = _list(j['package_types']);
    final wash = _list(j['carwash_types']);
    final services = j['carwash_services'] is List
        ? (j['carwash_services'] as List)
            .whereType<Map>()
            .map((e) => CarWashService.fromJson(Map<String, dynamic>.from(e)))
            .where((s) => s.name.isNotEmpty)
            .toList()
        : <CarWashService>[];

    return PlatformSettings(
      driverShare: _num(j['driver_share'], d.driverShare),
      baseFare: _num(j['base_fare'], d.baseFare),
      perKm: _num(j['per_km'], d.perKm),
      currency: j['currency']?.toString() ?? d.currency,
      concurrentBonus: _num(j['concurrent_bonus'], d.concurrentBonus),
      termsPdfUrl: j['terms_pdf_url']?.toString(),
      tutorialVideoUrl: j['tutorial_video_url']?.toString(),
      tutorialVideoUrlAr: j['tutorial_video_url_ar']?.toString(),
      tutorialVideoUrlEn: j['tutorial_video_url_en']?.toString(),
      tutorialVideoUrlUr: j['tutorial_video_url_ur']?.toString(),
      normalDiscount: _num(j['normal_discount'], d.normalDiscount),
      bikeMaxKm: _num(j['bike_max_km'], d.bikeMaxKm),
      packageTypes: pkg.isEmpty ? kDefaultPackageTypes : pkg,
      carwashTypes: wash.isEmpty ? kDefaultCarWashTypes : wash,
      carwashServices: services.isEmpty ? kDefaultCarWashServices : services,
      vehiclePricing: parseVehiclePricing(j['vehicle_pricing']),
      maxActiveOrders: _num(j['max_active_orders'], 2).round().clamp(1, 99),
      pickupDeadlineMinutes: _num(j['pickup_deadline_minutes'], 30).round().clamp(1, 999),
      deliveryMinutesPerKm: _num(j['delivery_minutes_per_km'], 1).clamp(0.1, 999),
      speedRewardPoints: _num(j['speed_reward_points'], 10).round().clamp(0, 9999),
      speedChallengeEnabled: j['speed_challenge_enabled'] != false,
    );
  }

  static List<String> _list(Object? v) =>
      v is List ? v.map((e) => e.toString()).toList() : const [];

  /// `parseVehiclePricing` — normalises the jsonb blob into typed rows,
  /// filling every vehicle from the defaults so lookups never miss.
  static Map<VehicleType, VehiclePricing> parseVehiclePricing(Object? raw) {
    final src = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final out = <VehicleType, VehiclePricing>{};
    for (final v in VehicleType.values) {
      final d = kDefaultVehiclePricing[v]!;
      final o = src[v.dbValue];
      out[v] = o is Map ? VehiclePricing.fromJson(Map<String, dynamic>.from(o), d) : d;
    }
    return out;
  }

  VehiclePricing pricingFor(VehicleType v) =>
      vehiclePricing[v] ?? kDefaultVehiclePricing[v] ?? kDefaultVehiclePricing[VehicleType.bike]!;

  /// The tutorial video for a language, falling back to the legacy single field.
  String? tutorialFor(String langCode) {
    final byLang = switch (langCode) {
      'ar' => tutorialVideoUrlAr,
      'ur' => tutorialVideoUrlUr,
      _ => tutorialVideoUrlEn,
    };
    final v = (byLang != null && byLang.isNotEmpty) ? byLang : tutorialVideoUrl;
    return (v == null || v.isEmpty) ? null : v;
  }
}

/// `calcFare` — the exact pricing rules from store.ts.
double calcFare({
  required double distanceKm,
  required PackageSize size,
  PlatformSettings settings = PlatformSettings.defaults,
  DeliveryPriority priority = DeliveryPriority.urgent,
  VehicleType? vehicle,
}) {
  final m = switch (size) {
    PackageSize.small => 1.0,
    PackageSize.medium => 1.15,
    PackageSize.large => 1.35,
    PackageSize.tow => 1.9,
  };

  final vp = vehicle == null ? null : settings.pricingFor(vehicle);

  // "Within 24 hours" is a flat, admin-managed price per vehicle type.
  if (priority == DeliveryPriority.day) {
    final flat = vp?.dayFare ?? kDefaultVehiclePricing[VehicleType.bike]!.dayFare;
    return flat.roundToDouble();
  }

  final baseFare = vp?.baseFare ?? settings.baseFare;
  final perKm = vp?.perKm ?? settings.perKm;

  // Per-vehicle pricing already reflects capacity, so skip the size multiplier.
  final base = vp != null ? baseFare + distanceKm * perKm : (baseFare + distanceKm * perKm) * m;

  final discount =
      priority == DeliveryPriority.normal ? settings.normalDiscount.clamp(0.0, 0.9) : 0.0;
  final fare = (base * (1 - discount)).roundToDouble();

  return vp != null ? (fare > vp.minFare.roundToDouble() ? fare : vp.minFare.roundToDouble()) : fare;
}

/// `driverEarnings` — the captain's cut after the concurrent-order penalty.
double driverEarnings(double fare, PlatformSettings s, {bool bonusApplied = false}) {
  final share = (s.driverShare - (bonusApplied ? s.concurrentBonus : 0)).clamp(0.0, 1.0);
  return (fare * share).roundToDouble();
}

/// `simulatedDistance` — deterministic stand-in when no route is available.
double simulatedDistance(String a, String b) {
  final sum = '$a|$b'.codeUnits.fold<int>(0, (n, c) => n + c);
  return (((sum % 220) / 10 + 3) * 10).round() / 10;
}

/// `stringToLatLng` — FNV-1a hash mapped into the Cairo area, used so demo
/// addresses always land somewhere plausible on the map.
({double lat, double lng}) stringToLatLng(String s) {
  var h = 2166136261;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  final a = (h % 10000) / 10000;
  final b = ((h >> 8) % 10000) / 10000;
  return (lat: 30.0 + a * 0.15, lng: 31.2 + b * 0.2);
}
