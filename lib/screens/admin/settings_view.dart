import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/settings.dart';
import '../../models/vehicle.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';

/// Port of `SettingsView` + `AdminVehiclePricing` + `PackageTypesManager` +
/// `CarWashTypesManager` in `admin.tsx`.
class SettingsView extends StatefulWidget {
  final PlatformSettings settings;
  final Future<void> Function() onSaved;

  const SettingsView({super.key, required this.settings, required this.onSaved});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late final _driverPct = TextEditingController();
  late final _baseFare = TextEditingController();
  late final _perKm = TextEditingController();
  late final _bonusPct = TextEditingController();
  late final _normalPct = TextEditingController();
  late final _bikeMaxKm = TextEditingController();
  late final _maxOrders = TextEditingController();
  late final _pickupMins = TextEditingController();
  late final _minPerKm = TextEditingController();
  late final _speedPoints = TextEditingController();

  bool _challengeOn = true;
  bool _saving = false;

  late Map<VehicleType, VehiclePricing> _pricing;
  late List<String> _packageTypes;
  late List<CarWashService> _carwashServices;

  @override
  void initState() {
    super.initState();
    _hydrate();
  }

  @override
  void didUpdateWidget(covariant SettingsView old) {
    super.didUpdateWidget(old);
    if (old.settings != widget.settings) _hydrate();
  }

  void _hydrate() {
    final s = widget.settings;
    _driverPct.text = (s.driverShare * 100).round().toString();
    _baseFare.text = _fmt(s.baseFare);
    _perKm.text = _fmt(s.perKm);
    _bonusPct.text = (s.concurrentBonus * 100).round().toString();
    _normalPct.text = (s.normalDiscount * 100).round().toString();
    _bikeMaxKm.text = _fmt(s.bikeMaxKm);
    _maxOrders.text = '${s.maxActiveOrders}';
    _pickupMins.text = '${s.pickupDeadlineMinutes}';
    _minPerKm.text = _fmt(s.deliveryMinutesPerKm);
    _speedPoints.text = '${s.speedRewardPoints}';
    _challengeOn = s.speedChallengeEnabled;
    _pricing = Map.of(s.vehiclePricing);
    _packageTypes = List.of(s.packageTypes);
    _carwashServices = List.of(s.carwashServices);
  }

  String _fmt(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

  double _num(TextEditingController c, double fallback) =>
      double.tryParse(c.text.trim()) ?? fallback;

  @override
  void dispose() {
    for (final c in [
      _driverPct, _baseFare, _perKm, _bonusPct, _normalPct,
      _bikeMaxKm, _maxOrders, _pickupMins, _minPerKm, _speedPoints,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final t = context.i18n;
    setState(() => _saving = true);
    try {
      // Clamped exactly as the web form does before writing.
      await Api.updatePlatformSettings({
        'driver_share':
            double.parse((_num(_driverPct, 80).clamp(0, 100) / 100).toStringAsFixed(3)),
        'base_fare': _num(_baseFare, 0),
        'per_km': _num(_perKm, 0),
        'concurrent_bonus':
            double.parse((_num(_bonusPct, 0).clamp(0, 100) / 100).toStringAsFixed(3)),
        'normal_discount':
            double.parse((_num(_normalPct, 0).clamp(0, 90) / 100).toStringAsFixed(3)),
        'bike_max_km': _num(_bikeMaxKm, 40).clamp(1, 500),
        'max_active_orders': _num(_maxOrders, 2).round().clamp(1, 10),
        'pickup_deadline_minutes': _num(_pickupMins, 30).round().clamp(1, 480),
        'delivery_minutes_per_km': _num(_minPerKm, 1).clamp(0.1, 60),
        'speed_reward_points': _num(_speedPoints, 0).round().clamp(0, 1000),
        'speed_challenge_enabled': _challengeOn,
        'package_types': _packageTypes,
        'carwash_services': _carwashServices.map((s) => s.toJson()).toList(),
        'vehicle_pricing': {
          for (final e in _pricing.entries) e.key.dbValue: e.value.toJson(),
        },
      });
      await widget.onSaved();
      if (mounted) showToast(context, t.t('settingsSaved'), success: true);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final driverPct = _num(_driverPct, 80).clamp(0, 100).round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
      children: [
        SwiftCard(
          color: const Color(0xFFFFFBEB),
          border: Border.all(color: const Color(0xFFFDE68A)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.settings_outlined, size: 15, color: AppColors.amber500),
                  const SizedBox(width: 6),
                  Text(
                    t.t('platformSettings').toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mutedForeground,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _bigStat(t.t('driverShare'), '$driverPct%')),
                  const SizedBox(width: 10),
                  Expanded(child: _bigStat(t.t('commission'), '${100 - driverPct}%')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _field('${t.t('driverShare')} (%)', _driverPct, hint: t.t('driverShareHint')),
        _field('${t.t('base')} (${widget.settings.currency})', _baseFare),
        _field('${t.t('perKm')} (${widget.settings.currency})', _perKm),
        _field('${t.t('concurrentBonus')} (%)', _bonusPct, hint: t.t('concurrentBonusHint')),
        _field(
          t.pick(
            ar: 'خصم التوصيل العادي (%)',
            en: 'Normal delivery discount (%)',
            ur: 'عام ڈیلیوری رعایت (%)',
          ),
          _normalPct,
          hint: t.pick(
            ar: 'نسبة الخصم المطبقة تلقائياً على السعر والعمولة للطلبات العادية.',
            en: 'Discount applied automatically to fare and commission for normal orders.',
            ur: 'عام آرڈرز کے کرایہ اور کمیشن پر خودکار رعایت۔',
          ),
        ),
        const SizedBox(height: 8),
        SwiftCard(
          color: const Color(0xFFF0FDF4),
          border: Border.all(color: const Color(0xFFBBF7D0)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.pick(
                        ar: 'نظام تحدي الوقت والنقاط',
                        en: 'Time challenge & points',
                        ur: 'وقت چیلنج اور پوائنٹس',
                      ),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900),
                    ),
                  ),
                  Switch(
                    value: _challengeOn,
                    onChanged: (v) => setState(() => _challengeOn = v),
                    activeTrackColor: AppColors.success,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                t.pick(
                  ar: 'عند التشغيل يبدأ عداد الاستلام لحظة قبول الطلب، ويُحتسب وقت التسليم من المسافة، وتُمنح النقاط تلقائياً عند الإنجاز قبل الوقت.',
                  en: 'When on, the pickup timer starts at accept, the delivery timer comes from the distance, and points are granted automatically for finishing early.',
                  ur: 'آن ہونے پر پک اپ ٹائمر قبولیت پر شروع ہوتا ہے اور جلد مکمل کرنے پر پوائنٹس ملتے ہیں۔',
                ),
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.45,
                  color: AppColors.mutedForeground,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _field(
          t.pick(
            ar: 'مدة الوصول للاستلام (دقيقة)',
            en: 'Pickup time limit (minutes)',
            ur: 'پک اپ وقت کی حد (منٹ)',
          ),
          _pickupMins,
        ),
        _field(
          t.pick(
            ar: 'دقائق لكل كيلومتر للتسليم',
            en: 'Delivery minutes per km',
            ur: 'فی کلومیٹر ڈیلیوری منٹ',
          ),
          _minPerKm,
        ),
        _field(
          t.pick(ar: 'نقاط السرعة', en: 'Speed reward points', ur: 'اسپیڈ پوائنٹس'),
          _speedPoints,
        ),
        _field(
          t.pick(
            ar: 'أقصى عدد طلبات نشطة',
            en: 'Max active orders per captain',
            ur: 'زیادہ سے زیادہ فعال آرڈرز',
          ),
          _maxOrders,
        ),
        _field(
          t.pick(
            ar: 'أقصى مسافة للدراجة (كم)',
            en: 'Max bike distance (km)',
            ur: 'بائیک کی زیادہ سے زیادہ مسافت',
          ),
          _bikeMaxKm,
        ),
        const SizedBox(height: 18),
        SectionTitle(icon: Icons.directions_car_outlined, text: t.t('vehicleType')),
        for (final v in VehicleType.values) _vehiclePricingCard(v),
        const SizedBox(height: 18),
        SectionTitle(
          icon: Icons.category_outlined,
          text: t.t('packageDetails'),
          count: _packageTypes.length,
        ),
        _chipEditor(
          items: _packageTypes,
          onRemove: (i) => setState(() => _packageTypes.removeAt(i)),
          onAdd: (v) => setState(() => _packageTypes.add(v)),
        ),
        const SizedBox(height: 18),
        SectionTitle(
          icon: Icons.local_car_wash_outlined,
          text: t.t('vehicleCarwash'),
          count: _carwashServices.length,
        ),
        for (var i = 0; i < _carwashServices.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SwiftCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _carwashServices[i].name,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  SizedBox(
                    width: 80,
                    child: TextFormField(
                      initialValue: _fmt(_carwashServices[i].price),
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      ),
                      onChanged: (v) => _carwashServices[i] = CarWashService(
                        _carwashServices[i].name,
                        double.tryParse(v) ?? _carwashServices[i].price,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _carwashServices.removeAt(i)),
                    icon: const Icon(Icons.close, size: 17, color: AppColors.destructive),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 22),
        SwiftButton(
          label: t.t('saveSettings'),
          icon: Icons.save_outlined,
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }

  Widget _bigStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: AppColors.mutedForeground,
            ),
          ),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController c, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwiftInput(
            label: label,
            controller: c,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
          ),
          if (hint != null) ...[
            const SizedBox(height: 4),
            Text(
              hint,
              style: const TextStyle(
                fontSize: 10.5,
                height: 1.4,
                color: AppColors.mutedForeground,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _vehiclePricingCard(VehicleType v) {
    final t = context.i18n;
    final p = _pricing[v] ?? kDefaultVehiclePricing[v]!;

    Widget cell(String label, double value, void Function(double) set) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9, color: AppColors.slate400),
              ),
              const SizedBox(height: 3),
              TextFormField(
                initialValue: _fmt(value),
                keyboardType: TextInputType.number,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                ),
                onChanged: (raw) {
                  final n = double.tryParse(raw);
                  if (n != null) set(n);
                },
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SwiftCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    gradient: v.gradient.linear,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(v.icon, size: 15, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Text(
                  t.t(v.labelKey),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                cell(t.t('base'), p.baseFare,
                    (n) => _pricing[v] = p.copyWith(baseFare: n)),
                cell(t.t('perKm'), p.perKm, (n) => _pricing[v] = p.copyWith(perKm: n)),
                cell(
                  t.pick(ar: 'الحد الأدنى', en: 'Min', ur: 'کم از کم'),
                  p.minFare,
                  (n) => _pricing[v] = p.copyWith(minFare: n),
                ),
                cell('24h', p.dayFare, (n) => _pricing[v] = p.copyWith(dayFare: n)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipEditor({
    required List<String> items,
    required void Function(int) onRemove,
    required void Function(String) onAdd,
  }) {
    final controller = TextEditingController();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < items.length; i++)
              Chip(
                label: Text(items[i], style: const TextStyle(fontSize: 11)),
                onDeleted: () => onRemove(i),
                deleteIconColor: AppColors.destructive,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: const BorderSide(color: AppColors.border),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                style: const TextStyle(fontSize: 12.5),
                decoration: const InputDecoration(isDense: true),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) onAdd(v.trim());
                  controller.clear();
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) onAdd(controller.text.trim());
                controller.clear();
              },
              icon: const Icon(Icons.add, size: 18),
            ),
          ],
        ),
      ],
    );
  }
}
