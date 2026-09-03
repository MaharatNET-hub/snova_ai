import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/stops.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../services/auth_state.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/app_map.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';
import '../shared/order_chat.dart';
import '../shared/rating_dialog.dart';

/// Port of `TrackingView` / `ActiveTrackingCard` in `customer.tsx`.
class TrackingView extends StatelessWidget {
  final List<Order> orders;
  final PlatformSettings settings;

  const TrackingView({super.key, required this.orders, required this.settings});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final active = orders.where((o) => o.isActive).toList();
    final awaitingRelease = orders
        .where((o) => o.status == OrderStatus.delivered && o.escrowStatus != 'released')
        .toList();

    if (active.isEmpty && awaitingRelease.isEmpty) {
      return EmptyState(
        icon: Icons.local_shipping_outlined,
        title: t.t('noActiveOrder'),
        subtitle: t.t('trackYourOrder'),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        for (final o in active) ...[
          ActiveTrackingCard(order: o, settings: settings),
          const SizedBox(height: 16),
        ],
        for (final o in awaitingRelease) ...[
          EscrowCard(
            order: o,
            settings: settings,
            onRelease: () async {
              try {
                await Api.releaseOrderEscrow(o.id);
                if (context.mounted) {
                  showToast(context, context.tr('escrowReleased'), success: true);
                }
              } catch (e) {
                if (context.mounted) showToast(context, e.toString(), error: true);
                rethrow;
              }
            },
          ),
          const SizedBox(height: 10),
          SwiftButton(
            label: t.t('rateCaptain'),
            icon: Icons.star_outline,
            variant: SwiftButtonVariant.tonal,
            onPressed: o.driverId == null
                ? null
                : () => showRatingDialog(context, order: o, driverId: o.driverId!),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

/// The live card for one in-flight order: status rail, map, captain contact.
class ActiveTrackingCard extends StatelessWidget {
  final Order order;
  final PlatformSettings settings;

  const ActiveTrackingCard({super.key, required this.order, required this.settings});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final plan = stopPlan(order);

    return SwiftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SwiftBadge(
                label: t.t(order.status.labelKey),
                color: statusColor(order.status),
                icon: statusIcon(order.status),
                solid: true,
              ),
              const Spacer(),
              Text(
                order.orderNumber,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mutedForeground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          StatusTracker(status: order.status),
          const SizedBox(height: 18),
          _DriverPanel(order: order),
          const SizedBox(height: 14),
          _map(context),
          const SizedBox(height: 14),
          DetailRow(label: t.t('pickup'), value: order.pickup, icon: Icons.trip_origin),
          DetailRow(label: t.t('dropoff'), value: order.dropoff, icon: Icons.place_outlined),
          if (plan.length > 1) ...[
            const SizedBox(height: 6),
            for (final s in plan.skip(1))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SwiftBadge(label: s.letter, color: AppColors.indigo600),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.stop.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const Divider(height: 24),
          Row(
            children: [
              Text(
                t.t('totalPrice'),
                style: const TextStyle(fontSize: 12, color: AppColors.mutedForeground),
              ),
              const Spacer(),
              Text(
                money(order.fare, settings.currency),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          if (order.status == OrderStatus.pending) ...[
            const SizedBox(height: 12),
            SwiftButton(
              label: t.t('cancelOrder'),
              variant: SwiftButtonVariant.ghost,
              onPressed: () => _confirmCancel(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _map(BuildContext context) {
    final pins = <MapPin>[
      if (order.pickupLat != null && order.pickupLng != null)
        MapPin(
          lat: order.pickupLat!,
          lng: order.pickupLng!,
          color: AppColors.success,
          icon: Icons.trip_origin,
          label: 'A',
        ),
      if (order.dropoffLat != null && order.dropoffLng != null)
        MapPin(
          lat: order.dropoffLat!,
          lng: order.dropoffLng!,
          color: AppColors.destructive,
          icon: Icons.place,
          label: 'B',
        ),
      for (var i = 0; i < order.extraStops.length; i++)
        MapPin(
          lat: order.extraStops[i].lat,
          lng: order.extraStops[i].lng,
          color: AppColors.indigo600,
          icon: Icons.place_outlined,
          label: String.fromCharCode(67 + i),
        ),
    ];

    if (pins.isEmpty) return const SizedBox.shrink();

    return AppMap(
      pins: pins,
      height: 200,
      interactive: false,
      route: pins.map((p) => (lat: p.lat, lng: p.lng)).toList(),
    );
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final t = context.i18n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => Directionality(
        textDirection: t.dir,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadius)),
          title: Text(t.t('cancelOrder'), style: const TextStyle(fontSize: 16)),
          content: Text(t.t('cancelOrderConfirm'), style: const TextStyle(fontSize: 13)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t.t('close')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.destructive),
              onPressed: () => Navigator.pop(context, true),
              child: Text(t.t('cancelOrder')),
            ),
          ],
        ),
      ),
    );

    if (ok != true || !context.mounted) return;
    try {
      await Api.rejectPendingOrder(order.id);
      if (context.mounted) showToast(context, t.t('orderCanceled'), success: true);
    } catch (_) {
      if (context.mounted) showToast(context, t.t('cancelOrderFailed'), error: true);
    }
  }
}

/// Captain identity + contact, hidden until the job is accepted.
class _DriverPanel extends StatelessWidget {
  final Order order;
  const _DriverPanel({required this.order});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    if (order.driverId == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.muted,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.t('searchingForDriver'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t.t('searchingForDriverHint'),
                    style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return LiveQuery<Profile?>(
      tables: const ['profiles'],
      dependency: order.driverId,
      query: () => Api.profile(order.driverId!),
      builder: (context, profile, loading, error) {
        final name = profile?.fullName ?? t.t('driver');
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.brand50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.brand100),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primary,
                child: Text(
                  profile?.initial ?? '?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.t('driverInfo'),
                      style: const TextStyle(fontSize: 10.5, color: AppColors.slate500),
                    ),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => showOrderChat(
                  context,
                  orderId: order.id,
                  meId: context.read<AppAuth>().userId ?? '',
                  title: t.t('chatWithDriver'),
                ),
                icon: const Icon(Icons.chat_bubble_outline, size: 19, color: AppColors.primary),
                tooltip: t.t('inAppChat'),
              ),
            ],
          ),
        );
      },
    );
  }
}
