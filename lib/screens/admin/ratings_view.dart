import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `RatingsView` in `admin.tsx`.
class AdminRatingsView extends StatelessWidget {
  const AdminRatingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return LiveQuery<List<OrderRating>>(
      tables: const ['order_ratings'],
      query: () => Api.allRatings(),
      builder: (context, list, loading, error) {
        final items = list ?? const <OrderRating>[];
        if (loading && list == null) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (items.isEmpty) {
          return EmptyState(icon: Icons.star_outline, title: t.t('noRatingsYet'));
        }

        final avg = items.map((r) => r.stars).reduce((a, b) => a + b) / items.length;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
          children: [
            SwiftCard(
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        avg.toStringAsFixed(2),
                        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
                      ),
                      StarRow(stars: avg.round()),
                    ],
                  ),
                  const Spacer(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${items.length}',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        t.t('ratingsCount'),
                        style: const TextStyle(fontSize: 10.5, color: AppColors.slate400),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionTitle(
              icon: Icons.star_outline,
              text: t.t('customerRatings'),
              count: items.length,
            ),
            for (final r in items)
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
                            style: const TextStyle(fontSize: 10, color: AppColors.slate400),
                          ),
                        ],
                      ),
                      if (r.comment != null && r.comment!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(r.comment!, style: const TextStyle(fontSize: 12, height: 1.4)),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
