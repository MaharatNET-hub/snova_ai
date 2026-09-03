import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/settings.dart';
import '../../models/vehicle.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';

/// Port of `src/components/AuthForm.tsx` — one screen serving all three
/// portals, differing only in accent colour and the extra captain fields.
class AuthScreen extends StatefulWidget {
  final AppRole role;
  final bool allowSignup;

  const AuthScreen({super.key, required this.role, this.allowSignup = true});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _nationalId = TextEditingController();
  final _license = TextEditingController();
  final _vehicle = TextEditingController();

  bool _signup = false;
  bool _submitting = false;
  bool _acceptedTerms = false;
  VehicleType _vehicleType = VehicleType.bike;
  PlatformSettings _settings = PlatformSettings.defaults;

  @override
  void initState() {
    super.initState();
    Api.platformSettings().then((s) {
      if (mounted) setState(() => _settings = s);
    }).catchError((Object _) {
      // Settings are only needed for the terms link; defaults are fine.
    });
  }

  @override
  void dispose() {
    for (final c in [_email, _password, _fullName, _phone, _nationalId, _license, _vehicle]) {
      c.dispose();
    }
    super.dispose();
  }

  ({IconData icon, List<Color> accent}) get _meta => switch (widget.role) {
        AppRole.customer => (
            icon: Icons.inventory_2_outlined,
            accent: [const Color(0xFF6366F1), const Color(0xFF2563EB)]
          ),
        AppRole.driver => (
            icon: Icons.two_wheeler,
            accent: [const Color(0xFF10B981), const Color(0xFF0D9488)]
          ),
        AppRole.admin => (
            icon: Icons.shield_outlined,
            accent: [const Color(0xFFF59E0B), const Color(0xFFEA580C)]
          ),
      };

  Future<void> _submit() async {
    final t = context.i18n;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_signup && widget.role == AppRole.customer && !_acceptedTerms) {
      showToast(context, t.t('mustAcceptTerms'), error: true);
      return;
    }

    setState(() => _submitting = true);
    try {
      if (_signup) {
        await Api.signUp(
          email: _email.text.trim(),
          password: _password.text,
          fullName: _fullName.text.trim(),
          phone: _phone.text.trim(),
          role: widget.role,
          termsAcceptedAt: _acceptedTerms ? DateTime.now() : null,
          termsPdfUrlSnapshot: _settings.termsPdfUrl,
          vehicle: _vehicle.text.trim(),
          vehicleType: _vehicleType,
          nationalId: _nationalId.text.trim(),
          licenseNumber: _license.text.trim(),
        );
        if (mounted) showToast(context, t.t('orderPlaced'), success: true);
      } else {
        await Api.signIn(_email.text.trim(), _password.text);
      }
    } catch (e) {
      if (mounted) showToast(context, _message(e), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _message(Object e) {
    final s = e.toString();
    return s.replaceFirst('AuthApiException(message: ', '').replaceAll(RegExp(r'[,)].*$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final meta = _meta;
    final isDriver = widget.role == AppRole.driver;

    return Directionality(
      textDirection: t.dir,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF020617), Color(0xFF0F172A), Color(0xFF1E1B4B)],
            ),
          ),
          child: SafeArea(
            child: Align(
              // Top-aligned like the web form; centring leaves a dead gap.
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: kShellMaxWidth),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(meta),
                        const SizedBox(height: 32),
                        _roleChip(meta),
                        const SizedBox(height: 16),
                        Text(
                          _signup ? t.t('createYourAccount') : t.t('welcomeBack'),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          t.t('tagline'),
                          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
                        ),
                        const SizedBox(height: 26),
                        if (_signup) ...[
                          _field(Icons.person_outline, t.t('fullName'), _fullName),
                          const SizedBox(height: 10),
                          _field(Icons.phone_outlined, t.t('phoneNumber'), _phone,
                              keyboard: TextInputType.phone),
                          const SizedBox(height: 10),
                        ],
                        _field(Icons.mail_outline, t.t('email'), _email,
                            keyboard: TextInputType.emailAddress),
                        const SizedBox(height: 10),
                        _field(Icons.lock_outline, t.t('password'), _password, obscure: true),
                        if (_signup && isDriver) ...[
                          const SizedBox(height: 20),
                          _vehiclePicker(),
                          const SizedBox(height: 12),
                          _field(Icons.badge_outlined, t.t('vehicleType'), _vehicle),
                          const SizedBox(height: 10),
                          _field(Icons.credit_card, t.t('nationalId'), _nationalId),
                          const SizedBox(height: 10),
                          _field(Icons.article_outlined, t.t('licenseNumber'), _license),
                        ],
                        if (!_signup) ...[
                          const SizedBox(height: 10),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () => Navigator.of(context).pushNamed('/forgot-password'),
                              child: Text(
                                t.t('forgotPassword'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF6EE7B7),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (_signup && widget.role == AppRole.customer) ...[
                          const SizedBox(height: 12),
                          _termsCheckbox(),
                        ],
                        const SizedBox(height: 18),
                        _submitButton(),
                        if (widget.allowSignup) ...[
                          const SizedBox(height: 20),
                          Center(
                            child: TextButton(
                              onPressed: () => setState(() => _signup = !_signup),
                              child: Text(
                                _signup
                                    ? '${t.t('alreadyHaveAccount')} ${t.t('signIn')}'
                                    : '${t.t('dontHaveAccount')} ${t.t('signUp')}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.7),
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        _portalLinks(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(({IconData icon, List<Color> accent}) meta) {
    final t = context.i18n;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: meta.accent),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(meta.icon, size: 20, color: Colors.white),
        ),
        const SizedBox(width: 8),
        Text(
          t.t('appName'),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: 0.4,
          ),
        ),
        const Spacer(),
        LangButton(
          color: Colors.white,
          background: Colors.white.withValues(alpha: 0.12),
        ),
      ],
    );
  }

  Widget _roleChip(({IconData icon, List<Color> accent}) meta) {
    final t = context.i18n;
    final key = switch (widget.role) {
      AppRole.customer => 'customer',
      AppRole.driver => 'driver',
      AppRole.admin => 'admin',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: meta.accent),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(meta.icon, size: 13, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            t.t(key).toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    IconData icon,
    String placeholder,
    TextEditingController controller, {
    bool obscure = false,
    TextInputType? keyboard,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      validator: (v) => (v == null || v.trim().isEmpty)
          ? context.i18n.pick(ar: 'مطلوب', en: 'Required', ur: 'ضروری')
          : null,
      decoration: InputDecoration(
        hintText: placeholder,
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
        prefixIcon: Icon(icon, size: 18, color: Colors.white.withValues(alpha: 0.4)),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: _authBorder(Colors.white.withValues(alpha: 0.15)),
        enabledBorder: _authBorder(Colors.white.withValues(alpha: 0.15)),
        focusedBorder: _authBorder(const Color(0xFF34D399).withValues(alpha: 0.6)),
        errorBorder: _authBorder(AppColors.destructive),
        focusedErrorBorder: _authBorder(AppColors.destructive),
        errorStyle: const TextStyle(fontSize: 11),
      ),
    );
  }

  OutlineInputBorder _authBorder(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c),
      );

  Widget _vehiclePicker() {
    final t = context.i18n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.t('vehicleCategory').toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Colors.white.withValues(alpha: 0.7),
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          t.t('vehicleCategoryHint'),
          style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.5)),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kVehicleTypes.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final v = kVehicleTypes[i];
              final active = v == _vehicleType;
              final isTow = v == VehicleType.tow;
              final accent = isTow ? const Color(0xFFF87171) : const Color(0xFF34D399);
              return GestureDetector(
                onTap: () => setState(() => _vehicleType = v),
                child: Container(
                  width: 84,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: active
                        ? accent.withValues(alpha: 0.15)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: active ? accent : Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(v.image, height: 34, fit: BoxFit.contain),
                      const SizedBox(height: 4),
                      Text(
                        t.t(v.labelKey),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _termsCheckbox() {
    final t = context.i18n;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: Checkbox(
              value: _acceptedTerms,
              onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
              activeColor: const Color(0xFF10B981),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${t.t('agreeToTerms')} ',
                  style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.8)),
                ),
                GestureDetector(
                  onTap: () => _showTerms(),
                  child: Text(
                    t.t('termsAndConditions'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF6EE7B7),
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showTerms() {
    final t = context.i18n;
    showDialog<void>(
      context: context,
      builder: (_) => Directionality(
        textDirection: t.dir,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadius)),
          title: Text(t.t('termsAndConditions'), style: const TextStyle(fontSize: 16)),
          content: Text(
            _settings.termsPdfUrl == null
                ? t.pick(
                    ar: 'لم يتم رفع وثيقة الشروط بعد.',
                    en: 'The terms document has not been uploaded yet.',
                    ur: 'شرائط کی دستاویز ابھی اپ لوڈ نہیں کی گئی۔')
                : _settings.termsPdfUrl!,
            style: const TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.t('close')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _submitButton() {
    final t = context.i18n;
    final blocked = _signup && widget.role == AppRole.customer && !_acceptedTerms;
    return SwiftButton(
      label: _signup ? t.t('signUp') : t.t('signIn'),
      icon: t.isRtl ? Icons.arrow_back : Icons.arrow_forward,
      loading: _submitting,
      onPressed: blocked ? null : _submit,
      gradient: const LinearGradient(
        colors: [Color(0xFF10B981), Color(0xFF2563EB)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    );
  }

  Widget _portalLinks() {
    final t = context.i18n;
    final links = <(AppRole, String, String)>[
      (AppRole.customer, 'customer', '/customer/login'),
      (AppRole.driver, 'driver', '/driver/login'),
      (AppRole.admin, 'admin', '/admin/login'),
    ].where((l) => l.$1 != widget.role).toList();

    return Center(
      child: Wrap(
        spacing: 16,
        children: [
          for (final l in links)
            GestureDetector(
              onTap: () => Navigator.of(context).pushReplacementNamed(l.$3),
              child: Text(
                t.t(l.$2),
                style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.5)),
              ),
            ),
        ],
      ),
    );
  }
}
