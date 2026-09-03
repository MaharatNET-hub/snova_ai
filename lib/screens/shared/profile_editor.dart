import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/models.dart';
import '../../models/vehicle.dart';
import '../../services/auth_state.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';

/// Port of `src/components/ProfileEditor.tsx` — the account pane shared by the
/// customer and captain portals.
class ProfileEditor extends StatefulWidget {
  final VoidCallback onClose;
  final VoidCallback? onOrders;
  final VoidCallback? onSupport;
  final Future<void> Function() onSignOut;

  const ProfileEditor({
    super.key,
    required this.onClose,
    this.onOrders,
    this.onSupport,
    required this.onSignOut,
  });

  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _iban = TextEditingController();
  final _bankName = TextEditingController();
  final _accountHolder = TextEditingController();

  Profile? _profile;
  DriverProfile? _driver;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AppAuth>();
    final uid = auth.userId;
    if (uid == null) return;
    try {
      final profile = await Api.profile(uid);
      final driver =
          auth.roles.contains(AppRole.driver) ? await Api.driverProfile(uid) : null;
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _driver = driver;
        _name.text = profile?.fullName ?? '';
        _phone.text = profile?.phone ?? '';
        _iban.text = driver?.iban ?? '';
        _bankName.text = driver?.bankName ?? '';
        _accountHolder.text = driver?.bankAccountHolder ?? '';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _iban, _bankName, _accountHolder]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final t = context.i18n;
    final uid = context.read<AppAuth>().userId;
    if (uid == null) return;

    setState(() => _saving = true);
    try {
      await Api.updateProfile(uid, {
        'full_name': _name.text.trim(),
        'phone': _phone.text.trim(),
      });
      if (_driver != null) {
        await Api.updateDriverProfile(uid, {
          'iban': _iban.text.trim(),
          'bank_name': _bankName.text.trim(),
          'bank_account_holder': _accountHolder.text.trim(),
        });
      }
      if (mounted) showToast(context, t.t('profileUpdated'), success: true);
    } catch (_) {
      if (mounted) showToast(context, t.t('profileUpdateFailed'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final auth = context.watch<AppAuth>();

    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primary,
              child: Text(
                _profile?.initial ?? '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _profile?.fullName.isNotEmpty == true
                        ? _profile!.fullName
                        : t.t('myAccount'),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    auth.user?.email ?? '',
                    style: const TextStyle(fontSize: 12, color: AppColors.mutedForeground),
                  ),
                ],
              ),
            ),
            const LangButton(),
          ],
        ),
        const SizedBox(height: 22),
        SectionTitle(icon: Icons.person_outline, text: t.t('editProfile')),
        SwiftCard(
          child: Column(
            children: [
              SwiftInput(label: t.t('fullName'), controller: _name),
              const SizedBox(height: 12),
              SwiftInput(
                label: t.t('phoneNumber'),
                controller: _phone,
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),
        if (_driver != null) ...[
          const SizedBox(height: 18),
          SectionTitle(icon: Icons.account_balance_outlined, text: t.t('bankDetails')),
          SwiftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.t('bankDetailsHint'),
                  style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
                ),
                const SizedBox(height: 12),
                SwiftInput(
                  label: t.t('iban'),
                  hint: t.t('ibanPlaceholder'),
                  controller: _iban,
                ),
                const SizedBox(height: 12),
                SwiftInput(label: t.t('bankName'), controller: _bankName),
                const SizedBox(height: 12),
                SwiftInput(label: t.t('accountHolder'), controller: _accountHolder),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SwiftCard(
            child: Column(
              children: [
                DetailRow(label: t.t('vehicle'), value: _driver!.vehicle),
                DetailRow(label: t.t('vehicleType'), value: t.t(_driver!.vehicleType.labelKey)),
                DetailRow(label: t.t('nationalId'), value: _driver!.nationalId),
                DetailRow(label: t.t('licenseNo'), value: _driver!.licenseNumber),
                DetailRow(
                  label: t.t('status'),
                  value: t.t(_driver!.status == DriverStatus.approved ? 'approved' : 'pending'),
                  valueColor:
                      _driver!.isApproved ? AppColors.success : AppColors.amber500,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        SwiftButton(
          label: t.t('saveChanges'),
          icon: Icons.check,
          loading: _saving,
          onPressed: _save,
        ),
        const SizedBox(height: 22),
        if (widget.onOrders != null)
          _linkTile(Icons.receipt_long_outlined, t.t('history'), widget.onOrders!),
        if (widget.onSupport != null)
          _linkTile(Icons.support_agent, t.t('supportTitle'), widget.onSupport!),
        _linkTile(Icons.close, t.t('close'), widget.onClose),
        const SizedBox(height: 14),
        SwiftButton(
          label: t.t('signOut'),
          icon: Icons.logout,
          variant: SwiftButtonVariant.danger,
          onPressed: () => widget.onSignOut(),
        ),
      ],
    );
  }

  Widget _linkTile(IconData icon, String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SwiftCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.slate500),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ),
            Icon(
              context.i18n.isRtl ? Icons.chevron_left : Icons.chevron_right,
              size: 18,
              color: AppColors.slate400,
            ),
          ],
        ),
      ),
    );
  }
}
