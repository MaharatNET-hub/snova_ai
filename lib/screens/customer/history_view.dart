import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';
import '../shared/complaint_dialog.dart';
import '../shared/rating_dialog.dart';

/// Port of `HistoryView` + `OrderDetailsModal` in `customer.tsx`.
class HistoryView extends StatelessWidget {
  final List<Order> orders;
  final PlatformSettings settings;

  const HistoryView({super.key, required this.orders, required this.settings});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final past = orders.where((o) => o.status.isTerminal).toList();

    if (past.isEmpty) {
      return EmptyState(icon: Icons.receipt_long_outlined, title: t.t('noOrders'));
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: past.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => OrderCard(
        order: past[i],
        settings: settings,
        onTap: () => _showDetails(context, past[i]),
      ),
    );
  }

  void _showDetails(BuildContext context, Order order) {
    final t = context.i18n;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: t.dir,
        child: DraggableScrollableSheet(
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          minChildSize: 0.4,
          expand: false,
          builder: (context, scroll) => Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.slate200,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      t.t('orderDetails'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                    const Spacer(),
                    SwiftBadge(
                      label: t.t(order.status.labelKey),
                      color: statusColor(order.status),
                      icon: statusIcon(order.status),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                DetailRow(label: t.t('orderId'), value: order.orderNumber),
                DetailRow(label: t.t('pickup'), value: order.pickup),
                DetailRow(label: t.t('dropoff'), value: order.dropoff),
                DetailRow(label: t.t('recipientName'), value: order.recipientName),
                DetailRow(label: t.t('recipientPhone'), value: order.recipientPhone),
                DetailRow(label: t.t('size'), value: t.t(order.size.labelKey)),
                DetailRow(
                  label: t.t('distance'),
                  value: '${order.distanceKm.toStringAsFixed(1)} ${t.t('km')}',
                ),
                if (order.packageDetails.isNotEmpty)
                  DetailRow(label: t.t('packageDetails'), value: order.packageDetails),
                DetailRow(label: t.t('joinedAt'), value: formatDate(order.createdAt)),
                if (order.deliveredAt != null)
                  DetailRow(label: t.t('delivered'), value: formatDate(order.deliveredAt!)),
                const Divider(height: 26),
                Row(
                  children: [
                    Text(
                      t.t('totalPrice'),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    Text(
                      money(order.fare, settings.currency),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                if (order.discountAmount > 0)
                  DetailRow(
                    label: t.t('notifReferralDiscountTitle'),
                    value: '-${money(order.discountAmount, settings.currency)}',
                    valueColor: AppColors.success,
                  ),
                const SizedBox(height: 20),
                if (order.status == OrderStatus.delivered && order.driverId != null) ...[
                  SwiftButton(
                    label: t.t('rateDelivery'),
                    icon: Icons.star_outline,
                    variant: SwiftButtonVariant.tonal,
                    onPressed: () {
                      Navigator.pop(context);
                      showRatingDialog(context, order: order, driverId: order.driverId!);
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                SwiftButton(
                  label: t.t('fileComplaint'),
                  icon: Icons.report_gmailerrorred_outlined,
                  variant: SwiftButtonVariant.ghost,
                  onPressed: () {
                    Navigator.pop(context);
                    showComplaintDialog(context, order);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
