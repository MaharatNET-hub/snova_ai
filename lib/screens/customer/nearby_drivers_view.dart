import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../models/vehicle.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/app_map.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `NearbyDriversView` in `customer.tsx` — the live map home screen
/// with the vehicle filter, captain list and long-press pickup/drop-off picking.
class NearbyDriversView extends StatefulWidget {
  final PlatformSettings settings;
  final VehicleType vehicleFilter;
  final ValueChanged<VehicleType> onVehicleFilterChange;
  final List<Order> orders;
  final VoidCallback onRequest;
  final VoidCallback onTrack;
  final void Function(
    ({String address, double lat, double lng}) pickup,
    ({String address, double lat, double lng}) dropoff,
  ) onPickedLocations;
  final void Function(({String id, String name, VehicleType vehicleType}) driver) onSelectDriver;

  const NearbyDriversView({
    super.key,
    required this.settings,
    required this.vehicleFilter,
    required this.onVehicleFilterChange,
    required this.orders,
    required this.onRequest,
    required this.onTrack,
    required this.onPickedLocations,
    required this.onSelectDriver,
  });

  @override
  State<NearbyDriversView> createState() => _NearbyDriversViewState();
}

class _NearbyDriversViewState extends State<NearbyDriversView> {
  ({double lat, double lng})? _pickup;
  ({double lat, double lng})? _dropoff;

  /// Long-press picks pickup (A) first, then drop-off (B) — same as the web map.
  void _onLongPress(double lat, double lng) {
    setState(() {
      if (_pickup == null) {
        _pickup = (lat: lat, lng: lng);
      } else if (_dropoff == null) {
        _dropoff = (lat: lat, lng: lng);
      } else {
        _pickup = (lat: lat, lng: lng);
        _dropoff = null;
      }
    });
  }

  String _coordLabel(({double lat, double lng}) p) =>
      '${p.lat.toStringAsFixed(5)}, ${p.lng.toStringAsFixed(5)}';

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final active = widget.orders.where((o) => o.isActive).toList();

    return LiveQuery<List<DriverWithProfile>>(
      tables: const ['driver_profiles'],
      poll: const Duration(seconds: 12),
      query: Api.onlineDrivers,
      builder: (context, drivers, loading, error) {
        final all = drivers ?? const <DriverWithProfile>[];
        final filtered =
            all.where((d) => d.driver.vehicleType == widget.vehicleFilter).toList();

        final pins = <MapPin>[
          for (final d in filtered)
            if (d.driver.hasLocation)
              MapPin(
                lat: d.driver.lat!,
                lng: d.driver.lng!,
                vehicle: d.driver.vehicleType,
                label: d.name,
                onTap: () => widget.onSelectDriver(
                  (id: d.driver.userId, name: d.name, vehicleType: d.driver.vehicleType),
                ),
              ),
          if (_pickup != null)
            MapPin(
              lat: _pickup!.lat,
              lng: _pickup!.lng,
              color: AppColors.success,
              icon: Icons.trip_origin,
              label: t.t('pickupPinLabel'),
            ),
          if (_dropoff != null)
            MapPin(
              lat: _dropoff!.lat,
              lng: _dropoff!.lng,
              color: AppColors.destructive,
              icon: Icons.place,
              label: t.t('dropoffPinLabel'),
            ),
        ];

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (active.isNotEmpty) ...[
              _ActiveOrderBanner(
                order: active.first,
                settings: widget.settings,
                onTrack: widget.onTrack,
              ),
              const SizedBox(height: 14),
            ],
            _vehicleChips(),
            const SizedBox(height: 12),
            AppMap(
              pins: pins,
              height: 320,
              onLongPress: _onLongPress,
              center: filtered.isEmpty || !filtered.first.driver.hasLocation
                  ? null
                  : (lat: filtered.first.driver.lat!, lng: filtered.first.driver.lng!),
            ),
            const SizedBox(height: 8),
            Text(
              t.t('pickOnMapHint'),
              style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
            ),
            if (_pickup != null) ...[
              const SizedBox(height: 12),
              _pickedPoints(),
            ],
            const SizedBox(height: 16),
            SwiftButton(
              label: t.t('requestNow'),
              icon: Icons.bolt,
              onPressed: widget.onRequest,
              gradient: widget.vehicleFilter.gradient.linear,
            ),
            const SizedBox(height: 22),
            SectionTitle(
              icon: Icons.two_wheeler,
              text: t.t('nearbyDrivers'),
              count: filtered.length,
            ),
            if (loading && drivers == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (filtered.isEmpty)
              EmptyState(
                icon: Icons.person_search_outlined,
                title: t.t('noDriversNearby'),
                subtitle: t.t('enableLocationHint'),
              )
            else
              for (final d in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _DriverRow(
                    driver: d,
                    onSelect: () => widget.onSelectDriver(
                      (id: d.driver.userId, name: d.name, vehicleType: d.driver.vehicleType),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Widget _vehicleChips() {
    final t = context.i18n;
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: kVehicleTypes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final v = kVehicleTypes[i];
          final active = v == widget.vehicleFilter;
          return GestureDetector(
            onTap: () => widget.onVehicleFilterChange(v),
            child: Container(
              width: 78,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: active ? v.gradient.linear : null,
                color: active ? null : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: active ? Colors.transparent : AppColors.border),
                boxShadow: active ? v.gradient.glow : kShadowSoft,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(v.image, height: 32, fit: BoxFit.contain),
                  const SizedBox(height: 3),
                  Text(
                    t.t(v.labelKey),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : AppColors.slate600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _pickedPoints() {
    final t = context.i18n;
    return SwiftCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          DetailRow(
            label: t.t('pickupPointLabel'),
            value: _coordLabel(_pickup!),
            icon: Icons.trip_origin,
          ),
          if (_dropoff != null)
            DetailRow(
              label: t.t('dropoffPointLabel'),
              value: _coordLabel(_dropoff!),
              icon: Icons.place,
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SwiftButton(
                  label: t.t('cancelPick'),
                  variant: SwiftButtonVariant.ghost,
                  onPressed: () => setState(() {
                    _pickup = null;
                    _dropoff = null;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SwiftButton(
                  label: t.t('useThisAddress'),
                  onPressed: _dropoff == null
                      ? null
                      : () => widget.onPickedLocations(
                            (
                              address: _coordLabel(_pickup!),
                              lat: _pickup!.lat,
                              lng: _pickup!.lng
                            ),
                            (
                              address: _coordLabel(_dropoff!),
                              lat: _dropoff!.lat,
                              lng: _dropoff!.lng
                            ),
                          ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DriverRow extends StatelessWidget {
  final DriverWithProfile driver;
  final VoidCallback onSelect;

  const _DriverRow({required this.driver, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final v = driver.driver.vehicleType;
    return SwiftCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: v.gradient.linear,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(v.icon, color: Colors.white, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  driver.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      t.t(v.labelKey),
                      style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
                    ),
                    if (driver.driver.locationUpdatedAt != null) ...[
                      const Text(' · ', style: TextStyle(color: AppColors.slate400)),
                      Text(
                        timeAgo(driver.driver.locationUpdatedAt!, t),
                        style: const TextStyle(fontSize: 11, color: AppColors.slate400),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          SwiftButton(
            label: t.t('selectThisDriver'),
            expand: false,
            variant: SwiftButtonVariant.tonal,
            onPressed: onSelect,
          ),
        ],
      ),
    );
  }
}

class _ActiveOrderBanner extends StatelessWidget {
  final Order order;
  final PlatformSettings settings;
  final VoidCallback onTrack;

  const _ActiveOrderBanner({
    required this.order,
    required this.settings,
    required this.onTrack,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    return SwiftCard(
      onTap: onTrack,
      color: AppColors.brand50,
      border: Border.all(color: AppColors.brand100),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(statusIcon(order.status), color: statusColor(order.status), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.t('trackYourOrder'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  '${order.orderNumber} · ${t.t(order.status.labelKey)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
                ),
              ],
            ),
          ),
          Icon(
            context.i18n.isRtl ? Icons.chevron_left : Icons.chevron_right,
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }
}
