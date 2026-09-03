import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_state.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `RatingModal` in `customer.tsx`.
void showRatingDialog(BuildContext context, {required Order order, required String driverId}) {
  showDialog<void>(
    context: context,
    builder: (_) => _RatingDialog(order: order, driverId: driverId),
  );
}

class _RatingDialog extends StatefulWidget {
  final Order order;
  final String driverId;
  const _RatingDialog({required this.order, required this.driverId});

  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  int _stars = 5;
  final _comment = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = context.i18n;
    final customerId = context.read<AppAuth>().userId;
    if (customerId == null) return;

    setState(() => _saving = true);
    try {
      await Api.rateOrder(
        orderId: widget.order.id,
        driverId: widget.driverId,
        customerId: customerId,
        stars: _stars,
        comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, t.t('ratingSaved'), success: true);
    } catch (e) {
      if (mounted) showToast(context, t.t('ratingFailed'), error: true);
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
        title: Text(t.t('rateDelivery'), style: const TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.t('rateDeliveryHint'),
              style: const TextStyle(fontSize: 12, color: AppColors.mutedForeground),
            ),
            const SizedBox(height: 16),
            Center(
              child: StarRow(
                stars: _stars,
                size: 34,
                onChanged: (v) => setState(() => _stars = v),
              ),
            ),
            const SizedBox(height: 18),
            SwiftInput(
              label: t.t('optionalComment'),
              controller: _comment,
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t.t('close')),
          ),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(t.t('submitRating')),
          ),
        ],
      ),
    );
  }
}
