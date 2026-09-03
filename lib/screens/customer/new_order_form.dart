import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/stops.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/settings.dart';
import '../../models/vehicle.dart';
import '../../services/auth_state.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `NewOrderForm` in `customer.tsx` — a four-step wizard: route,
/// package, recipient, review. Multi-stop and car wash flows included.
class NewOrderForm extends StatefulWidget {
  final PlatformSettings settings;
  final VehicleType selectedVehicle;
  final VoidCallback onChangeVehicle;
  final VoidCallback onDone;
  final ({String address, double lat, double lng})? injectedPickup;
  final ({String address, double lat, double lng})? injectedDropoff;
  final VoidCallback onConsumeInjected;
  final ({String id, String name, VehicleType vehicleType})? preferredDriver;
  final VoidCallback onClearPreferredDriver;

  const NewOrderForm({
    super.key,
    required this.settings,
    required this.selectedVehicle,
    required this.onChangeVehicle,
    required this.onDone,
    this.injectedPickup,
    this.injectedDropoff,
    required this.onConsumeInjected,
    this.preferredDriver,
    required this.onClearPreferredDriver,
  });

  @override
  State<NewOrderForm> createState() => _NewOrderFormState();
}

/// One additional drop-off point in the multi-stop flow.
class _StopDraft {
  final TextEditingController address = TextEditingController();
  final TextEditingController recipientName = TextEditingController();
  final TextEditingController recipientPhone = TextEditingController();
  double? lat;
  double? lng;

  void dispose() {
    address.dispose();
    recipientName.dispose();
    recipientPhone.dispose();
  }
}

class _NewOrderFormState extends State<NewOrderForm> {
  final _pickup = TextEditingController();
  final _dropoff = TextEditingController();
  final _details = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  final List<_StopDraft> _stops = [];

  int _step = 1;
  PackageSize _size = PackageSize.small;
  DeliveryPriority _priority = DeliveryPriority.urgent;
  bool _submitting = false;
  String? _placedNumber;
  String? _carWashService;

  double? _pickupLat, _pickupLng, _dropoffLat, _dropoffLng;

  /// `sizeForVehicleType` — keeps the package size aligned with the vehicle.
  static const Map<VehicleType, PackageSize> _sizeForVehicle = {
    VehicleType.bike: PackageSize.small,
    VehicleType.car: PackageSize.medium,
    VehicleType.van: PackageSize.large,
    VehicleType.tow: PackageSize.tow,
    VehicleType.coldMedium: PackageSize.medium,
    VehicleType.carwash: PackageSize.medium,
  };

  VehicleType get _vehicle => widget.preferredDriver?.vehicleType ?? widget.selectedVehicle;
  bool get _isCarWash => _vehicle == VehicleType.carwash;

  @override
  void initState() {
    super.initState();
    _size = _sizeForVehicle[_vehicle] ?? PackageSize.small;
    _consumeInjected();
  }

  @override
  void didUpdateWidget(covariant NewOrderForm old) {
    super.didUpdateWidget(old);
    if (old.selectedVehicle != widget.selectedVehicle ||
        old.preferredDriver?.vehicleType != widget.preferredDriver?.vehicleType) {
      setState(() => _size = _sizeForVehicle[_vehicle] ?? PackageSize.small);
    }
    _consumeInjected();
  }

  void _consumeInjected() {
    final p = widget.injectedPickup;
    final d = widget.injectedDropoff;
    if (p == null && d == null) return;
    if (p != null) {
      _pickup.text = p.address;
      _pickupLat = p.lat;
      _pickupLng = p.lng;
    }
    if (d != null) {
      _dropoff.text = d.address;
      _dropoffLat = d.lat;
      _dropoffLng = d.lng;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onConsumeInjected());
  }

  @override
  void dispose() {
    for (final c in [_pickup, _dropoff, _details, _name, _phone]) {
      c.dispose();
    }
    for (final s in _stops) {
      s.dispose();
    }
    super.dispose();
  }

  /// Distance across the whole multi-leg route. Real coordinates use the
  /// haversine chain; typed-only addresses fall back to `simulatedDistance`.
  double get _distanceKm {
    final legs = <({double lat, double lng})>[
      if (_pickupLat != null && _pickupLng != null) (lat: _pickupLat!, lng: _pickupLng!),
      if (_dropoffLat != null && _dropoffLng != null) (lat: _dropoffLat!, lng: _dropoffLng!),
      for (final s in _stops)
        if (s.lat != null && s.lng != null) (lat: s.lat!, lng: s.lng!),
    ];

    if (legs.length >= 2) {
      var total = 0.0;
      for (var i = 1; i < legs.length; i++) {
        total += haversineKm(legs[i - 1].lat, legs[i - 1].lng, legs[i].lat, legs[i].lng);
      }
      return (total * 10).round() / 10;
    }

    if (_pickup.text.trim().isEmpty || _dropoff.text.trim().isEmpty) return 0;
    return simulatedDistance(_pickup.text.trim(), _dropoff.text.trim());
  }

  int get _filledStops => _stops.where((s) => s.address.text.trim().length >= 3).length;

  double get _fare {
    if (_isCarWash) {
      final match = widget.settings.carwashServices
          .where((s) => s.name == _carWashService)
          .toList();
      return match.isEmpty ? 0 : match.first.price;
    }
    final d = _distanceKm;
    if (d == 0) return 0;
    return calcMultiStopFare(
      distanceKm: d,
      size: _size,
      settings: widget.settings,
      extraStopCount: _filledStops,
    );
  }

  bool get _canSubmit {
    if (_pickup.text.trim().length < 3) return false;
    if (_isCarWash) return _carWashService != null;
    return _dropoff.text.trim().length >= 3 &&
        _name.text.trim().isNotEmpty &&
        _phone.text.trim().isNotEmpty &&
        _fare > 0;
  }

  Future<void> _submit() async {
    final t = context.i18n;
    final userId = context.read<AppAuth>().userId;
    if (userId == null || !_canSubmit) return;

    setState(() => _submitting = true);
    try {
      final order = await Api.placeOrder(
        customerId: userId,
        pickup: _pickup.text.trim(),
        dropoff: _isCarWash ? _pickup.text.trim() : _dropoff.text.trim(),
        packageDetails: _isCarWash ? (_carWashService ?? '') : _details.text.trim(),
        size: _size,
        recipientName: _name.text.trim(),
        recipientPhone: _phone.text.trim(),
        distanceKm: _isCarWash ? 0 : _distanceKm,
        fare: _fare,
        pickupLat: _pickupLat,
        pickupLng: _pickupLng,
        dropoffLat: _isCarWash ? _pickupLat : _dropoffLat,
        dropoffLng: _isCarWash ? _pickupLng : _dropoffLng,
        requiredVehicleType: _vehicle,
        preferredDriverId: widget.preferredDriver?.id,
        priority: _priority,
        serviceType: _isCarWash ? 'carwash' : 'delivery',
        extraStops: [
          for (final s in _stops)
            if (s.address.text.trim().length >= 3)
              ExtraStop(
                address: s.address.text.trim(),
                lat: s.lat ?? stringToLatLng(s.address.text.trim()).lat,
                lng: s.lng ?? stringToLatLng(s.address.text.trim()).lng,
              ),
        ],
      );

      if (!mounted) return;
      setState(() => _placedNumber = order.orderNumber);
      showToast(context, t.t('orderPlaced'), success: true);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _reset() {
    setState(() {
      _placedNumber = null;
      _step = 1;
      for (final c in [_pickup, _dropoff, _details, _name, _phone]) {
        c.clear();
      }
      _pickupLat = _pickupLng = _dropoffLat = _dropoffLng = null;
      for (final s in _stops) {
        s.dispose();
      }
      _stops.clear();
      _carWashService = null;
    });
    widget.onClearPreferredDriver();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    if (_placedNumber != null) return _successView();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _stepper(),
        const SizedBox(height: 16),
        if (widget.preferredDriver != null) ...[
          _preferredBanner(),
          const SizedBox(height: 12),
        ],
        _vehicleRow(),
        const SizedBox(height: 16),
        if (_step == 1) _routeStep(),
        if (_step == 2) _packageStep(),
        if (_step == 3) _recipientStep(),
        if (_step == 4) _reviewStep(),
        const SizedBox(height: 20),
        Row(
          children: [
            if (_step > 1)
              Expanded(
                child: SwiftButton(
                  label: t.t('back'),
                  variant: SwiftButtonVariant.ghost,
                  onPressed: () => setState(() => _step--),
                ),
              ),
            if (_step > 1) const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: _step < 4
                  ? SwiftButton(
                      label: t.pick(ar: 'التالي', en: 'Next', ur: 'اگلا'),
                      icon: t.isRtl ? Icons.arrow_back : Icons.arrow_forward,
                      onPressed: _stepValid ? () => setState(() => _step++) : null,
                      gradient: _vehicle.gradient.linear,
                    )
                  : SwiftButton(
                      label: t.t('placeOrder'),
                      icon: Icons.check_circle_outline,
                      loading: _submitting,
                      onPressed: _canSubmit ? _submit : null,
                      gradient: _vehicle.gradient.linear,
                    ),
            ),
          ],
        ),
      ],
    );
  }

  bool get _stepValid => switch (_step) {
        1 => _pickup.text.trim().length >= 3 &&
            (_isCarWash || _dropoff.text.trim().length >= 3),
        2 => _isCarWash ? _carWashService != null : true,
        3 => _isCarWash || (_name.text.trim().isNotEmpty && _phone.text.trim().isNotEmpty),
        _ => true,
      };

  Widget _stepper() {
    const labels = 4;
    return Row(
      children: [
        for (var i = 1; i <= labels; i++) ...[
          Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(right: i == labels ? 0 : 5),
              decoration: BoxDecoration(
                color: i <= _step ? AppColors.primary : AppColors.slate200,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _preferredBanner() {
    final t = context.i18n;
    return SwiftCard(
      color: const Color(0xFFF0FDF4),
      border: Border.all(color: const Color(0xFFBBF7D0)),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          const Icon(Icons.person_pin_circle_outlined, size: 18, color: AppColors.success),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.t('preferredDriverBanner'),
                  style: const TextStyle(fontSize: 11, color: AppColors.slate600),
                ),
                Text(
                  widget.preferredDriver!.name,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: widget.onClearPreferredDriver,
            child: Text(t.t('clearPreferredDriver'), style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _vehicleRow() {
    final t = context.i18n;
    return SwiftCard(
      onTap: widget.onChangeVehicle,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Image.asset(_vehicle.image, height: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.t('currentVehicle'),
                  style: const TextStyle(fontSize: 10.5, color: AppColors.slate400),
                ),
                Text(
                  t.t(_vehicle.labelKey),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          Icon(context.i18n.isRtl ? Icons.chevron_left : Icons.chevron_right,
              color: AppColors.slate400),
        ],
      ),
    );
  }

  Widget _routeStep() {
    final t = context.i18n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwiftInput(
          label: t.t('pickup'),
          hint: t.t('pickupAddress'),
          icon: Icons.trip_origin,
          controller: _pickup,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        if (!_isCarWash) ...[
          const SizedBox(height: 14),
          SwiftInput(
            label: t.t('dropoff'),
            hint: t.t('dropoffAddress'),
            icon: Icons.place_outlined,
            controller: _dropoff,
            required: true,
            onChanged: (_) => setState(() {}),
          ),
          for (var i = 0; i < _stops.length; i++) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SwiftInput(
                    label: '${t.t('stopLabel')} ${i + 2}',
                    icon: Icons.alt_route,
                    controller: _stops[i].address,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() {
                    _stops[i].dispose();
                    _stops.removeAt(i);
                  }),
                  icon: const Icon(Icons.close, size: 18, color: AppColors.destructive),
                  tooltip: t.t('removeStop'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          // The web app caps a route at five drop-off points.
          if (_stops.length < 4)
            SwiftButton(
              label: t.t('addStop'),
              icon: Icons.add,
              variant: SwiftButtonVariant.tonal,
              onPressed: () => setState(() => _stops.add(_StopDraft())),
            ),
          if (_filledStops > 0) ...[
            const SizedBox(height: 10),
            DetailRow(
              label: t.t('stopsFee'),
              value: money(stopSurcharge(_filledStops, widget.settings), widget.settings.currency),
            ),
          ],
        ],
      ],
    );
  }

  Widget _packageStep() {
    final t = context.i18n;
    if (_isCarWash) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.t('vehicleCarwash'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          for (final s in widget.settings.carwashServices)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SwiftCard(
                onTap: () => setState(() => _carWashService = s.name),
                padding: const EdgeInsets.all(12),
                color: _carWashService == s.name ? AppColors.brand50 : null,
                border: Border.all(
                  color: _carWashService == s.name ? AppColors.primary : AppColors.border,
                ),
                child: Row(
                  children: [
                    Icon(
                      _carWashService == s.name
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 18,
                      color: _carWashService == s.name ? AppColors.primary : AppColors.slate400,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(s.name,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                    Text(
                      money(s.price, widget.settings.currency),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t.t('size'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in PackageSize.values)
              ChoiceChip(
                label: Text(t.t(s.labelKey)),
                selected: _size == s,
                onSelected: (_) => setState(() => _size = s),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _size == s ? Colors.white : AppColors.slate600,
                ),
                selectedColor: AppColors.primary,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: const BorderSide(color: AppColors.border),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(t.pick(ar: 'الأولوية', en: 'Priority', ur: 'ترجیح'),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final p in DeliveryPriority.values)
              ChoiceChip(
                label: Text(switch (p) {
                  DeliveryPriority.normal => t.pick(ar: 'عادي', en: 'Normal', ur: 'عام'),
                  DeliveryPriority.urgent => t.pick(ar: 'عاجل', en: 'Urgent', ur: 'فوری'),
                  DeliveryPriority.day => t.pick(ar: 'خلال ٢٤ ساعة', en: 'Within 24h', ur: '24 گھنٹے'),
                }),
                selected: _priority == p,
                onSelected: (_) => setState(() => _priority = p),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _priority == p ? Colors.white : AppColors.slate600,
                ),
                selectedColor: AppColors.secondary,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: const BorderSide(color: AppColors.border),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        SwiftInput(
          label: t.t('packageDetails'),
          hint: t.t('deliveryNotes'),
          controller: _details,
          maxLines: 3,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final p in widget.settings.packageTypes)
              ActionChip(
                label: Text(p, style: const TextStyle(fontSize: 11)),
                onPressed: () => setState(() => _details.text = p),
                backgroundColor: AppColors.muted,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: BorderSide.none,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _recipientStep() {
    final t = context.i18n;
    if (_isCarWash) {
      return EmptyState(
        icon: Icons.local_car_wash,
        title: t.t('vehicleCarwash'),
        subtitle: t.t('confirmAddressHint'),
      );
    }
    return Column(
      children: [
        SwiftInput(
          label: t.t('recipientName'),
          icon: Icons.person_outline,
          controller: _name,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        SwiftInput(
          label: t.t('recipientPhone'),
          icon: Icons.phone_outlined,
          controller: _phone,
          keyboardType: TextInputType.phone,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        for (var i = 0; i < _stops.length; i++)
          if (_stops[i].address.text.trim().length >= 3) ...[
            const SizedBox(height: 18),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SwiftBadge(
                label: '${t.t('stopLabel')} ${i + 2}',
                color: AppColors.indigo600,
              ),
            ),
            const SizedBox(height: 8),
            SwiftInput(
              label: t.t('stopRecipientName'),
              controller: _stops[i].recipientName,
            ),
            const SizedBox(height: 10),
            SwiftInput(
              label: t.t('stopRecipientPhone'),
              controller: _stops[i].recipientPhone,
              keyboardType: TextInputType.phone,
            ),
          ],
      ],
    );
  }

  Widget _reviewStep() {
    final t = context.i18n;
    final c = widget.settings.currency;
    return SwiftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.t('receipt'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          DetailRow(label: t.t('pickup'), value: _pickup.text.trim()),
          if (!_isCarWash) DetailRow(label: t.t('dropoff'), value: _dropoff.text.trim()),
          if (_isCarWash && _carWashService != null)
            DetailRow(label: t.t('vehicleCarwash'), value: _carWashService!),
          if (!_isCarWash) ...[
            DetailRow(label: t.t('size'), value: t.t(_size.labelKey)),
            DetailRow(
              label: t.t('distance'),
              value: '${_distanceKm.toStringAsFixed(1)} ${t.t('km')}',
            ),
            if (_filledStops > 0)
              DetailRow(label: t.t('stopsCount'), value: '$_filledStops'),
            DetailRow(label: t.t('recipientName'), value: _name.text.trim()),
            DetailRow(label: t.t('recipientPhone'), value: _phone.text.trim()),
          ],
          const Divider(height: 24),
          Row(
            children: [
              Text(
                t.t('totalPrice'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              Text(
                money(_fare, c),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            t.t('estimatedFare'),
            style: const TextStyle(fontSize: 10.5, color: AppColors.slate400),
          ),
        ],
      ),
    );
  }

  Widget _successView() {
    final t = context.i18n;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
              ),
              child: const Icon(Icons.check_rounded, size: 38, color: Colors.white),
            ),
            const SizedBox(height: 18),
            Text(
              t.t('orderPlaced'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              _placedNumber!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.mutedForeground,
              ),
            ),
            const SizedBox(height: 26),
            SwiftButton(
              label: t.t('trackYourOrder'),
              icon: Icons.local_shipping_outlined,
              onPressed: () {
                _reset();
                widget.onDone();
              },
            ),
            const SizedBox(height: 10),
            SwiftButton(
              label: t.t('newOrder'),
              variant: SwiftButtonVariant.ghost,
              onPressed: _reset,
            ),
          ],
        ),
      ),
    );
  }
}
