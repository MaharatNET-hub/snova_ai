import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/app_map.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `Dispatch` in `admin.tsx` — the live map of captains and jobs.
class DispatchView extends StatelessWidget {
  final PlatformSettings settings;
  const DispatchView({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return LiveQuery<List<DriverWithProfile>>(
      tables: const ['driver_profiles', 'profiles'],
      poll: const Duration(seconds: 15),
      query: Api.driversWithProfiles,
      builder: (context, drivers, dLoading, _) {
        final allDrivers = drivers ?? const <DriverWithProfile>[];
        final online = allDrivers.where((d) => d.driver.online).toList();

        return LiveQuery<List<Order>>(
          tables: const ['orders'],
          query: Api.allOrders,
          builder: (context, orders, loading, error) {
            final list = orders ?? const <Order>[];
            final live = list.where((o) => o.isActive).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _stat(t.t('activeDrivers'), '${online.length}',
                          AppColors.success, Icons.two_wheeler),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat(t.t('liveOrders'), '${live.length}',
                          AppColors.primary, Icons.local_shipping_outlined),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat(
                        t.t('completedDeliveries'),
                        '${list.where((o) => o.status == OrderStatus.delivered).length}',
                        AppColors.indigo600,
                        Icons.task_alt,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppMap(
                  height: 380,
                  pins: [
                    for (final d in online)
                      if (d.driver.hasLocation)
                        MapPin(
                          lat: d.driver.lat!,
                          lng: d.driver.lng!,
                          vehicle: d.driver.vehicleType,
                          label: d.name,
                        ),
                    for (final o in live)
                      if (o.pickupLat != null && o.pickupLng != null)
                        MapPin(
                          lat: o.pickupLat!,
                          lng: o.pickupLng!,
                          color: statusColor(o.status),
                          icon: statusIcon(o.status),
                          label: o.orderNumber,
                        ),
                  ],
                ),
                const SizedBox(height: 18),
                SectionTitle(
                  icon: Icons.local_shipping_outlined,
                  text: t.t('liveOrders'),
                  count: live.length,
                ),
                if (live.isEmpty)
                  EmptyState(icon: Icons.map_outlined, title: t.t('noOrders'))
                else
                  for (final o in live)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: OrderCard(order: o, settings: settings),
                    ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _stat(String label, String value, Color color, IconData icon) {
    return SwiftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 10),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: AppColors.slate400),
          ),
        ],
      ),
    );
  }
}
