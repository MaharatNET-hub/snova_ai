import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `Finance` in `admin.tsx` — revenue, captain payouts and commission.
class FinanceView extends StatelessWidget {
  final PlatformSettings settings;
  const FinanceView({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return LiveQuery<List<Order>>(
      tables: const ['orders'],
      query: Api.allOrders,
      builder: (context, orders, loading, error) {
        final delivered =
            (orders ?? const <Order>[]).where((o) => o.status == OrderStatus.delivered).toList();

        final revenue = delivered.fold<double>(0, (n, o) => n + o.fare);
        final payout = delivered.fold<double>(
          0,
          (n, o) => n + driverEarnings(o.grossFare, settings, bonusApplied: o.bonusApplied),
        );
        final commission = revenue - payout;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
          children: [
            Row(
              children: [
                Expanded(
                  child: _card(
                    t.t('totalRevenue'),
                    money(revenue, settings.currency),
                    AppColors.primary,
                    Icons.trending_up,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _card(
                    t.t('driverPayout'),
                    money(payout, settings.currency),
                    AppColors.success,
                    Icons.payments_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _card(
                    t.t('commission'),
                    money(commission, settings.currency),
                    AppColors.indigo600,
                    Icons.pie_chart_outline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SwiftCard(
              child: Column(
                children: [
                  DetailRow(
                    label: t.t('driverShare'),
                    value: '${(settings.driverShare * 100).round()}%',
                  ),
                  DetailRow(
                    label: t.t('concurrentBonus'),
                    value: '${(settings.concurrentBonus * 100).round()}%',
                  ),
                  DetailRow(
                    label: t.t('completedDeliveries'),
                    value: '${delivered.length}',
                  ),
                  DetailRow(
                    label: t.pick(ar: 'متوسط الأجرة', en: 'Average fare', ur: 'اوسط کرایہ'),
                    value: delivered.isEmpty
                        ? '—'
                        : money(revenue / delivered.length, settings.currency),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SectionTitle(
              icon: Icons.receipt_long_outlined,
              text: t.t('completedOrders'),
              count: delivered.length,
            ),
            for (final o in delivered.take(30))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OrderCard(order: o, settings: settings),
              ),
          ],
        );
      },
    );
  }

  Widget _card(String label, String value, Color color, IconData icon) {
    return SwiftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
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

/// Port of `AdminPayoutRequestsView` from `PayoutPanel.tsx`.
class PayoutRequestsView extends StatelessWidget {
  final PlatformSettings settings;
  const PayoutRequestsView({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return LiveQuery<List<PayoutRequest>>(
      tables: const ['payout_requests'],
      query: () => Api.payoutRequests(),
      builder: (context, list, loading, error) {
        final items = list ?? const <PayoutRequest>[];
        final pending = items.where((p) => p.status == PayoutStatus.pending).toList();
        final processed = items.where((p) => p.status != PayoutStatus.pending).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
          children: [
            SectionTitle(
              icon: Icons.hourglass_top_outlined,
              text: t.t('payoutRequests'),
              count: pending.length,
            ),
            if (pending.isEmpty)
              EmptyState(icon: Icons.payments_outlined, title: t.t('noPayoutRequests'))
            else
              for (final p in pending)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PayoutRow(request: p, settings: settings, actionable: true),
                ),
            const SizedBox(height: 18),
            SectionTitle(
              icon: Icons.history,
              text: t.t('payoutHistory'),
              count: processed.length,
            ),
            for (final p in processed.take(30))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _PayoutRow(request: p, settings: settings, actionable: false),
              ),
          ],
        );
      },
    );
  }
}

class _PayoutRow extends StatelessWidget {
  final PayoutRequest request;
  final PlatformSettings settings;
  final bool actionable;

  const _PayoutRow({
    required this.request,
    required this.settings,
    required this.actionable,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    return SwiftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                money(request.amount, settings.currency),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
              const Spacer(),
              SwiftBadge(
                label: t.t(switch (request.status) {
                  PayoutStatus.pending => 'payoutStatusPending',
                  PayoutStatus.approved => 'payoutStatusApproved',
                  PayoutStatus.rejected => 'payoutStatusRejected',
                }),
                color: switch (request.status) {
                  PayoutStatus.pending => AppColors.amber500,
                  PayoutStatus.approved => AppColors.success,
                  PayoutStatus.rejected => AppColors.destructive,
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          DetailRow(label: t.t('accountHolder'), value: request.bankAccountHolderSnapshot),
          DetailRow(label: t.t('bankName'), value: request.bankNameSnapshot),
          DetailRow(label: t.t('iban'), value: request.ibanSnapshot),
          DetailRow(label: t.t('requestedOn'), value: formatDate(request.createdAt)),
          if (request.processedAt != null)
            DetailRow(label: t.t('processedOn'), value: formatDate(request.processedAt!)),
          if (request.rejectReason != null && request.rejectReason!.isNotEmpty)
            DetailRow(
              label: t.t('rejectReason'),
              value: request.rejectReason!,
              valueColor: AppColors.destructive,
            ),
          if (actionable) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SwiftButton(
                    label: t.t('rejectPayout'),
                    variant: SwiftButtonVariant.danger,
                    onPressed: () => _reject(context),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SwiftButton(
                    label: t.t('approvePayout'),
                    icon: Icons.check,
                    onPressed: () => _approve(context),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _approve(BuildContext context) async {
    final t = context.i18n;
    try {
      await Api.approvePayout(request.id);
      if (context.mounted) showToast(context, t.t('payoutApproved'), success: true);
    } catch (e) {
      if (context.mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _reject(BuildContext context) async {
    final t = context.i18n;
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => Directionality(
        textDirection: t.dir,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadius)),
          title: Text(t.t('rejectPayout'), style: const TextStyle(fontSize: 16)),
          content: SwiftInput(
            hint: t.t('rejectReasonPlaceholder'),
            controller: controller,
            maxLines: 3,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.t('close')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.destructive),
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: Text(t.t('rejectPayout')),
            ),
          ],
        ),
      ),
    );

    if (reason == null || !context.mounted) return;
    try {
      await Api.rejectPayout(request.id, reason);
      if (context.mounted) showToast(context, t.t('payoutRejected'), success: true);
    } catch (e) {
      if (context.mounted) showToast(context, e.toString(), error: true);
    }
  }
}
