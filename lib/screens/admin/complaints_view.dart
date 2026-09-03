import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `ComplaintsView` / `ComplaintCard` in `admin.tsx`.
class ComplaintsView extends StatelessWidget {
  const ComplaintsView({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return LiveQuery<List<Complaint>>(
      tables: const ['complaints'],
      query: Api.complaints,
      builder: (context, list, loading, error) {
        final items = list ?? const <Complaint>[];
        if (loading && list == null) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (items.isEmpty) {
          return EmptyState(icon: Icons.verified_outlined, title: t.t('noComplaints'));
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) => _ComplaintCard(complaint: items[i]),
        );
      },
    );
  }
}

class _ComplaintCard extends StatefulWidget {
  final Complaint complaint;
  const _ComplaintCard({required this.complaint});

  @override
  State<_ComplaintCard> createState() => _ComplaintCardState();
}

class _ComplaintCardState extends State<_ComplaintCard> {
  late final TextEditingController _notes =
      TextEditingController(text: widget.complaint.adminNotes ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  String _statusKey(String s) => switch (s) {
        'reviewing' => 'complaintStatusReviewing',
        'resolved' => 'complaintStatusResolved',
        _ => 'complaintStatusOpen',
      };

  Color _statusColor(String s) => switch (s) {
        'reviewing' => AppColors.amber500,
        'resolved' => AppColors.success,
        _ => AppColors.destructive,
      };

  String _categoryKey(String c) => switch (c) {
        'late' => 'complaintCatLate',
        'damage' => 'complaintCatDamage',
        'behavior' => 'complaintCatBehavior',
        _ => 'complaintCatOther',
      };

  Future<void> _resolve() async {
    final t = context.i18n;
    setState(() => _saving = true);
    try {
      await Api.resolveComplaint(widget.complaint.id, _notes.text.trim());
      if (mounted) showToast(context, t.t('decisionSaved'), success: true);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final c = widget.complaint;

    return SwiftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SwiftBadge(label: t.t(_categoryKey(c.category)), color: AppColors.indigo600),
              const SizedBox(width: 8),
              SwiftBadge(label: t.t(_statusKey(c.status)), color: _statusColor(c.status)),
              const Spacer(),
              Text(
                timeAgo(c.createdAt, t),
                style: const TextStyle(fontSize: 10, color: AppColors.slate400),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(c.description, style: const TextStyle(fontSize: 13, height: 1.45)),
          const SizedBox(height: 14),
          SwiftInput(
            label: t.t('adminNotes'),
            controller: _notes,
            maxLines: 3,
            enabled: c.status != 'resolved',
          ),
          if (c.status != 'resolved') ...[
            const SizedBox(height: 12),
            SwiftButton(
              label: t.t('markResolved'),
              icon: Icons.check_circle_outline,
              loading: _saving,
              onPressed: _resolve,
            ),
          ],
        ],
      ),
    );
  }
}
