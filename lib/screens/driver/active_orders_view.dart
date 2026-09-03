import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n.dart';
import '../../core/stops.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../services/supabase_service.dart';
import '../../widgets/app_map.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';
import '../shared/order_chat.dart';

/// Port of `DriverRouteScreen` / `ActiveJob` in `driver.tsx` — the working
/// screen a captain drives from: route, contacts and the status advance.
class ActiveOrdersView extends StatelessWidget {
  final List<Order> orders;
  final String driverId;
  final PlatformSettings settings;

  const ActiveOrdersView({
    super.key,
    required this.orders,
    required this.driverId,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    if (orders.isEmpty) {
      return EmptyState(icon: Icons.assignment_outlined, title: t.t('noActiveOrder'));
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      itemCount: orders.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, i) => ActiveJobCard(
        order: orders[i],
        driverId: driverId,
        settings: settings,
      ),
    );
  }
}

class ActiveJobCard extends StatefulWidget {
  final Order order;
  final String driverId;
  final PlatformSettings settings;

  const ActiveJobCard({
    super.key,
    required this.order,
    required this.driverId,
    required this.settings,
  });

  @override
  State<ActiveJobCard> createState() => _ActiveJobCardState();
}

class _ActiveJobCardState extends State<ActiveJobCard> {
  bool _advancing = false;

  Future<void> _advance() async {
    final t = context.i18n;
    final next = widget.order.status.next;
    if (next == null || _advancing) return;

    setState(() => _advancing = true);
    try {
      // The stage timestamps drive the speed-challenge scoring server-side.
      final extra = <String, dynamic>{
        if (next == OrderStatus.pickedUp)
          'picked_up_at': DateTime.now().toUtc().toIso8601String(),
        if (next == OrderStatus.delivered)
          'delivered_at': DateTime.now().toUtc().toIso8601String(),
      };
      await Api.advanceOrder(widget.order.id, next, extra: extra.isEmpty ? null : extra);
      if (mounted) showToast(context, t.t(next.labelKey), success: true);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _advancing = false);
    }
  }

  Future<void> _navigate(double? lat, double? lng) async {
    final t = context.i18n;
    if (lat == null || lng == null) {
      showToast(context, t.t('missingCoordinates'), error: true);
      return;
    }
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showToast(context, t.t('missingCoordinates'), error: true);
    }
  }

  Future<void> _call(String phone) async {
    if (phone.isEmpty) return;
    await launchUrl(Uri.parse('tel:$phone'));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final o = widget.order;
    final next = o.status.next;
    final plan = stopPlan(o);
    final earnings = driverEarnings(o.grossFare, widget.settings, bonusApplied: o.bonusApplied);

    // Before pickup the captain heads to A; after, to the next drop-off.
    final headingToPickup =
        o.status == OrderStatus.accepted || o.status == OrderStatus.arrivedPickup;

    return SwiftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SwiftBadge(
                label: t.t(o.status.labelKey),
                color: statusColor(o.status),
                icon: statusIcon(o.status),
                solid: true,
              ),
              const Spacer(),
              Text(
                o.orderNumber,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mutedForeground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          StatusTracker(status: o.status),
          const SizedBox(height: 16),
          AppMap(
            height: 180,
            interactive: false,
            pins: [
              if (o.pickupLat != null && o.pickupLng != null)
                MapPin(
                  lat: o.pickupLat!,
                  lng: o.pickupLng!,
                  color: AppColors.success,
                  icon: Icons.trip_origin,
                  label: 'A',
                ),
              for (var i = 0; i < plan.length; i++)
                MapPin(
                  lat: plan[i].stop.lat,
                  lng: plan[i].stop.lng,
                  color: AppColors.destructive,
                  icon: Icons.place,
                  label: plan[i].letter,
                ),
            ],
            route: [
              if (o.pickupLat != null && o.pickupLng != null)
                (lat: o.pickupLat!, lng: o.pickupLng!),
              for (final s in plan) (lat: s.stop.lat, lng: s.stop.lng),
            ],
          ),
          const SizedBox(height: 16),
          _contactCard(
            icon: Icons.storefront_outlined,
            title: t.t('senderContact'),
            address: o.pickup,
            notes: o.packageDetails,
            phone: null,
            highlight: headingToPickup,
            onNavigate: () => _navigate(o.pickupLat, o.pickupLng),
          ),
          const SizedBox(height: 10),
          _contactCard(
            icon: Icons.person_pin_circle_outlined,
            title: t.t('recipientContact'),
            address: o.dropoff,
            notes: o.recipientName,
            phone: o.recipientPhone,
            highlight: !headingToPickup,
            onNavigate: () => _navigate(o.dropoffLat, o.dropoffLng),
          ),
          if (plan.length > 1) ...[
            const SizedBox(height: 12),
            SectionTitle(
              icon: Icons.alt_route,
              text: t.t('stopsList'),
              count: plan.length,
            ),
            for (final s in plan.skip(1))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    SwiftBadge(label: s.letter, color: AppColors.indigo600, solid: true),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.stop.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    if (s.km != null)
                      Text(
                        '${s.km} ${t.t('km')}',
                        style: const TextStyle(fontSize: 11, color: AppColors.slate400),
                      ),
                    IconButton(
                      onPressed: () => _navigate(s.stop.lat, s.stop.lng),
                      icon: const Icon(Icons.navigation_outlined, size: 17),
                      tooltip: t.t('openStopInMaps'),
                    ),
                  ],
                ),
              ),
          ],
          const Divider(height: 24),
          Row(
            children: [
              Text(
                t.t('yourEarnings'),
                style: const TextStyle(fontSize: 12, color: AppColors.mutedForeground),
              ),
              const Spacer(),
              Text(
                money(earnings, widget.settings.currency),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
          if (o.bonusApplied)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                t.t('penaltyReason'),
                style: const TextStyle(fontSize: 10.5, color: AppColors.amber500),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              // Icon-only: the Arabic label does not fit beside the advance
              // button on a narrow phone.
              Tooltip(
                message: t.t('chatWithCustomer'),
                child: SwiftButton(
                  label: '',
                  icon: Icons.chat_bubble_outline,
                  expand: false,
                  variant: SwiftButtonVariant.tonal,
                  onPressed: () => showOrderChat(
                    context,
                    orderId: o.id,
                    meId: widget.driverId,
                    title: t.t('chatWithCustomer'),
                  ),
                ),
              ),
              if (next != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: SwiftButton(
                    label: t.t(next.labelKey),
                    icon: Icons.arrow_forward,
                    loading: _advancing,
                    onPressed: _advance,
                    gradient: const LinearGradient(
                      colors: [Color(0xFF10B981), Color(0xFF059669)],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _contactCard({
    required IconData icon,
    required String title,
    required String address,
    required String notes,
    required String? phone,
    required bool highlight,
    required VoidCallback onNavigate,
  }) {
    final t = context.i18n;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlight ? AppColors.brand50 : AppColors.muted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: highlight ? AppColors.brand100 : Colors.transparent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: highlight ? AppColors.primary : AppColors.slate500),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
              if (phone != null && phone.isNotEmpty)
                IconButton(
                  onPressed: () => _call(phone),
                  icon: const Icon(Icons.phone, size: 17, color: AppColors.success),
                  tooltip: t.t('callRecipient'),
                  visualDensity: VisualDensity.compact,
                ),
              IconButton(
                onPressed: onNavigate,
                icon: const Icon(Icons.navigation_outlined, size: 17, color: AppColors.primary),
                tooltip: t.t('openInGoogleMaps'),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(address, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              notes,
              style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
            ),
          ],
        ],
      ),
    );
  }
}
