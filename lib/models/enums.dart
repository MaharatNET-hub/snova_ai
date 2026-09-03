// Enums mirrored from the `public` schema in `src/integrations/supabase/types.ts`.

enum AppRole { customer, driver, admin }

enum DriverStatus { pending, approved, suspended }

enum OrderStatus { pending, accepted, arrivedPickup, pickedUp, inTransit, delivered, canceled }

enum PackageSize { small, medium, large, tow }

enum PayoutStatus { pending, approved, rejected }

/// `STATUS_FLOW` from `src/lib/store.ts` — the happy path a job walks through.
const List<OrderStatus> kStatusFlow = [
  OrderStatus.pending,
  OrderStatus.accepted,
  OrderStatus.arrivedPickup,
  OrderStatus.pickedUp,
  OrderStatus.inTransit,
  OrderStatus.delivered,
];

/// Postgres stores these as text, so parse defensively and never throw.
T _parse<T>(List<T> values, String? raw, T fallback, String Function(T) name) {
  if (raw == null) return fallback;
  for (final v in values) {
    if (name(v) == raw) return v;
  }
  return fallback;
}

AppRole appRoleFrom(String? v) => _parse(AppRole.values, v, AppRole.customer, (e) => e.name);
DriverStatus driverStatusFrom(String? v) =>
    _parse(DriverStatus.values, v, DriverStatus.pending, (e) => e.name);
OrderStatus orderStatusFrom(String? v) =>
    _parse(OrderStatus.values, v, OrderStatus.pending, (e) => e.name);
PackageSize packageSizeFrom(String? v) =>
    _parse(PackageSize.values, v, PackageSize.small, (e) => e.name);
PayoutStatus payoutStatusFrom(String? v) =>
    _parse(PayoutStatus.values, v, PayoutStatus.pending, (e) => e.name);

/// `DeliveryPriority` from store.ts.
enum DeliveryPriority { normal, urgent, day }

DeliveryPriority priorityFrom(String? v) =>
    _parse(DeliveryPriority.values, v, DeliveryPriority.urgent, (e) => e.name);

/// The i18n key used to label each status in the UI.
extension OrderStatusX on OrderStatus {
  /// The dictionary keys the web app uses are the enum names themselves.
  String get labelKey => name;

  bool get isTerminal => this == OrderStatus.delivered || this == OrderStatus.canceled;

  /// Next step on the happy path, or null at the end / off the flow.
  OrderStatus? get next {
    final i = kStatusFlow.indexOf(this);
    if (i < 0 || i >= kStatusFlow.length - 1) return null;
    return kStatusFlow[i + 1];
  }
}

extension PackageSizeX on PackageSize {
  String get labelKey => name;
}
