import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../models/vehicle.dart';
import '../../services/auth_state.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../shared/notifications_sheet.dart';
import '../shared/profile_editor.dart';
import '../shared/support_sheet.dart';
import 'account_view.dart';
import 'active_orders_view.dart';
import 'available_feed.dart';
import 'wallet_view.dart';

/// The tabs of `src/components/DriverShell.tsx`.
enum DriverTab { available, active, wallet, ratings }

/// Port of `src/routes/_authenticated/driver.tsx`.
class DriverScreen extends StatefulWidget {
  const DriverScreen({super.key});

  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen> {
  DriverTab _tab = DriverTab.available;
  bool _profileOpen = false;
  PlatformSettings _settings = PlatformSettings.defaults;

  @override
  void initState() {
    super.initState();
    Api.platformSettings().then((s) {
      if (mounted) setState(() => _settings = s);
    }).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AppAuth>();
    final t = context.i18n;
    final userId = auth.userId;
    if (userId == null) return const SizedBox.shrink();

    return LiveQuery<DriverProfile?>(
      tables: const ['driver_profiles'],
      dependency: userId,
      query: () => Api.driverProfile(userId),
      builder: (context, driver, driverLoading, _) {
        // A captain who has not been approved yet sees only the waiting state.
        if (driver != null && !driver.isApproved) {
          return Shell(
            background: AppColors.driverBg,
            child: SafeArea(
              child: Column(
                children: [
                  _TopBar(
                    driver: driver,
                    settings: _settings,
                    onNotifications: () => showNotificationsSheet(context, userId),
                    onToggleOnline: null,
                  ),
                  Expanded(
                    child: EmptyState(
                      icon: Icons.hourglass_top_outlined,
                      title: t.t('pendingApproval'),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SwiftButton(
                      label: t.t('signOut'),
                      icon: Icons.logout,
                      variant: SwiftButtonVariant.ghost,
                      onPressed: () async {
                        await context.read<AppAuth>().signOut();
                        if (context.mounted) {
                          Navigator.of(context)
                              .pushNamedAndRemoveUntil('/driver/login', (_) => false);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return LiveQuery<List<Order>>(
          tables: const ['orders'],
          dependency: userId,
          poll: const Duration(seconds: 7),
          query: () => Api.driverOrders(userId),
          builder: (context, orders, loading, error) {
            final list = orders ?? const <Order>[];
            final active = list
                .where((o) => o.driverId == userId && o.isActive)
                .toList();
            final atLimit = active.length >= _settings.maxActiveOrders;
            // At the limit the captain must not see or be alerted about new jobs.
            final available =
                atLimit ? <Order>[] : list.where((o) => o.status == OrderStatus.pending).toList();

            return Shell(
              background: AppColors.driverBg,
              bottomNav: _BottomNav(
                tab: _profileOpen ? null : _tab,
                onTap: (v) => setState(() {
                  _profileOpen = false;
                  _tab = v;
                }),
                activeCount: active.length,
                availableCount: available.length,
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _TopBar(
                      driver: driver,
                      settings: _settings,
                      onNotifications: () => showNotificationsSheet(context, userId),
                      onToggleOnline: driver == null
                          ? null
                          : () async {
                              try {
                                await Api.toggleDriverOnline(userId, !driver.online);
                              } catch (e) {
                                if (context.mounted) {
                                  showToast(context, e.toString(), error: true);
                                }
                              }
                            },
                    ),
                    Expanded(
                      child: _profileOpen
                          ? ProfileEditor(
                              onClose: () => setState(() => _profileOpen = false),
                              onSupport: () => showSupportSheet(context, userId),
                              onSignOut: () async {
                                await context.read<AppAuth>().signOut();
                                if (context.mounted) {
                                  Navigator.of(context)
                                      .pushNamedAndRemoveUntil('/driver/login', (_) => false);
                                }
                              },
                            )
                          : _body(userId, driver, list, available, active, atLimit),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _body(
    String userId,
    DriverProfile? driver,
    List<Order> all,
    List<Order> available,
    List<Order> active,
    bool atLimit,
  ) {
    return switch (_tab) {
      DriverTab.available => AvailableFeed(
          orders: available,
          driver: driver,
          driverId: userId,
          settings: _settings,
          atLimit: atLimit,
          maxActive: _settings.maxActiveOrders,
          trips: all
              .where((o) => o.driverId == userId && o.status == OrderStatus.delivered)
              .length,
        ),
      DriverTab.active =>
        ActiveOrdersView(orders: active, driverId: userId, settings: _settings),
      DriverTab.wallet => WalletView(
          driverId: userId,
          driver: driver,
          settings: _settings,
          delivered: all
              .where((o) => o.driverId == userId && o.status == OrderStatus.delivered)
              .toList(),
          onOpenProfile: () => setState(() => _profileOpen = true),
        ),
      DriverTab.ratings => DriverAccountView(
          driverId: userId,
          driver: driver,
          settings: _settings,
          archived: all
              .where((o) => o.driverId == userId && o.status.isTerminal)
              .toList(),
          onEditProfile: () => setState(() => _profileOpen = true),
        ),
    };
  }
}

class _TopBar extends StatelessWidget {
  final DriverProfile? driver;
  final PlatformSettings settings;
  final VoidCallback onNotifications;
  final VoidCallback? onToggleOnline;

  const _TopBar({
    required this.driver,
    required this.settings,
    required this.onNotifications,
    required this.onToggleOnline,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final online = driver?.online ?? false;
    final v = driver?.vehicleType;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: v?.gradient.linear ??
                  const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF1D4ED8)]),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(v?.icon ?? Icons.two_wheeler, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.t('appName'),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
                ),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: online ? AppColors.success : AppColors.slate400,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      t.t(online ? 'online' : 'offline'),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: online ? AppColors.success : AppColors.slate400,
                      ),
                    ),
                    if (driver != null) ...[
                      const Text(' · ', style: TextStyle(color: AppColors.slate400)),
                      Text(
                        '${driver!.points} ${t.pick(ar: 'نقطة', en: 'pts', ur: 'پوائنٹس')}',
                        style: const TextStyle(fontSize: 10.5, color: AppColors.slate500),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (onToggleOnline != null)
            Switch(
              value: online,
              onChanged: (_) => onToggleOnline!(),
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.success,
            ),
          IconButton(
            onPressed: onNotifications,
            icon: const Icon(Icons.notifications_none, size: 20, color: AppColors.slate500),
          ),
          const LangButton(),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final DriverTab? tab;
  final ValueChanged<DriverTab> onTap;
  final int activeCount;
  final int availableCount;

  const _BottomNav({
    required this.tab,
    required this.onTap,
    required this.activeCount,
    required this.availableCount,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final items = <(DriverTab, IconData, String, int)>[
      (
        DriverTab.available,
        Icons.home_outlined,
        t.pick(ar: 'الرئيسية', en: 'Home', ur: 'ہوم'),
        availableCount
      ),
      (
        DriverTab.active,
        Icons.assignment_outlined,
        t.pick(ar: 'الطلبات', en: 'Orders', ur: 'آرڈرز'),
        activeCount
      ),
      (
        DriverTab.wallet,
        Icons.account_balance_wallet_outlined,
        t.pick(ar: 'محفظتي', en: 'Wallet', ur: 'والٹ'),
        0
      ),
      (
        DriverTab.ratings,
        Icons.person_outline,
        t.pick(ar: 'حسابي', en: 'Account', ur: 'اکاؤنٹ'),
        0
      ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
            children: [
              for (final (key, icon, label, badge) in items)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onTap(key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                icon,
                                size: 21,
                                color: tab == key ? AppColors.indigo600 : AppColors.slate400,
                              ),
                              if (badge > 0)
                                Positioned(
                                  right: -6,
                                  top: -4,
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: AppColors.destructive,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '$badge',
                                      style: const TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          SizedBox(
                            width: double.infinity,
                            child: Text(
                            label,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: tab == key ? AppColors.indigo600 : AppColors.slate400,
                            ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
