import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_state.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';

/// Port of `ComplaintDialog` in `customer.tsx`.
void showComplaintDialog(BuildContext context, Order order) {
  showDialog<void>(context: context, builder: (_) => _ComplaintDialog(order: order));
}

class _ComplaintDialog extends StatefulWidget {
  final Order order;
  const _ComplaintDialog({required this.order});

  @override
  State<_ComplaintDialog> createState() => _ComplaintDialogState();
}

class _ComplaintDialogState extends State<_ComplaintDialog> {
  final _description = TextEditingController();
  String _category = 'late';
  bool _saving = false;

  static const _categories = ['late', 'damage', 'behavior', 'other'];

  String _label(String c, I18n t) => switch (c) {
        'late' => t.t('complaintCatLate'),
        'damage' => t.t('complaintCatDamage'),
        'behavior' => t.t('complaintCatBehavior'),
        _ => t.t('complaintCatOther'),
      };

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = context.i18n;
    final customerId = context.read<AppAuth>().userId;
    if (customerId == null || _description.text.trim().isEmpty) return;

    setState(() => _saving = true);
    try {
      await Api.fileComplaint(
        customerId: customerId,
        orderId: widget.order.id,
        driverId: widget.order.driverId,
        category: _category,
        description: _description.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, t.t('complaintSubmitted'), success: true);
    } catch (e) {
      if (mounted) showToast(context, t.t('complaintFailed'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    return Directionality(
      textDirection: t.dir,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadius)),
        title: Text(t.t('complaintTitle'), style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${t.t('complaintOrderNumber')}: ${widget.order.orderNumber}',
                style: const TextStyle(fontSize: 11, color: AppColors.mutedForeground),
              ),
              const SizedBox(height: 14),
              Text(
                t.t('complaintCategory'),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in _categories)
                    ChoiceChip(
                      label: Text(_label(c, t), style: const TextStyle(fontSize: 11)),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                      selectedColor: AppColors.primary,
                      labelStyle: TextStyle(
                        color: _category == c ? Colors.white : AppColors.slate600,
                      ),
                      backgroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                        side: const BorderSide(color: AppColors.border),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SwiftInput(
                label: t.t('complaintDescription'),
                hint: t.t('complaintDescPlaceholder'),
                controller: _description,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t.t('close')),
          ),
          FilledButton(
            onPressed: (_saving || _description.text.trim().isEmpty) ? null : _submit,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(t.t('submitComplaint')),
          ),
        ],
      ),
    );
  }
}
