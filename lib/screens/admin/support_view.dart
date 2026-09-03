import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_state.dart';
import '../../services/live_query.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';

/// Port of `AdminSupportView` in `admin.tsx` — the ticket inbox.
class AdminSupportView extends StatefulWidget {
  const AdminSupportView({super.key});

  @override
  State<AdminSupportView> createState() => _AdminSupportViewState();
}

class _AdminSupportViewState extends State<AdminSupportView> {
  SupportTicket? _selected;

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;

    return LiveQuery<List<SupportTicket>>(
      tables: const ['support_tickets'],
      query: () => Api.supportTickets(),
      builder: (context, tickets, loading, error) {
        final items = tickets ?? const <SupportTicket>[];
        final open = items.where((x) => x.status != 'closed').toList();
        final closed = items.where((x) => x.status == 'closed').toList();

        if (_selected != null) {
          return _TicketThread(
            ticket: _selected!,
            onBack: () => setState(() => _selected = null),
          );
        }

        if (loading && tickets == null) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (items.isEmpty) {
          return EmptyState(icon: Icons.inbox_outlined, title: t.t('supportNoTickets'));
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
          children: [
            SectionTitle(
              icon: Icons.mark_email_unread_outlined,
              text: t.t('supportOpenTickets'),
              count: open.length,
            ),
            for (final x in open) _row(x),
            const SizedBox(height: 16),
            SectionTitle(
              icon: Icons.mark_email_read_outlined,
              text: t.t('supportClosedTickets'),
              count: closed.length,
            ),
            for (final x in closed) _row(x),
          ],
        );
      },
    );
  }

  Widget _row(SupportTicket x) {
    final t = context.i18n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SwiftCard(
        onTap: () => setState(() => _selected = x),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    x.subject.isEmpty ? t.t('supportTitle') : x.subject,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    timeAgo(x.updatedAt, t),
                    style: const TextStyle(fontSize: 10, color: AppColors.slate400),
                  ),
                ],
              ),
            ),
            SwiftBadge(
              label: x.status,
              color: x.status == 'closed' ? AppColors.slate400 : AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketThread extends StatefulWidget {
  final SupportTicket ticket;
  final VoidCallback onBack;

  const _TicketThread({required this.ticket, required this.onBack});

  @override
  State<_TicketThread> createState() => _TicketThreadState();
}

class _TicketThreadState extends State<_TicketThread> {
  final _reply = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final adminId = context.read<AppAuth>().userId;
    if (adminId == null || _reply.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await Api.sendSupportMessage(
        widget.ticket.id,
        adminId,
        _reply.text.trim(),
        fromAdmin: true,
      );
      _reply.clear();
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
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Row(
            children: [
              IconButton(
                onPressed: widget.onBack,
                icon: Icon(t.isRtl ? Icons.arrow_forward : Icons.arrow_back, size: 20),
              ),
              Expanded(
                child: Text(
                  widget.ticket.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await Api.setSupportTicketStatus(
                    widget.ticket.id,
                    widget.ticket.status == 'closed' ? 'open' : 'closed',
                  );
                  widget.onBack();
                },
                child: Text(
                  t.t(widget.ticket.status == 'closed'
                      ? 'supportReopenTicket'
                      : 'supportCloseTicket'),
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LiveQuery<List<SupportMessage>>(
            tables: const ['support_messages'],
            dependency: widget.ticket.id,
            query: () => Api.supportMessages(widget.ticket.id),
            builder: (context, messages, loading, error) {
              final list = messages ?? const <SupportMessage>[];
              if (list.isEmpty) {
                return EmptyState(icon: Icons.forum_outlined, title: t.t('noMessagesYet'));
              }
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final m = list[i];
                  return Align(
                    alignment: m.fromAdmin
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                      constraints: const BoxConstraints(maxWidth: 420),
                      decoration: BoxDecoration(
                        color: m.fromAdmin ? AppColors.primary : AppColors.muted,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        m.body,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: m.fromAdmin ? Colors.white : AppColors.foreground,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _reply,
                  style: const TextStyle(fontSize: 13),
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(hintText: t.t('supportReplyPlaceholder')),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _sending ? null : _send,
                icon: const Icon(Icons.send, size: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
