import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../models/enums.dart';
import '../../models/vehicle.dart';
import '../../models/settings.dart';
import '../../services/supabase_service.dart';
import '../../widgets/app_map.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `AvailableFeed` in `driver.tsx` — the radar of unclaimed jobs.
class AvailableFeed extends StatelessWidget {
  final List<Order> orders;
  final DriverProfile? driver;
  final String driverId;
  final PlatformSettings settings;
  final bool atLimit;
  final int maxActive;
  final int trips;

  const AvailableFeed({
    super.key,
    required this.orders,
    required this.driver,
    required this.driverId,
    required this.settings,
    required this.atLimit,
    required this.maxActive,
    required this.trips,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final online = driver?.online ?? false;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: [
        _statsRow(context),
        const SizedBox(height: 14),
        if (!online)
          SwiftCard(
            color: AppColors.muted,
            border: Border.all(color: Colors.transparent),
            child: Row(
              children: [
                const Icon(Icons.wifi_off, size: 18, color: AppColors.slate500),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t.t('goOnline'),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          )
        else if (atLimit)
          SwiftCard(
            color: const Color(0xFFFFFBEB),
            border: Border.all(color: const Color(0xFFFDE68A)),
            child: Row(
              children: [
                const Icon(Icons.pause_circle_outline, size: 18, color: AppColors.amber500),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${t.t('activeOrders')} · $maxActive',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        if (orders.isNotEmpty) ...[
          AppMap(
            height: 200,
            interactive: false,
            pins: [
              for (final o in orders)
                if (o.pickupLat != null && o.pickupLng != null)
                  MapPin(
                    lat: o.pickupLat!,
                    lng: o.pickupLng!,
                    color: AppColors.amber500,
                    icon: Icons.inventory_2_outlined,
                    label: o.orderNumber,
                  ),
              if (driver?.hasLocation == true)
                MapPin(
                  lat: driver!.lat!,
                  lng: driver!.lng!,
                  vehicle: driver!.vehicleType,
                  label: t.t('yourLocation'),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        SectionTitle(
          icon: Icons.radar,
          text: t.t('nearbyOrders'),
          count: orders.length,
        ),
        if (orders.isEmpty)
          EmptyState(
            icon: Icons.bolt_outlined,
            title: online ? t.t('noOrders') : t.t('offline'),
            subtitle: online ? null : t.t('goOnline'),
          )
        else
          for (final o in orders)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OrderCard(
                order: o,
                settings: settings,
                showEarnings: true,
                onTap: () => _preview(context, o),
                actions: [
                  SwiftButton(
                    label: t.t('reject'),
                    variant: SwiftButtonVariant.ghost,
                    onPressed: () => _reject(context, o),
                  ),
                  SwiftButton(
                    label: t.t('accept'),
                    icon: Icons.check,
                    onPressed: online ? () => _accept(context, o) : null,
                    gradient: driver?.vehicleType.gradient.linear,
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _statsRow(BuildContext context) {
    final t = context.i18n;
    return Row(
      children: [
        Expanded(
          child: _tile(
            Icons.local_shipping_outlined,
            t.t('completedDeliveries'),
            '$trips',
            AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _tile(
            Icons.account_balance_wallet_outlined,
            t.t('balance'),
            money(driver?.earnings ?? 0, settings.currency),
            AppColors.success,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _tile(
            Icons.bolt,
            t.pick(ar: 'نقاط', en: 'Points', ur: 'پوائنٹس'),
            '${driver?.points ?? 0}',
            AppColors.amber500,
          ),
        ),
      ],
    );
  }

  Widget _tile(IconData icon, String label, String value, Color color) {
    return SwiftCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9.5, color: AppColors.slate400),
          ),
        ],
      ),
    );
  }

  Future<void> _accept(BuildContext context, Order o) async {
    final t = context.i18n;
    try {
      await Api.acceptOrder(o.id);
      if (context.mounted) showToast(context, t.t('accepted'), success: true);
    } catch (e) {
      if (context.mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _reject(BuildContext context, Order o) async {
    try {
      // A directed order is declined through the RPC so it returns to the pool;
      // an open one is simply skipped locally.
      if (o.preferredDriverId == driverId) {
        await Api.declinePreferredOrder(o.id);
      }
    } catch (e) {
      if (context.mounted) showToast(context, e.toString(), error: true);
    }
  }

  void _preview(BuildContext context, Order o) {
    final t = context.i18n;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: t.dir,
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.t('orderDetails'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 14),
              DetailRow(label: t.t('orderId'), value: o.orderNumber),
              DetailRow(label: t.t('pickup'), value: o.pickup),
              DetailRow(label: t.t('dropoff'), value: o.dropoff),
              DetailRow(label: t.t('packageDetails'), value: o.packageDetails),
              DetailRow(label: t.t('size'), value: t.t(o.size.labelKey)),
              DetailRow(
                label: t.t('distance'),
                value: '${o.distanceKm.toStringAsFixed(1)} ${t.t('km')}',
              ),
              // Recipient contact stays hidden until the job is accepted.
              DetailRow(
                label: t.t('recipientContact'),
                value: t.t('contactHiddenUntilAccept'),
                valueColor: AppColors.slate400,
              ),
              const Divider(height: 24),
              DetailRow(
                label: t.t('yourEarnings'),
                value: money(
                  driverEarnings(o.grossFare, settings, bonusApplied: o.bonusApplied),
                  settings.currency,
                ),
                strong: true,
                valueColor: AppColors.success,
              ),
              const SizedBox(height: 16),
              SwiftButton(
                label: t.t('accept'),
                icon: Icons.check,
                onPressed: () {
                  Navigator.pop(context);
                  _accept(context, o);
                },
                gradient: driver?.vehicleType.gradient.linear,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
