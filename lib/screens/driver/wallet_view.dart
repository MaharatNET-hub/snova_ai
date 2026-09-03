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

/// Port of `WalletView` + `DriverPayoutSection`/`History` in `driver.tsx`.
class WalletView extends StatelessWidget {
  final String driverId;
  final DriverProfile? driver;
  final PlatformSettings settings;
  final List<Order> delivered;
  final VoidCallback onOpenProfile;

  const WalletView({
    super.key,
    required this.driverId,
    required this.driver,
    required this.settings,
    required this.delivered,
    required this.onOpenProfile,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final now = DateTime.now();

    double sum(bool Function(Order) where) => delivered
        .where(where)
        .fold<double>(
          0,
          (n, o) =>
              n + driverEarnings(o.grossFare, settings, bonusApplied: o.bonusApplied),
        );

    final todayTotal = sum((o) =>
        o.deliveredAt != null &&
        o.deliveredAt!.year == now.year &&
        o.deliveredAt!.month == now.month &&
        o.deliveredAt!.day == now.day);
    final monthTotal = sum((o) =>
        o.deliveredAt != null &&
        o.deliveredAt!.year == now.year &&
        o.deliveredAt!.month == now.month);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: [
        _balanceCard(context),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _tile(t.t('today'), money(todayTotal, settings.currency))),
            const SizedBox(width: 10),
            Expanded(child: _tile(t.t('thisMonth'), money(monthTotal, settings.currency))),
            const SizedBox(width: 10),
            Expanded(
              child: _tile(t.t('completedDeliveries'), '${delivered.length}'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        SectionTitle(icon: Icons.payments_outlined, text: t.t('payoutRequests')),
        _PayoutSection(
          driverId: driverId,
          driver: driver,
          settings: settings,
          onOpenProfile: onOpenProfile,
        ),
        const SizedBox(height: 20),
        SectionTitle(
          icon: Icons.receipt_long_outlined,
          text: t.t('completedOrders'),
          count: delivered.length,
        ),
        if (delivered.isEmpty)
          EmptyState(icon: Icons.receipt_long_outlined, title: t.t('noOrders'))
        else
          for (final o in delivered.take(20))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OrderCard(order: o, settings: settings, showEarnings: true),
            ),
      ],
    );
  }

  Widget _balanceCard(BuildContext context) {
    final t = context.i18n;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1565FF), Color(0xFF0B45C4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(kRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 28,
            offset: const Offset(0, 10),
            spreadRadius: -10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                t.t('availableBalance'),
                style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.8)),
              ),
              const Spacer(),
              const Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 18),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            money(driver?.earnings ?? 0, settings.currency),
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${t.t('driverShare')} ${(settings.driverShare * 100).round()}%',
            style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.75)),
          ),
        ],
      ),
    );
  }

  Widget _tile(String label, String value) {
    return SwiftCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 3),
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
}

class _PayoutSection extends StatefulWidget {
  final String driverId;
  final DriverProfile? driver;
  final PlatformSettings settings;
  final VoidCallback onOpenProfile;

  const _PayoutSection({
    required this.driverId,
    required this.driver,
    required this.settings,
    required this.onOpenProfile,
  });

  @override
  State<_PayoutSection> createState() => _PayoutSectionState();
}

class _PayoutSectionState extends State<_PayoutSection> {
  final _amount = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    final t = context.i18n;
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final balance = widget.driver?.earnings ?? 0;

    if ((widget.driver?.iban ?? '').isEmpty) {
      showToast(context, t.t('ibanRequired'), error: true);
      widget.onOpenProfile();
      return;
    }
    if (amount <= 0) {
      showToast(context, t.t('invalidAmount'), error: true);
      return;
    }
    if (amount > balance) {
      showToast(context, t.t('insufficientBalance'), error: true);
      return;
    }

    setState(() => _sending = true);
    try {
      await Api.requestPayout(amount);
      _amount.clear();
      if (mounted) showToast(context, t.t('payoutRequested'), success: true);
    } catch (e) {
      if (mounted) showToast(context, t.t('payoutRequestFailed'), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final hasIban = (widget.driver?.iban ?? '').isNotEmpty;

    return Column(
      children: [
        SwiftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.t('requestPayoutHint'),
                style: const TextStyle(fontSize: 11.5, color: AppColors.mutedForeground),
              ),
              const SizedBox(height: 12),
              if (!hasIban)
                SwiftButton(
                  label: t.t('noIbanOnFile'),
                  icon: Icons.account_balance_outlined,
                  variant: SwiftButtonVariant.tonal,
                  onPressed: widget.onOpenProfile,
                )
              else ...[
                SwiftInput(
                  label: t.t('payoutAmount'),
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  icon: Icons.payments_outlined,
                ),
                const SizedBox(height: 12),
                SwiftButton(
                  label: t.t('submitPayoutRequest'),
                  icon: Icons.north_east,
                  loading: _sending,
                  onPressed: _request,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        LiveQuery<List<PayoutRequest>>(
          tables: const ['payout_requests'],
          dependency: widget.driverId,
          query: () => Api.payoutRequests(driverId: widget.driverId),
          builder: (context, list, loading, error) {
            final items = list ?? const <PayoutRequest>[];
            if (items.isEmpty) {
              return EmptyState(icon: Icons.history, title: t.t('noPayoutRequests'));
            }
            return Column(
              children: [
                for (final p in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SwiftCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  money(p.amount, widget.settings.currency),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${t.t('requestedOn')} ${formatDate(p.createdAt)}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.slate400,
                                  ),
                                ),
                                if (p.rejectReason != null && p.rejectReason!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      p.rejectReason!,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.destructive,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          SwiftBadge(
                            label: t.t(switch (p.status) {
                              PayoutStatus.pending => 'payoutStatusPending',
                              PayoutStatus.approved => 'payoutStatusApproved',
                              PayoutStatus.rejected => 'payoutStatusRejected',
                            }),
                            color: switch (p.status) {
                              PayoutStatus.pending => AppColors.amber500,
                              PayoutStatus.approved => AppColors.success,
                              PayoutStatus.rejected => AppColors.destructive,
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
