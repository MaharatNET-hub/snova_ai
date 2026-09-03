import '../models/models.dart';

/// Tone drives the colour of the toast and the bell row.
enum NotifTone { info, success, warning }

class NotificationView {
  final String title;
  final String message;
  final NotifTone tone;
  const NotificationView(this.title, this.message, this.tone);
}

double _n(Object? v, [double f = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? f;
}

/// Port of `formatNotification` from `src/lib/notifications.ts`. Rows store a
/// `type` + `payload`; the client owns the copy so it renders in the reader's
/// language rather than whatever language the writer used.
NotificationView formatNotification(AppNotification n, String Function(String) t) {
  final p = n.payload;
  final orderNumber = p['order_number'] is String ? p['order_number'] as String : '';

  switch (n.type) {
    case 'order_placed':
      return NotificationView(t('notifOrderPlacedTitle'), t('notifOrderPlacedMsg'), NotifTone.success);

    case 'order_accepted':
      final driver = p['driver_name'] is String ? p['driver_name'] as String : t('driver');
      return NotificationView(
          t('notifAcceptedTitle'), '$driver ${t('notifAcceptedMsg')}', NotifTone.success);

    case 'status_update':
      final status = p['status']?.toString() ?? '';
      final msg = switch (status) {
        'arrivedPickup' => t('notifStatusArrivedPickup'),
        'pickedUp' => t('notifStatusPickedUp'),
        'inTransit' => t('notifStatusInTransit'),
        'delivered' => t('notifStatusDelivered'),
        _ => '',
      };
      return NotificationView(t('notifStatusTitle'), msg,
          status == 'delivered' ? NotifTone.success : NotifTone.info);

    case 'order_canceled':
    case 'order_rejected':
      return NotificationView(t('notifRejectedTitle'), t('notifRejectedMsg'), NotifTone.warning);

    case 'preferred_driver_declined':
      return NotificationView(
          t('notifPreferredDeclinedTitle'), t('notifPreferredDeclinedMsg'), NotifTone.warning);

    case 'new_job':
      return NotificationView(
        t('notifNewJobTitle'),
        orderNumber.isNotEmpty ? '${t('notifNewJobMsg')} · $orderNumber' : t('notifNewJobMsg'),
        NotifTone.info,
      );

    case 'escrow_held':
      return NotificationView(t('notifEscrowHeldTitle'), t('notifEscrowHeldMsg'), NotifTone.success);
    case 'escrow_reminder':
      return NotificationView(
          t('notifEscrowReminderTitle'), t('notifEscrowReminderMsg'), NotifTone.warning);
    case 'escrow_released':
      return NotificationView(
          t('notifEscrowReleasedTitle'), t('notifEscrowReleasedMsg'), NotifTone.success);
    case 'escrow_released_customer':
      return NotificationView(t('notifEscrowReleasedCustomerTitle'),
          t('notifEscrowReleasedCustomerMsg'), NotifTone.success);

    case 'payout_requested':
      return NotificationView(
          t('notifPayoutRequestedTitle'), t('notifPayoutRequestedMsg'), NotifTone.info);
    case 'payout_approved':
      return NotificationView(
          t('notifPayoutApprovedTitle'), t('notifPayoutApprovedMsg'), NotifTone.success);
    case 'payout_rejected':
      final reason = p['reason'] is String && (p['reason'] as String).isNotEmpty
          ? ' — ${p['reason']}'
          : '';
      return NotificationView(
          t('notifPayoutRejectedTitle'), '${t('notifPayoutRejectedMsg')}$reason', NotifTone.warning);

    case 'reward_candidate':
      final driver = p['driver_name'] is String ? p['driver_name'] as String : t('driver');
      return NotificationView(
          t('notifRewardCandidateTitle'), '$driver — ${t('notifRewardCandidateMsg')}', NotifTone.info);

    case 'reward_granted':
      return NotificationView(t('notifRewardGrantedTitle'),
          '${t('notifRewardGrantedMsg')} +${_n(p['amount']).round()}', NotifTone.success);

    case 'referral_pending_reward':
      final min = _n(p['min_order_amount'], 100).round();
      return NotificationView(
        t('notifReferralPendingTitle'),
        '+${_n(p['amount']).round()} — ${t('notifReferralPendingMsg')} $min',
        NotifTone.info,
      );

    case 'referral_discount_granted':
      final percent = _n(p['percent'], 20).round();
      final orders = _n(p['orders'], 5).round();
      return NotificationView('${t('notifReferralDiscountTitle')} $percent%',
          '${t('notifReferralDiscountMsg')} $orders', NotifTone.success);

    case 'referral_reward':
      return NotificationView(t('notifReferralRewardTitle'),
          '${t('notifReferralRewardMsg')} +${_n(p['amount']).round()}', NotifTone.success);

    case 'speed_points':
      final pts = _n(p['points'], 10).round();
      final stage = p['stage']?.toString() ?? '';
      final suffix = orderNumber.isNotEmpty ? ' · $orderNumber' : '';
      return NotificationView(
        '${t('notifSpeedPointsTitle')} +$pts',
        '${stage == 'pickup' ? t('notifSpeedPointsPickup') : t('notifSpeedPointsDelivery')}$suffix',
        NotifTone.success,
      );

    default:
      return NotificationView(n.type, p.toString(), NotifTone.info);
  }
}
