import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';

/// Port of `src/routes/forgot-password.tsx`.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _sending = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = context.i18n;
    if (_email.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await Api.resetPassword(_email.text.trim(), 'io.supabase.snova://reset-password');
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (mounted && _sent) showToast(context, t.t('resetLinkSent'), success: true);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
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
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(t.isRtl ? Icons.arrow_forward : Icons.arrow_back,
                            color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t.t('resetPassword'),
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t.t('resetPasswordDesc'),
                        style: TextStyle(
                            fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
                      ),
                      const SizedBox(height: 24),
                      if (_sent)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            t.t('resetLinkSent'),
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF6EE7B7)),
                          ),
                        )
                      else ...[
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          decoration: InputDecoration(
                            hintText: t.t('email'),
                            hintStyle:
                                TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
                            prefixIcon: Icon(Icons.mail_outline,
                                size: 18, color: Colors.white.withValues(alpha: 0.4)),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.05),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SwiftButton(
                          label: t.t('sendResetLink'),
                          loading: _sending,
                          onPressed: _send,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFF2563EB)],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Center(
                        child: TextButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: Text(
                            t.t('backToSignIn'),
                            style: TextStyle(
                                fontSize: 12, color: Colors.white.withValues(alpha: 0.7)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
