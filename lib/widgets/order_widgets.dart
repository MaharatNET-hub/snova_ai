import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../models/enums.dart';
import '../models/models.dart';
import '../models/settings.dart';
import 'common.dart';

/// Colour language for order statuses, shared by every portal.
Color statusColor(OrderStatus s) => switch (s) {
      OrderStatus.pending => AppColors.amber500,
      OrderStatus.accepted => AppColors.primary,
      OrderStatus.arrivedPickup => AppColors.indigo600,
      OrderStatus.pickedUp => const Color(0xFF8B5CF6),
      OrderStatus.inTransit => AppColors.sky500,
      OrderStatus.delivered => AppColors.success,
      OrderStatus.canceled => AppColors.destructive,
    };

IconData statusIcon(OrderStatus s) => switch (s) {
      OrderStatus.pending => Icons.schedule,
      OrderStatus.accepted => Icons.check_circle_outline,
      OrderStatus.arrivedPickup => Icons.place_outlined,
      OrderStatus.pickedUp => Icons.inventory_2_outlined,
      OrderStatus.inTransit => Icons.local_shipping_outlined,
      OrderStatus.delivered => Icons.task_alt,
      OrderStatus.canceled => Icons.cancel_outlined,
    };

String money(double v, String currency) => '${v.round()} $currency';

/// Relative time using the dictionary's `sAgo` / `mAgo` / `hAgo` / `dAgo`.
String timeAgo(DateTime d, I18n t) {
  final s = DateTime.now().difference(d).inSeconds;
  if (s < 60) return '$s${t.t('sAgo')}';
  if (s < 3600) return '${s ~/ 60}${t.t('mAgo')}';
  if (s < 86400) return '${s ~/ 3600}${t.t('hAgo')}';
  return '${s ~/ 86400}${t.t('dAgo')}';
}

/// Port of `src/components/StatusTracker.tsx` — the five-step progress rail.
class StatusTracker extends StatelessWidget {
  final OrderStatus status;
  const StatusTracker({super.key, required this.status});

  static const _steps = [
    OrderStatus.pending,
    OrderStatus.accepted,
    OrderStatus.pickedUp,
    OrderStatus.inTransit,
    OrderStatus.delivered,
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    // `arrivedPickup` shares the "picked up" node, matching the web tracker.
    final effective = status == OrderStatus.arrivedPickup ? OrderStatus.accepted : status;
    final idx = _steps.indexOf(effective);

    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 3,
                        color: i == 0
                            ? Colors.transparent
                            : (i <= idx ? AppColors.primary : AppColors.slate200),
                      ),
                    ),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= idx ? AppColors.primary : AppColors.slate200,
                      ),
                      child: Icon(
                        i < idx ? Icons.check : Icons.circle,
                        size: i < idx ? 13 : 7,
                        color: Colors.white,
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 3,
                        color: i == _steps.length - 1
                            ? Colors.transparent
                            : (i < idx ? AppColors.primary : AppColors.slate200),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  t.t(_steps[i].labelKey),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    height: 1.1,
                    fontWeight: i <= idx ? FontWeight.w800 : FontWeight.w600,
                    color: i <= idx ? AppColors.primary : AppColors.slate400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Port of `src/components/OrderCard.tsx` — the summary row used in every feed.
class OrderCard extends StatelessWidget {
  final Order order;
  final PlatformSettings settings;
  final VoidCallback? onTap;
  final List<Widget> actions;
  final Widget? footer;
  final bool showEarnings;

  const OrderCard({
    super.key,
    required this.order,
    required this.settings,
    this.onTap,
    this.actions = const [],
    this.footer,
    this.showEarnings = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final amount = showEarnings
        ? driverEarnings(order.grossFare, settings, bonusApplied: order.bonusApplied)
        : order.fare;

    return SwiftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SwiftBadge(
                label: t.t(order.status.labelKey),
                color: statusColor(order.status),
                icon: statusIcon(order.status),
              ),
              const SizedBox(width: 8),
              if (order.isCarWash)
                const SwiftBadge(label: '🧼', color: AppColors.sky500)
              else if (order.priority == DeliveryPriority.day)
                SwiftBadge(label: '24h', color: AppColors.slate500),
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
          const SizedBox(height: 12),
          _leg(Icons.trip_origin, AppColors.success, t.t('pickup'), order.pickup),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 7),
            child: Container(width: 2, height: 14, color: AppColors.slate200),
          ),
          _leg(Icons.place, AppColors.destructive, t.t('dropoff'), order.dropoff),
          if (order.extraStops.isNotEmpty) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 24),
              child: SwiftBadge(
                label: '${t.t('stopsCount')} ${order.extraStops.length}',
                color: AppColors.indigo600,
                icon: Icons.alt_route,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 10),
          Row(
            children: [
              _stat(Icons.straighten, '${order.distanceKm.toStringAsFixed(1)} ${t.t('km')}'),
              const SizedBox(width: 16),
              _stat(Icons.inventory_2_outlined, t.t(order.size.labelKey)),
              const Spacer(),
              Text(
                money(amount, settings.currency),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 10), footer!],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: actions[i]),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _leg(IconData icon, Color color, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate400,
                ),
              ),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.25),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stat(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.slate400),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.slate600,
          ),
        ),
      ],
    );
  }
}

/// Port of `src/components/EscrowCard.tsx` — funds held until the customer
/// confirms delivery, released with a deliberate swipe.
class EscrowCard extends StatelessWidget {
  final Order order;
  final PlatformSettings settings;
  final Future<void> Function() onRelease;

  const EscrowCard({
    super.key,
    required this.order,
    required this.settings,
    required this.onRelease,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final released = order.escrowStatus == 'released';

    return SwiftCard(
      color: released ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
      border: Border.all(color: released ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                released ? Icons.verified_outlined : Icons.lock_outline,
                size: 18,
                color: released ? AppColors.success : AppColors.amber500,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.t('escrowCardTitle'),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
              if (released) SwiftBadge(label: t.t('escrowReleasedBadge'), color: AppColors.success),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            released ? t.t('escrowReleased') : t.t('escrowCardDesc'),
            style: const TextStyle(fontSize: 12, color: AppColors.slate600, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                t.t('escrowHeldAmount'),
                style: const TextStyle(fontSize: 12, color: AppColors.mutedForeground),
              ),
              const Spacer(),
              Text(
                money(order.escrowAmount > 0 ? order.escrowAmount : order.fare, settings.currency),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          if (!released) ...[
            const SizedBox(height: 14),
            SwipeToRelease(label: t.t('swipeToRelease'), onRelease: onRelease),
            const SizedBox(height: 8),
            Text(
              t.t('escrowAutoReleaseHint'),
              style: const TextStyle(fontSize: 10.5, color: AppColors.slate400, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

/// Port of `src/components/SwipeToRelease.tsx` — a deliberate gesture so funds
/// are never released by a stray tap.
class SwipeToRelease extends StatefulWidget {
  final String label;
  final Future<void> Function() onRelease;

  const SwipeToRelease({super.key, required this.label, required this.onRelease});

  @override
  State<SwipeToRelease> createState() => _SwipeToReleaseState();
}

class _SwipeToReleaseState extends State<SwipeToRelease> {
  double _dx = 0;
  bool _busy = false;
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    const knob = 46.0;
    return LayoutBuilder(
      builder: (context, c) {
        final maxDx = (c.maxWidth - knob - 8).clamp(0.0, double.infinity);
        final progress = maxDx == 0 ? 0.0 : (_dx / maxDx).clamp(0.0, 1.0);

        return Container(
          height: 54,
          decoration: BoxDecoration(
            color: AppColors.slate100,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.border),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Center(
                  child: Opacity(
                    opacity: (1 - progress * 1.4).clamp(0.0, 1.0),
                    child: Text(
                      _done ? '' : widget.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.slate500,
                      ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 4 + _dx,
                top: 4,
                child: GestureDetector(
                  onHorizontalDragUpdate: (d) {
                    if (_busy || _done) return;
                    final delta = context.i18n.isRtl ? -d.delta.dx : d.delta.dx;
                    setState(() => _dx = (_dx + delta).clamp(0.0, maxDx));
                  },
                  onHorizontalDragEnd: (_) async {
                    if (_busy || _done) return;
                    if (_dx >= maxDx * 0.85) {
                      setState(() {
                        _dx = maxDx;
                        _busy = true;
                      });
                      try {
                        await widget.onRelease();
                        if (mounted) setState(() => _done = true);
                      } catch (_) {
                        if (mounted) setState(() => _dx = 0);
                      } finally {
                        if (mounted) setState(() => _busy = false);
                      }
                    } else {
                      setState(() => _dx = 0);
                    }
                  },
                  child: Container(
                    width: knob,
                    height: knob,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF10B981), Color(0xFF059669)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.success.withValues(alpha: 0.4),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _busy
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Icon(
                            _done
                                ? Icons.check
                                : (context.i18n.isRtl ? Icons.chevron_left : Icons.chevron_right),
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Star row used by the rating dialog and the captain's ratings history.
class StarRow extends StatelessWidget {
  final int stars;
  final double size;
  final ValueChanged<int>? onChanged;

  const StarRow({super.key, required this.stars, this.size = 18, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: onChanged == null ? null : () => onChanged!(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: Icon(
                i <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                color: i <= stars ? AppColors.amber500 : AppColors.slate200,
              ),
            ),
          ),
      ],
    );
  }
}

String formatDate(DateTime d) => DateFormat('yyyy-MM-dd HH:mm').format(d);
