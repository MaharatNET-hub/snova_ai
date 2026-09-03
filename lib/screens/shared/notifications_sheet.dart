import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/notifications.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// The notification bell's list, backed by the same `formatNotification`
/// localisation the web app uses.
void showNotificationsSheet(BuildContext context, String userId) {
  final t = context.i18n;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => Directionality(
      textDirection: t.dir,
      child: DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scroll) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: LiveQuery<List<AppNotification>>(
            tables: const ['notifications'],
            dependency: userId,
            query: () => Api.notifications(userId),
            builder: (context, items, loading, error) {
              final list = items ?? const <AppNotification>[];
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                    child: Row(
                      children: [
                        Text(
                          t.t('notifications'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                        ),
                        const Spacer(),
                        if (list.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              await Api.clearAllNotifications(userId);
                            },
                            child: Text(t.t('clearAll'), style: const TextStyle(fontSize: 12)),
                          ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: loading && items == null
                        ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                        : list.isEmpty
                            ? EmptyState(
                                icon: Icons.notifications_none,
                                title: t.t('noNotifications'),
                              )
                            : ListView.separated(
                                controller: scroll,
                                padding: const EdgeInsets.all(16),
                                itemCount: list.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final n = list[i];
                                  final v = formatNotification(n, t.t);
                                  final color = switch (v.tone) {
                                    NotifTone.success => AppColors.success,
                                    NotifTone.warning => AppColors.amber500,
                                    NotifTone.info => AppColors.primary,
                                  };
                                  return SwiftCard(
                                    padding: const EdgeInsets.all(12),
                                    color: n.read ? Colors.white : AppColors.brand50,
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          margin: const EdgeInsets.only(top: 5),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: color,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                v.title,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              if (v.message.isNotEmpty) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                  v.message,
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: AppColors.mutedForeground,
                                                    height: 1.35,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          timeAgo(n.createdAt, t),
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: AppColors.slate400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  // Opening the bell marks the backlog as seen, as in the web app.
  Api.markAllNotificationsRead(userId).catchError((Object _) {});
}
