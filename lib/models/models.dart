import 'enums.dart';
import 'vehicle.dart';

/// Helpers that keep every model tolerant of nulls and of Postgres sending
/// numerics back as either `int`, `double` or `String`.
double _d(Object? v, [double fallback = 0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}

int _i(Object? v, [int fallback = 0]) => _d(v, fallback.toDouble()).round();

String _s(Object? v, [String fallback = '']) => v?.toString() ?? fallback;

bool _b(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is String) return v == 'true';
  return fallback;
}

DateTime? _dt(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

List<String> _strList(Object? v) {
  if (v is List) return v.map((e) => e.toString()).toList();
  return const [];
}

/// A waypoint between pickup and drop-off (`orders.extra_stops` jsonb).
class ExtraStop {
  final String address;
  final double lat;
  final double lng;

  const ExtraStop({required this.address, required this.lat, required this.lng});

  factory ExtraStop.fromJson(Map<String, dynamic> j) =>
      ExtraStop(address: _s(j['address']), lat: _d(j['lat']), lng: _d(j['lng']));

  Map<String, dynamic> toJson() => {'address': address, 'lat': lat, 'lng': lng};
}

/// `public.orders`
class Order {
  final String id;
  final String orderNumber;
  final String customerId;
  final String? driverId;
  final String? preferredDriverId;
  final OrderStatus status;
  final PackageSize size;
  final String pickup;
  final String dropoff;
  final double? pickupLat;
  final double? pickupLng;
  final double? dropoffLat;
  final double? dropoffLng;
  final String packageDetails;
  final String recipientName;
  final String recipientPhone;
  final double distanceKm;
  final double fare;
  final double fareBeforeDiscount;
  final double discountAmount;
  final bool bonusApplied;
  final DeliveryPriority priority;
  final String serviceType;
  final VehicleType? requiredVehicleType;
  final List<ExtraStop> extraStops;

  final double escrowAmount;
  final String escrowStatus;
  final String? escrowReleaseMode;
  final DateTime? escrowReleasedAt;

  final List<String> pickupPhotos;
  final List<String> deliveryPhotos;
  final List<String> customerPhotos;
  final String? pickupPhotoUrl;
  final String? deliveryPhotoUrl;
  final String? customerPhotoUrl;

  final DateTime createdAt;
  final DateTime? acceptedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final DateTime? pickupDeadlineAt;
  final DateTime? deliveryDeadlineAt;
  final bool? pickupOnTime;
  final bool? deliveryOnTime;
  final int speedPointsAwarded;

  const Order({
    required this.id,
    required this.orderNumber,
    required this.customerId,
    this.driverId,
    this.preferredDriverId,
    required this.status,
    required this.size,
    required this.pickup,
    required this.dropoff,
    this.pickupLat,
    this.pickupLng,
    this.dropoffLat,
    this.dropoffLng,
    required this.packageDetails,
    required this.recipientName,
    required this.recipientPhone,
    required this.distanceKm,
    required this.fare,
    required this.fareBeforeDiscount,
    required this.discountAmount,
    required this.bonusApplied,
    required this.priority,
    required this.serviceType,
    this.requiredVehicleType,
    required this.extraStops,
    required this.escrowAmount,
    required this.escrowStatus,
    this.escrowReleaseMode,
    this.escrowReleasedAt,
    required this.pickupPhotos,
    required this.deliveryPhotos,
    required this.customerPhotos,
    this.pickupPhotoUrl,
    this.deliveryPhotoUrl,
    this.customerPhotoUrl,
    required this.createdAt,
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.pickupDeadlineAt,
    this.deliveryDeadlineAt,
    this.pickupOnTime,
    this.deliveryOnTime,
    required this.speedPointsAwarded,
  });

  factory Order.fromJson(Map<String, dynamic> j) {
    final rawStops = j['extra_stops'];
    return Order(
      id: _s(j['id']),
      orderNumber: _s(j['order_number']),
      customerId: _s(j['customer_id']),
      driverId: j['driver_id']?.toString(),
      preferredDriverId: j['preferred_driver_id']?.toString(),
      status: orderStatusFrom(j['status']?.toString()),
      size: packageSizeFrom(j['size']?.toString()),
      pickup: _s(j['pickup']),
      dropoff: _s(j['dropoff']),
      pickupLat: j['pickup_lat'] == null ? null : _d(j['pickup_lat']),
      pickupLng: j['pickup_lng'] == null ? null : _d(j['pickup_lng']),
      dropoffLat: j['dropoff_lat'] == null ? null : _d(j['dropoff_lat']),
      dropoffLng: j['dropoff_lng'] == null ? null : _d(j['dropoff_lng']),
      packageDetails: _s(j['package_details']),
      recipientName: _s(j['recipient_name']),
      recipientPhone: _s(j['recipient_phone']),
      distanceKm: _d(j['distance_km']),
      fare: _d(j['fare']),
      fareBeforeDiscount: _d(j['fare_before_discount']),
      discountAmount: _d(j['discount_amount']),
      bonusApplied: _b(j['bonus_applied']),
      priority: priorityFrom(j['priority']?.toString()),
      serviceType: _s(j['service_type'], 'delivery'),
      requiredVehicleType:
          j['required_vehicle_type'] == null ? null : vehicleTypeFrom(j['required_vehicle_type']),
      extraStops: rawStops is List
          ? rawStops
              .whereType<Map>()
              .map((e) => ExtraStop.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      escrowAmount: _d(j['escrow_amount']),
      escrowStatus: _s(j['escrow_status'], 'held'),
      escrowReleaseMode: j['escrow_release_mode']?.toString(),
      escrowReleasedAt: _dt(j['escrow_released_at']),
      pickupPhotos: _strList(j['pickup_photos']),
      deliveryPhotos: _strList(j['delivery_photos']),
      customerPhotos: _strList(j['customer_photos']),
      pickupPhotoUrl: j['pickup_photo_url']?.toString(),
      deliveryPhotoUrl: j['delivery_photo_url']?.toString(),
      customerPhotoUrl: j['customer_photo_url']?.toString(),
      createdAt: _dt(j['created_at']) ?? DateTime.now(),
      acceptedAt: _dt(j['accepted_at']),
      pickedUpAt: _dt(j['picked_up_at']),
      deliveredAt: _dt(j['delivered_at']),
      pickupDeadlineAt: _dt(j['pickup_deadline_at']),
      deliveryDeadlineAt: _dt(j['delivery_deadline_at']),
      pickupOnTime: j['pickup_on_time'] as bool?,
      deliveryOnTime: j['delivery_on_time'] as bool?,
      speedPointsAwarded: _i(j['speed_points_awarded']),
    );
  }

  bool get isCarWash => serviceType == 'carwash';
  bool get isActive => !status.isTerminal;

  /// `grossFare` — promotional discounts never come out of the captain's cut.
  double get grossFare => fareBeforeDiscount > fare ? fareBeforeDiscount : fare;

  /// Every photo attached by the captain, pickup leg first.
  List<String> get allDriverPhotos => [...pickupPhotos, ...deliveryPhotos];
}

/// `public.profiles`
class Profile {
  final String id;
  final String fullName;
  final String phone;
  final String? email;
  final String? avatarUrl;
  final double referralBalance;
  final double referralLockedBalance;
  final int referralDiscountOrdersLeft;
  final double referralDiscountPercent;
  final DateTime? termsAcceptedAt;
  final String? termsPdfUrlSnapshot;

  const Profile({
    required this.id,
    required this.fullName,
    required this.phone,
    this.email,
    this.avatarUrl,
    required this.referralBalance,
    required this.referralLockedBalance,
    required this.referralDiscountOrdersLeft,
    required this.referralDiscountPercent,
    this.termsAcceptedAt,
    this.termsPdfUrlSnapshot,
  });

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: _s(j['id']),
        fullName: _s(j['full_name']),
        phone: _s(j['phone']),
        email: j['email']?.toString(),
        avatarUrl: j['avatar_url']?.toString(),
        referralBalance: _d(j['referral_balance']),
        referralLockedBalance: _d(j['referral_locked_balance']),
        referralDiscountOrdersLeft: _i(j['referral_discount_orders_left']),
        referralDiscountPercent: _d(j['referral_discount_percent']),
        termsAcceptedAt: _dt(j['terms_accepted_at']),
        termsPdfUrlSnapshot: j['terms_pdf_url_snapshot']?.toString(),
      );

  /// First letter for the avatar fallback; never empty.
  String get initial {
    final n = fullName.trim();
    return n.isEmpty ? '?' : n.substring(0, 1).toUpperCase();
  }
}

/// `public.driver_profiles`
class DriverProfile {
  final String userId;
  final DriverStatus status;
  final bool online;
  final double earnings;
  final int points;
  final String vehicle;
  final VehicleType vehicleType;
  final String? vehiclePhotoUrl;
  final String nationalId;
  final String licenseNumber;
  final String iban;
  final String bankName;
  final String bankAccountHolder;
  final double? lat;
  final double? lng;
  final DateTime? locationUpdatedAt;

  const DriverProfile({
    required this.userId,
    required this.status,
    required this.online,
    required this.earnings,
    required this.points,
    required this.vehicle,
    required this.vehicleType,
    this.vehiclePhotoUrl,
    required this.nationalId,
    required this.licenseNumber,
    required this.iban,
    required this.bankName,
    required this.bankAccountHolder,
    this.lat,
    this.lng,
    this.locationUpdatedAt,
  });

  factory DriverProfile.fromJson(Map<String, dynamic> j) => DriverProfile(
        userId: _s(j['user_id']),
        status: driverStatusFrom(j['status']?.toString()),
        online: _b(j['online']),
        earnings: _d(j['earnings']),
        points: _i(j['points']),
        vehicle: _s(j['vehicle']),
        vehicleType: vehicleTypeFrom(j['vehicle_type']),
        vehiclePhotoUrl: j['vehicle_photo_url']?.toString(),
        nationalId: _s(j['national_id']),
        licenseNumber: _s(j['license_number']),
        iban: _s(j['iban']),
        bankName: _s(j['bank_name']),
        bankAccountHolder: _s(j['bank_account_holder']),
        lat: j['lat'] == null ? null : _d(j['lat']),
        lng: j['lng'] == null ? null : _d(j['lng']),
        locationUpdatedAt: _dt(j['location_updated_at']),
      );

  bool get isApproved => status == DriverStatus.approved;
  bool get hasLocation => lat != null && lng != null;
}

/// A driver row joined with its profile — `DriverWithProfile` in store.ts.
class DriverWithProfile {
  final DriverProfile driver;
  final Profile? profile;
  const DriverWithProfile(this.driver, this.profile);

  String get name => profile?.fullName.isNotEmpty == true ? profile!.fullName : '—';
  String get phone => profile?.phone ?? '';
}

/// `public.notifications`
class AppNotification {
  final String id;
  final String userId;
  final String type;
  final String? orderId;
  final Map<String, dynamic> payload;
  final bool read;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    this.orderId,
    required this.payload,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: _s(j['id']),
        userId: _s(j['user_id']),
        type: _s(j['type']),
        orderId: j['order_id']?.toString(),
        payload: j['payload'] is Map ? Map<String, dynamic>.from(j['payload'] as Map) : const {},
        read: _b(j['read']),
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
      );
}

/// `public.order_messages`
class OrderMessage {
  final String id;
  final String orderId;
  final String senderId;
  final String body;
  final DateTime createdAt;

  const OrderMessage({
    required this.id,
    required this.orderId,
    required this.senderId,
    required this.body,
    required this.createdAt,
  });

  factory OrderMessage.fromJson(Map<String, dynamic> j) => OrderMessage(
        id: _s(j['id']),
        orderId: _s(j['order_id']),
        senderId: _s(j['sender_id']),
        body: _s(j['body']),
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
      );
}

/// `public.order_ratings`
class OrderRating {
  final String id;
  final String orderId;
  final String driverId;
  final String customerId;
  final int stars;
  final String? comment;
  final DateTime createdAt;

  const OrderRating({
    required this.id,
    required this.orderId,
    required this.driverId,
    required this.customerId,
    required this.stars,
    this.comment,
    required this.createdAt,
  });

  factory OrderRating.fromJson(Map<String, dynamic> j) => OrderRating(
        id: _s(j['id']),
        orderId: _s(j['order_id']),
        driverId: _s(j['driver_id']),
        customerId: _s(j['customer_id']),
        stars: _i(j['stars']),
        comment: j['comment']?.toString(),
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
      );
}

/// `public.payout_requests`
class PayoutRequest {
  final String id;
  final String driverId;
  final double amount;
  final PayoutStatus status;
  final String ibanSnapshot;
  final String bankNameSnapshot;
  final String bankAccountHolderSnapshot;
  final String? rejectReason;
  final DateTime createdAt;
  final DateTime? processedAt;

  const PayoutRequest({
    required this.id,
    required this.driverId,
    required this.amount,
    required this.status,
    required this.ibanSnapshot,
    required this.bankNameSnapshot,
    required this.bankAccountHolderSnapshot,
    this.rejectReason,
    required this.createdAt,
    this.processedAt,
  });

  factory PayoutRequest.fromJson(Map<String, dynamic> j) => PayoutRequest(
        id: _s(j['id']),
        driverId: _s(j['driver_id']),
        amount: _d(j['amount']),
        status: payoutStatusFrom(j['status']?.toString()),
        ibanSnapshot: _s(j['iban_snapshot']),
        bankNameSnapshot: _s(j['bank_name_snapshot']),
        bankAccountHolderSnapshot: _s(j['bank_account_holder_snapshot']),
        rejectReason: j['reject_reason']?.toString(),
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
        processedAt: _dt(j['processed_at']),
      );
}

/// `public.complaints`
class Complaint {
  final String id;
  final String customerId;
  final String? driverId;
  final String? orderId;
  final String category;
  final String description;
  final String status;
  final String? photoPath;
  final String? adminNotes;
  final DateTime createdAt;

  const Complaint({
    required this.id,
    required this.customerId,
    this.driverId,
    this.orderId,
    required this.category,
    required this.description,
    required this.status,
    this.photoPath,
    this.adminNotes,
    required this.createdAt,
  });

  factory Complaint.fromJson(Map<String, dynamic> j) => Complaint(
        id: _s(j['id']),
        customerId: _s(j['customer_id']),
        driverId: j['driver_id']?.toString(),
        orderId: j['order_id']?.toString(),
        category: _s(j['category']),
        description: _s(j['description']),
        status: _s(j['status'], 'open'),
        photoPath: j['photo_path']?.toString(),
        adminNotes: j['admin_notes']?.toString(),
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
      );
}

/// `public.driver_rewards`
class DriverReward {
  final String id;
  final String driverId;
  final double amount;
  final int ordersCount;
  final double ratingAvg;
  final int ratingsCount;
  final String period;
  final DateTime periodStart;
  final DateTime periodEnd;
  final String status;

  const DriverReward({
    required this.id,
    required this.driverId,
    required this.amount,
    required this.ordersCount,
    required this.ratingAvg,
    required this.ratingsCount,
    required this.period,
    required this.periodStart,
    required this.periodEnd,
    required this.status,
  });

  factory DriverReward.fromJson(Map<String, dynamic> j) => DriverReward(
        id: _s(j['id']),
        driverId: _s(j['driver_id']),
        amount: _d(j['amount']),
        ordersCount: _i(j['orders_count']),
        ratingAvg: _d(j['rating_avg']),
        ratingsCount: _i(j['ratings_count']),
        period: _s(j['period']),
        periodStart: _dt(j['period_start']) ?? DateTime.now(),
        periodEnd: _dt(j['period_end']) ?? DateTime.now(),
        status: _s(j['status'], 'pending'),
      );
}

/// `public.support_tickets` / `support_messages`
class SupportTicket {
  final String id;
  final String userId;
  final String subject;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SupportTicket({
    required this.id,
    required this.userId,
    required this.subject,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SupportTicket.fromJson(Map<String, dynamic> j) => SupportTicket(
        id: _s(j['id']),
        userId: _s(j['user_id']),
        subject: _s(j['subject']),
        status: _s(j['status'], 'open'),
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
        updatedAt: _dt(j['updated_at']) ?? DateTime.now(),
      );
}

class SupportMessage {
  final String id;
  final String ticketId;
  final String senderId;
  final String body;
  final bool fromAdmin;
  final DateTime createdAt;

  const SupportMessage({
    required this.id,
    required this.ticketId,
    required this.senderId,
    required this.body,
    required this.fromAdmin,
    required this.createdAt,
  });

  factory SupportMessage.fromJson(Map<String, dynamic> j) => SupportMessage(
        id: _s(j['id']),
        ticketId: _s(j['ticket_id']),
        senderId: _s(j['sender_id']),
        body: _s(j['body']),
        fromAdmin: _b(j['from_admin']),
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
      );
}
