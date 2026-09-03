import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/vehicle.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';

/// Port of `DriversView` in `admin.tsx` — approve, suspend and inspect captains.
class DriversView extends StatefulWidget {
  const DriversView({super.key});

  @override
  State<DriversView> createState() => _DriversViewState();
}

class _DriversViewState extends State<DriversView> {
  String _search = '';

  /// `normalizeSearch` — fold case and strip Arabic diacritics so a query in
  /// either script matches.
  String _norm(String v) => v
      .toLowerCase()
      .replaceAll(RegExp(r'[ً-ْ]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .trim();

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return LiveQuery<List<DriverWithProfile>>(
      tables: const ['driver_profiles', 'profiles'],
      query: Api.driversWithProfiles,
      builder: (context, drivers, loading, error) {
        final all = drivers ?? const <DriverWithProfile>[];
        final q = _norm(_search);
        final list = q.isEmpty
            ? all
            : all
                .where((d) =>
                    _norm(d.name).contains(q) ||
                    _norm(d.phone).contains(q) ||
                    _norm(d.driver.vehicle).contains(q))
                .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
          children: [
            SwiftInput(
              hint: t.t('driver'),
              icon: Icons.search,
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 12),
            SectionTitle(icon: Icons.two_wheeler, text: t.t('driver'), count: list.length),
            if (loading && drivers == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (list.isEmpty)
              EmptyState(icon: Icons.person_search_outlined, title: t.t('noDriversNearby'))
            else
              for (final d in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _DriverRow(row: d),
                ),
          ],
        );
      },
    );
  }
}

class _DriverRow extends StatelessWidget {
  final DriverWithProfile row;
  const _DriverRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final d = row.driver;

    return SwiftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: d.vehicleType.gradient.linear,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(d.vehicleType.icon, size: 19, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      row.phone,
                      style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
                    ),
                  ],
                ),
              ),
              SwiftBadge(
                label: t.t(switch (d.status) {
                  DriverStatus.approved => 'approved',
                  DriverStatus.suspended => 'suspended',
                  DriverStatus.pending => 'pending',
                }),
                color: switch (d.status) {
                  DriverStatus.approved => AppColors.success,
                  DriverStatus.suspended => AppColors.destructive,
                  DriverStatus.pending => AppColors.amber500,
                },
              ),
            ],
          ),
          const Divider(height: 22),
          Row(
            children: [
              Expanded(child: _mini(t.t('vehicle'), d.vehicle)),
              Expanded(child: _mini(t.t('earnings'), '${d.earnings.round()}')),
              Expanded(child: _mini(t.pick(ar: 'نقاط', en: 'Points', ur: 'پوائنٹس'), '${d.points}')),
              Expanded(
                child: _mini(
                  t.t('onlineStatus'),
                  t.t(d.online ? 'online' : 'offline'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (d.status != DriverStatus.approved)
                Expanded(
                  child: SwiftButton(
                    label: t.t('approve'),
                    icon: Icons.check,
                    onPressed: () => _setStatus(context, DriverStatus.approved),
                  ),
                ),
              if (d.status != DriverStatus.approved) const SizedBox(width: 8),
              Expanded(
                child: SwiftButton(
                  label: t.t(d.status == DriverStatus.suspended ? 'approve' : 'suspend'),
                  variant: d.status == DriverStatus.suspended
                      ? SwiftButtonVariant.tonal
                      : SwiftButtonVariant.danger,
                  onPressed: () => _setStatus(
                    context,
                    d.status == DriverStatus.suspended
                        ? DriverStatus.approved
                        : DriverStatus.suspended,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 9.5, color: AppColors.slate400),
        ),
      ],
    );
  }

  Future<void> _setStatus(BuildContext context, DriverStatus status) async {
    try {
      await Api.setDriverStatus(row.driver.userId, status);
    } catch (e) {
      if (context.mounted) showToast(context, e.toString(), error: true);
    }
  }
}

/// Port of `CustomersView` in `admin.tsx`.
class CustomersView extends StatefulWidget {
  const CustomersView({super.key});

  @override
  State<CustomersView> createState() => _CustomersViewState();
}

class _CustomersViewState extends State<CustomersView> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return LiveQuery<List<Profile>>(
      tables: const ['profiles'],
      query: Api.allCustomers,
      builder: (context, profiles, loading, error) {
        final all = profiles ?? const <Profile>[];
        final q = _search.trim().toLowerCase();
        final list = q.isEmpty
            ? all
            : all
                .where((p) =>
                    p.fullName.toLowerCase().contains(q) ||
                    p.phone.contains(q) ||
                    (p.email ?? '').toLowerCase().contains(q))
                .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
          children: [
            SwiftInput(
              hint: t.t('customer'),
              icon: Icons.search,
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 12),
            SectionTitle(icon: Icons.people_outline, text: t.t('customer'), count: list.length),
            if (loading && profiles == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              for (final p in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SwiftCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.brand50,
                          child: Text(
                            p.initial,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.fullName.isEmpty ? '—' : p.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                [p.phone, p.email ?? ''].where((s) => s.isNotEmpty).join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.mutedForeground,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (p.referralBalance > 0)
                          SwiftBadge(
                            label: '${p.referralBalance.round()}',
                            color: AppColors.success,
                            icon: Icons.card_giftcard,
                          ),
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
