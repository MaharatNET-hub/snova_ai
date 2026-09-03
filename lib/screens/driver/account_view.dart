import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `RatingsAccountView` + `DriverRatingsHistory` + `DriverArchiveSection`
/// in `driver.tsx` — the captain's reputation and archive.
class DriverAccountView extends StatelessWidget {
  final String driverId;
  final DriverProfile? driver;
  final PlatformSettings settings;
  final List<Order> archived;
  final VoidCallback onEditProfile;

  const DriverAccountView({
    super.key,
    required this.driverId,
    required this.driver,
    required this.settings,
    required this.archived,
    required this.onEditProfile,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: [
        LiveQuery<List<OrderRating>>(
          tables: const ['order_ratings'],
          dependency: driverId,
          query: () => Api.driverRatings(driverId),
          builder: (context, ratings, loading, error) {
            final list = ratings ?? const <OrderRating>[];
            final avg = list.isEmpty
                ? 0.0
                : list.map((r) => r.stars).reduce((a, b) => a + b) / list.length;

            return Column(
              children: [
                SwiftCard(
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            list.isEmpty ? '—' : avg.toStringAsFixed(1),
                            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
                          ),
                          StarRow(stars: avg.round()),
                          const SizedBox(height: 4),
                          Text(
                            list.isEmpty
                                ? t.t('noRatingsYet')
                                : '${list.length} ${t.t('basedOnReviews')}',
                            style: const TextStyle(fontSize: 10.5, color: AppColors.slate400),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _pointsChip(context),
                          const SizedBox(height: 10),
                          SwiftButton(
                            label: t.t('editProfile'),
                            expand: false,
                            variant: SwiftButtonVariant.tonal,
                            onPressed: onEditProfile,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SectionTitle(
                  icon: Icons.star_outline,
                  text: t.t('ratingsHistory'),
                  count: list.length,
                ),
                if (list.isEmpty)
                  EmptyState(icon: Icons.star_outline, title: t.t('noRatingsYet'))
                else
                  for (final r in list.take(20))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SwiftCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StarRow(stars: r.stars, size: 15),
                                const Spacer(),
                                Text(
                                  timeAgo(r.createdAt, t),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.slate400,
                                  ),
                                ),
                              ],
                            ),
                            if (r.comment != null && r.comment!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                r.comment!,
                                style: const TextStyle(fontSize: 12, height: 1.4),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        SectionTitle(
          icon: Icons.inventory_2_outlined,
          text: t.t('completedOrders'),
          count: archived.length,
        ),
        if (archived.isEmpty)
          EmptyState(icon: Icons.inventory_2_outlined, title: t.t('noOrders'))
        else
          for (final o in archived.take(20))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OrderCard(order: o, settings: settings, showEarnings: true),
            ),
      ],
    );
  }

  Widget _pointsChip(BuildContext context) {
    final t = context.i18n;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFEA580C)]),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            '${driver?.points ?? 0} ${t.pick(ar: 'نقطة', en: 'pts', ur: 'پوائنٹس')}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
