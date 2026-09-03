import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/enums.dart';
import '../models/models.dart';
import '../models/settings.dart';
import '../models/vehicle.dart';

/// Credentials from the web app's `.env` (`VITE_SUPABASE_*`). These are the
/// publishable anon values — row-level security is what actually protects data.
const String kSupabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://dypyqvzxmisrzugkkeir.supabase.co',
);
const String kSupabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_8KkdKe14OV_RXj01BRvyaQ_XxR2_G6o',
);

/// Thin wrapper over the Supabase client mirroring `src/lib/store.ts`.
class Api {
  static SupabaseClient get client => Supabase.instance.client;
  static GoTrueClient get auth => client.auth;
  static User? get currentUser => auth.currentUser;
  static String? get uid => currentUser?.id;

  // ---------------- Auth ----------------

  static Future<void> signIn(String email, String password) async {
    await auth.signInWithPassword(email: email, password: password);
  }

  static Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required AppRole role,
    String? referralCode,
    DateTime? termsAcceptedAt,
    String? termsPdfUrlSnapshot,
    String? vehicle,
    VehicleType? vehicleType,
    String? nationalId,
    String? licenseNumber,
  }) async {
    // The `handle_new_user` trigger reads this metadata to seed profiles,
    // driver_profiles and user_roles, so the shape must match the web app.
    final data = <String, dynamic>{
      'full_name': fullName,
      'phone': phone,
      'role': role.name,
      if (referralCode != null) 'referral_code': referralCode,
      if (termsAcceptedAt != null) 'terms_accepted_at': termsAcceptedAt.toUtc().toIso8601String(),
      if (termsAcceptedAt != null) 'terms_pdf_url_snapshot': termsPdfUrlSnapshot,
      if (role == AppRole.driver) ...{
        'vehicle': vehicle ?? '',
        'vehicle_type': (vehicleType ?? VehicleType.bike).dbValue,
        'national_id': nationalId ?? '',
        'license_number': licenseNumber ?? '',
      },
    };
    await auth.signUp(email: email, password: password, data: data);
  }

  static Future<void> signOut() async {
    await auth.signOut(scope: SignOutScope.local);
  }

  static Future<void> resetPassword(String email, String redirectTo) async {
    await auth.resetPasswordForEmail(email, redirectTo: redirectTo);
  }

  static Future<void> updatePassword(String password) async {
    await auth.updateUser(UserAttributes(password: password));
  }

  static Future<List<AppRole>> loadRoles(String userId) async {
    final rows = await client.from('user_roles').select('role').eq('user_id', userId);
    return (rows as List).map((r) => appRoleFrom(r['role']?.toString())).toList();
  }

  // ---------------- Reads ----------------

  static Future<PlatformSettings> platformSettings() async {
    final row = await client.from('platform_settings').select().eq('id', 1).maybeSingle();
    if (row == null) return PlatformSettings.defaults;
    return PlatformSettings.fromJson(row);
  }

  static Future<List<Order>> customerOrders(String customerId) async {
    final rows = await client
        .from('orders')
        .select()
        .eq('customer_id', customerId)
        .order('created_at', ascending: false);
    return (rows as List).map((r) => Order.fromJson(r)).toList();
  }

  /// The captain sees their own jobs plus every unclaimed pending order.
  static Future<List<Order>> driverOrders(String driverId) async {
    final rows = await client
        .from('orders')
        .select()
        .or('driver_id.eq.$driverId,status.eq.pending')
        .order('created_at', ascending: false);
    return (rows as List).map((r) => Order.fromJson(r)).toList();
  }

  static Future<List<Order>> allOrders({int limit = 500}) async {
    final rows =
        await client.from('orders').select().order('created_at', ascending: false).limit(limit);
    return (rows as List).map((r) => Order.fromJson(r)).toList();
  }

  static Future<Profile?> profile(String id) async {
    final row = await client.from('profiles').select().eq('id', id).maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  static Future<DriverProfile?> driverProfile(String userId) async {
    final row = await client.from('driver_profiles').select().eq('user_id', userId).maybeSingle();
    return row == null ? null : DriverProfile.fromJson(row);
  }

  /// `loadDriversWithProfiles` from admin.tsx — two queries joined client-side
  /// because `driver_profiles` has no FK relationship declared to `profiles`.
  static Future<List<DriverWithProfile>> driversWithProfiles() async {
    final ds = await client.from('driver_profiles').select();
    final drivers = (ds as List).map((r) => DriverProfile.fromJson(r)).toList();
    if (drivers.isEmpty) return [];
    final ids = drivers.map((d) => d.userId).toList();
    final ps = await client.from('profiles').select().inFilter('id', ids);
    final byId = {for (final p in (ps as List)) p['id'].toString(): Profile.fromJson(p)};
    return drivers.map((d) => DriverWithProfile(d, byId[d.userId])).toList();
  }

  static Future<List<Profile>> allCustomers() async {
    final rows = await client.from('profiles').select().order('created_at', ascending: false);
    return (rows as List).map((r) => Profile.fromJson(r)).toList();
  }

  /// Online captains with a fresh location, via the `get_online_drivers` RPC
  /// (SECURITY DEFINER so customers can see positions without reading the table).
  static Future<List<DriverWithProfile>> onlineDrivers() async {
    try {
      final rows = await client.rpc('get_online_drivers');
      if (rows is! List) return [];
      return rows.map((r) {
        final m = Map<String, dynamic>.from(r as Map);
        return DriverWithProfile(
          DriverProfile.fromJson(m),
          m['full_name'] == null
              ? null
              : Profile.fromJson({
                  'id': m['user_id'],
                  'full_name': m['full_name'],
                  'phone': m['phone'] ?? '',
                }),
        );
      }).toList();
    } catch (_) {
      // RPC unavailable (older schema) — fall back to the table.
      final all = await driversWithProfiles();
      return all.where((d) => d.driver.online && d.driver.hasLocation).toList();
    }
  }

  static Future<List<AppNotification>> notifications(String userId, {int limit = 50}) async {
    final rows = await client
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return (rows as List).map((r) => AppNotification.fromJson(r)).toList();
  }

  static Future<List<OrderMessage>> orderMessages(String orderId) async {
    final rows =
        await client.from('order_messages').select().eq('order_id', orderId).order('created_at');
    return (rows as List).map((r) => OrderMessage.fromJson(r)).toList();
  }

  static Future<List<OrderRating>> driverRatings(String driverId) async {
    final rows = await client
        .from('order_ratings')
        .select()
        .eq('driver_id', driverId)
        .order('created_at', ascending: false);
    return (rows as List).map((r) => OrderRating.fromJson(r)).toList();
  }

  static Future<List<OrderRating>> allRatings({int limit = 200}) async {
    final rows = await client
        .from('order_ratings')
        .select()
        .order('created_at', ascending: false)
        .limit(limit);
    return (rows as List).map((r) => OrderRating.fromJson(r)).toList();
  }

  static Future<List<PayoutRequest>> payoutRequests({String? driverId}) async {
    var q = client.from('payout_requests').select();
    if (driverId != null) q = q.eq('driver_id', driverId);
    final rows = await q.order('created_at', ascending: false);
    return (rows as List).map((r) => PayoutRequest.fromJson(r)).toList();
  }

  static Future<List<Complaint>> complaints() async {
    final rows =
        await client.from('complaints').select().order('created_at', ascending: false);
    return (rows as List).map((r) => Complaint.fromJson(r)).toList();
  }

  static Future<List<DriverReward>> driverRewards({String? driverId}) async {
    var q = client.from('driver_rewards').select();
    if (driverId != null) q = q.eq('driver_id', driverId);
    final rows = await q.order('created_at', ascending: false);
    return (rows as List).map((r) => DriverReward.fromJson(r)).toList();
  }

  // ---------------- Writes ----------------

  /// `placeOrder` — fills in deterministic coordinates when the caller has none.
  static Future<Order> placeOrder({
    required String customerId,
    required String pickup,
    required String dropoff,
    required String packageDetails,
    required PackageSize size,
    required String recipientName,
    required String recipientPhone,
    required double distanceKm,
    required double fare,
    double? pickupLat,
    double? pickupLng,
    double? dropoffLat,
    double? dropoffLng,
    VehicleType? requiredVehicleType,
    String? preferredDriverId,
    DeliveryPriority priority = DeliveryPriority.urgent,
    String serviceType = 'delivery',
    List<ExtraStop> extraStops = const [],
  }) async {
    final p = stringToLatLng(pickup);
    final d = stringToLatLng('$dropoff#drop');

    final vehicle = requiredVehicleType ??
        switch (size) {
          PackageSize.small => VehicleType.bike,
          PackageSize.medium => VehicleType.car,
          PackageSize.tow => VehicleType.tow,
          PackageSize.large => VehicleType.van,
        };

    final payload = {
      'customer_id': customerId,
      'pickup': pickup,
      'dropoff': dropoff,
      'package_details': packageDetails,
      'size': size.name,
      'recipient_name': recipientName,
      'recipient_phone': recipientPhone,
      'distance_km': distanceKm,
      'fare': fare,
      'required_vehicle_type': vehicle.dbValue,
      'preferred_driver_id': preferredDriverId,
      'priority': priority.name,
      'service_type': serviceType,
      'pickup_lat': pickupLat ?? p.lat,
      'pickup_lng': pickupLng ?? p.lng,
      'dropoff_lat': dropoffLat ?? d.lat,
      'dropoff_lng': dropoffLng ?? d.lng,
      'extra_stops': extraStops.map((s) => s.toJson()).toList(),
    };

    final row = await client.from('orders').insert(payload).select().single();
    return Order.fromJson(row);
  }

  /// `acceptOrder` — the RPC atomically checks the concurrent-order limit and
  /// sets `bonus_applied`, so never write the columns directly.
  static Future<void> acceptOrder(String orderId) async {
    await client.rpc('accept_order', params: {'_order_id': orderId});
  }

  static Future<void> declinePreferredOrder(String orderId) async {
    await client.rpc('decline_preferred_order', params: {'_order_id': orderId});
  }

  static Future<void> rejectPendingOrder(String orderId) async {
    await client.from('orders').update({'status': 'canceled'}).eq('id', orderId);
  }

  static Future<void> advanceOrder(
    String orderId,
    OrderStatus next, {
    Map<String, dynamic>? extra,
  }) async {
    await client.from('orders').update({'status': next.name, ...?extra}).eq('id', orderId);
  }

  static Future<void> updateDriverLocation(String userId, double lat, double lng) async {
    // Upsert so a captain's first broadcast never fails on a missing row.
    await client.from('driver_profiles').upsert({
      'user_id': userId,
      'lat': lat,
      'lng': lng,
      'location_updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  static Future<void> toggleDriverOnline(String userId, bool online) async {
    await client.from('driver_profiles').update({'online': online}).eq('user_id', userId);
  }

  static Future<void> setDriverStatus(String userId, DriverStatus status) async {
    final patch = <String, dynamic>{'status': status.name};
    if (status == DriverStatus.suspended) patch['online'] = false;
    await client.from('driver_profiles').update(patch).eq('user_id', userId);
  }

  static Future<void> releaseOrderEscrow(String orderId) async {
    await client.rpc('release_order_escrow', params: {'_order_id': orderId});
  }

  static Future<String> requestPayout(double amount) async {
    final id = await client.rpc('request_payout', params: {'_amount': amount});
    return id.toString();
  }

  static Future<void> approvePayout(String requestId) async {
    await client.rpc('approve_payout', params: {'_request_id': requestId});
  }

  static Future<void> rejectPayout(String requestId, String reason) async {
    await client.rpc('reject_payout', params: {'_request_id': requestId, '_reason': reason});
  }

  static Future<void> updatePlatformSettings(Map<String, dynamic> patch) async {
    await client.from('platform_settings').update(patch).eq('id', 1);
  }

  static Future<void> updateProfile(String id, Map<String, dynamic> patch) async {
    await client.from('profiles').update(patch).eq('id', id);
  }

  static Future<void> updateDriverProfile(String userId, Map<String, dynamic> patch) async {
    await client.from('driver_profiles').update(patch).eq('user_id', userId);
  }

  static Future<void> sendOrderMessage(String orderId, String senderId, String body) async {
    await client
        .from('order_messages')
        .insert({'order_id': orderId, 'sender_id': senderId, 'body': body});
  }

  static Future<void> rateOrder({
    required String orderId,
    required String driverId,
    required String customerId,
    required int stars,
    String? comment,
  }) async {
    await client.from('order_ratings').upsert({
      'order_id': orderId,
      'driver_id': driverId,
      'customer_id': customerId,
      'stars': stars,
      'comment': comment,
    }, onConflict: 'order_id');
  }

  static Future<void> fileComplaint({
    required String customerId,
    String? orderId,
    String? driverId,
    required String category,
    required String description,
  }) async {
    await client.from('complaints').insert({
      'customer_id': customerId,
      'order_id': orderId,
      'driver_id': driverId,
      'category': category,
      'description': description,
    });
  }

  static Future<void> resolveComplaint(String id, String notes) async {
    await client.rpc('resolve_complaint', params: {'_complaint_id': id, '_notes': notes});
  }

  static Future<void> markAllNotificationsRead(String userId) async {
    await client
        .from('notifications')
        .update({'read': true})
        .eq('user_id', userId)
        .eq('read', false);
  }

  static Future<void> clearAllNotifications(String userId) async {
    await client.from('notifications').delete().eq('user_id', userId);
  }

  static Future<void> approveDriverReward(String rewardId) async {
    await client.rpc('approve_driver_reward', params: {'_reward_id': rewardId});
  }

  static Future<void> rejectDriverReward(String rewardId) async {
    await client.rpc('reject_driver_reward', params: {'_reward_id': rewardId});
  }

  /// `get_or_create_referral_code` — stable per-user invite code.
  static Future<String?> referralCode() async {
    try {
      final v = await client.rpc('get_or_create_referral_code');
      return v?.toString();
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> referralStats() async {
    try {
      final v = await client.rpc('referral_stats');
      return v is Map ? Map<String, dynamic>.from(v) : {};
    } catch (_) {
      return {};
    }
  }

  /// Opens a support ticket with its first message, as the web widget does.
  static Future<void> openSupportTicket(String userId, String body) async {
    final ticket = await client
        .from('support_tickets')
        .insert({'user_id': userId, 'subject': body.split('\n').first})
        .select()
        .single();
    await client.from('support_messages').insert({
      'ticket_id': ticket['id'],
      'sender_id': userId,
      'body': body,
    });
  }

  static Future<List<SupportTicket>> supportTickets({String? userId}) async {
    var q = client.from('support_tickets').select();
    if (userId != null) q = q.eq('user_id', userId);
    final rows = await q.order('updated_at', ascending: false);
    return (rows as List).map((r) => SupportTicket.fromJson(r)).toList();
  }

  static Future<List<SupportMessage>> supportMessages(String ticketId) async {
    final rows =
        await client.from('support_messages').select().eq('ticket_id', ticketId).order('created_at');
    return (rows as List).map((r) => SupportMessage.fromJson(r)).toList();
  }

  static Future<void> sendSupportMessage(String ticketId, String senderId, String body,
      {bool fromAdmin = false}) async {
    await client.from('support_messages').insert({
      'ticket_id': ticketId,
      'sender_id': senderId,
      'body': body,
      'from_admin': fromAdmin,
    });
  }

  static Future<void> setSupportTicketStatus(String ticketId, String status) async {
    await client.from('support_tickets').update({'status': status}).eq('id', ticketId);
  }

  /// A public URL for a storage object; storage paths are `bucket/key`.
  static String? publicUrl(String? path, {String bucket = 'order-photos'}) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;
    return client.storage.from(bucket).getPublicUrl(path);
  }
}
