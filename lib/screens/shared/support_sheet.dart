import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';

/// Port of `src/components/SupportWidget.tsx` — the in-app help launcher.
void showSupportSheet(BuildContext context, String userId) {
  final t = context.i18n;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => Directionality(
      textDirection: t.dir,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.brand50,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.support_agent, size: 18, color: AppColors.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.t('supportTitle'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        t.t('supportOnline'),
                        style: const TextStyle(fontSize: 11, color: AppColors.success),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SwiftCard(
              color: AppColors.muted,
              border: Border.all(color: Colors.transparent),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.t('supportWelcome'),
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t.t('supportAutoWithin'),
                    style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SupportComposer(userId: userId),
          ],
        ),
      ),
    ),
  );
}

/// The message box that opens a ticket.
class SupportComposer extends StatefulWidget {
  final String userId;
  const SupportComposer({super.key, required this.userId});

  @override
  State<SupportComposer> createState() => _SupportComposerState();
}

class _SupportComposerState extends State<SupportComposer> {
  final _body = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = context.i18n;
    if (_body.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await Api.openSupportTicket(widget.userId, _body.text.trim());
      if (!mounted) return;
      _body.clear();
      Navigator.pop(context);
      showToast(context, t.t('supportRouted'), success: true);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    return Column(
      children: [
        SwiftInput(
          hint: t.t('supportReplyPlaceholder'),
          controller: _body,
          maxLines: 4,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        SwiftButton(
          label: t.t('sendMessage'),
          icon: Icons.send,
          loading: _sending,
          onPressed: _body.text.trim().isEmpty ? null : _send,
        ),
      ],
    );
  }
}

