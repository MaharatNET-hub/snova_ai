import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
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
import 'history_view.dart';
import 'nearby_drivers_view.dart';
import 'new_order_form.dart';
import 'tracking_view.dart';

/// The tabs of `src/components/CustomerShell.tsx`.
enum CustomerTab { map, newOrder, track, history, account }

/// Port of `src/routes/_authenticated/customer.tsx`.
class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key});

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  CustomerTab _tab = CustomerTab.map;
  bool _profileOpen = false;
  PlatformSettings _settings = PlatformSettings.defaults;

  /// Locations picked on the map and handed to the order form, matching the
  /// web app's `pendingLocations` bridge between the two tabs.
  ({String address, double lat, double lng})? _pendingPickup;
  ({String address, double lat, double lng})? _pendingDropoff;
  ({String id, String name, VehicleType vehicleType})? _preferredDriver;
  VehicleType _vehicleFilter = VehicleType.bike;

  @override
  void initState() {
    super.initState();
    Api.platformSettings().then((s) {
      if (mounted) setState(() => _settings = s);
    }).catchError((Object _) {});
  }

  void _goTo(CustomerTab tab) {
    setState(() {
      if (tab == CustomerTab.account) {
        _profileOpen = true;
        return;
      }
      _profileOpen = false;
      _tab = tab;
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AppAuth>();
    final userId = auth.userId;

    if (userId == null) return const SizedBox.shrink();

    return LiveQuery<List<Order>>(
      tables: const ['orders'],
      dependency: userId,
      query: () => Api.customerOrders(userId),
      builder: (context, orders, loading, error) {
        final list = orders ?? const <Order>[];

        return Shell(
          bottomNav: _BottomNav(
            tab: _profileOpen ? CustomerTab.account : _tab,
            onTap: _goTo,
            unread: list.where((o) => o.isActive).length,
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _TopBar(
                  onNotifications: () => showNotificationsSheet(context, userId),
                  onSupport: () => showSupportSheet(context, userId),
                ),
                Expanded(
                  child: _profileOpen
                      ? ProfileEditor(
                          onClose: () => setState(() => _profileOpen = false),
                          onOrders: () => _goTo(CustomerTab.history),
                          onSupport: () => showSupportSheet(context, userId),
                          onSignOut: () async {
                            await context.read<AppAuth>().signOut();
                            if (context.mounted) {
                              Navigator.of(context)
                                  .pushNamedAndRemoveUntil('/customer/login', (_) => false);
                            }
                          },
                        )
                      : _body(list, loading),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _body(List<Order> orders, bool loading) {
    return switch (_tab) {
      CustomerTab.map => NearbyDriversView(
          settings: _settings,
          vehicleFilter: _vehicleFilter,
          onVehicleFilterChange: (v) => setState(() => _vehicleFilter = v),
          orders: orders,
          onRequest: () => _goTo(CustomerTab.newOrder),
          onTrack: () => _goTo(CustomerTab.track),
          onPickedLocations: (pickup, dropoff) {
            setState(() {
              _pendingPickup = pickup;
              _pendingDropoff = dropoff;
              _tab = CustomerTab.newOrder;
            });
          },
          onSelectDriver: (d) {
            setState(() {
              _preferredDriver = d;
              _tab = CustomerTab.newOrder;
            });
            showToast(context, context.tr('preferredDriverToast'), success: true);
          },
        ),
      CustomerTab.newOrder => NewOrderForm(
          settings: _settings,
          selectedVehicle: _vehicleFilter,
          onChangeVehicle: () => _goTo(CustomerTab.map),
          onDone: () => _goTo(CustomerTab.track),
          injectedPickup: _pendingPickup,
          injectedDropoff: _pendingDropoff,
          onConsumeInjected: () => setState(() {
            _pendingPickup = null;
            _pendingDropoff = null;
          }),
          preferredDriver: _preferredDriver,
          onClearPreferredDriver: () => setState(() => _preferredDriver = null),
        ),
      CustomerTab.track => TrackingView(orders: orders, settings: _settings),
      CustomerTab.history => HistoryView(orders: orders, settings: _settings),
      CustomerTab.account => const SizedBox.shrink(),
    };
  }
}

class _TopBar extends StatelessWidget {
  final VoidCallback onNotifications;
  final VoidCallback onSupport;

  const _TopBar({required this.onNotifications, required this.onSupport});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1565FF), Color(0xFF0B45C4)]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.local_shipping_outlined, size: 17, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Text(
            t.t('appName'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
          ),
          const Spacer(),
          IconButton(
            onPressed: onSupport,
            icon: const Icon(Icons.support_agent, size: 20, color: AppColors.slate500),
            tooltip: t.t('supportTitle'),
          ),
          IconButton(
            onPressed: onNotifications,
            icon: const Icon(Icons.notifications_none, size: 20, color: AppColors.slate500),
            tooltip: t.t('notifications'),
          ),
          const LangButton(),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final CustomerTab tab;
  final ValueChanged<CustomerTab> onTap;
  final int unread;

  const _BottomNav({required this.tab, required this.onTap, this.unread = 0});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final items = <(CustomerTab, IconData, String)>[
      (CustomerTab.map, Icons.home_outlined, t.pick(ar: 'الرئيسية', en: 'Home', ur: 'ہوم')),
      (CustomerTab.newOrder, Icons.add_box_outlined, t.t('newOrder')),
      (CustomerTab.track, Icons.local_shipping_outlined, t.pick(ar: 'تتبع', en: 'Track', ur: 'ٹریک')),
      (CustomerTab.account, Icons.person_outline, t.pick(ar: 'حسابي', en: 'Account', ur: 'اکاؤنٹ')),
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
              for (final (key, icon, label) in items)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onTap(key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: 21,
                            color: tab == key ? AppColors.primary : AppColors.slate400,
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
                              color: tab == key ? AppColors.primary : AppColors.slate400,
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
