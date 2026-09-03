import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/settings.dart';
import '../../services/auth_state.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common.dart';
import 'complaints_view.dart';
import 'dispatch_view.dart';
import 'finance_view.dart';
import 'people_views.dart';
import 'ratings_view.dart';
import 'settings_view.dart';
import 'support_view.dart';

/// The tab set of `src/routes/_authenticated/admin.tsx`.
enum AdminTab {
  dispatch,
  customers,
  drivers,
  finance,
  payouts,
  complaints,
  ratings,
  settings,
  support,
}

/// Port of `AdminPanel` — a wide console rather than the 480px phone shell.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  AdminTab _tab = AdminTab.dispatch;
  PlatformSettings _settings = PlatformSettings.defaults;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final s = await Api.platformSettings();
      if (mounted) setState(() => _settings = s);
    } catch (_) {
      // Defaults keep the console usable if the settings row is unreachable.
    }
  }

  String _label(AdminTab tab, I18n t) => switch (tab) {
        AdminTab.dispatch => '🗺️ ${t.t('liveMap')}',
        AdminTab.customers => '👥 ${t.t('customer')}',
        AdminTab.drivers => '🛵 ${t.t('driver')}',
        AdminTab.finance => t.t('finance'),
        AdminTab.payouts => t.t('payoutRequests'),
        AdminTab.complaints => t.t('complaints'),
        AdminTab.ratings => t.t('ratings'),
        AdminTab.settings => t.t('settings'),
        AdminTab.support => t.t('supportTickets'),
      };

  @override
  Widget build(BuildContext context) {
    final t = context.i18n;
    final auth = context.watch<AppAuth>();

    if (!auth.isAdmin && !auth.loading) {
      return Directionality(
        textDirection: t.dir,
        child: Scaffold(
          body: Center(
            child: EmptyState(icon: Icons.lock_outline, title: t.t('notAnAdmin')),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: t.dir,
      child: Scaffold(
        backgroundColor: AppColors.sky50,
        body: SafeArea(
          child: Column(
            children: [
              _tabBar(t),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: _body(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabBar(I18n t) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.sky100),
        boxShadow: kShadowSoft,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.sky50,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Icon(Icons.shield_outlined, size: 16, color: AppColors.sky600),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tab in AdminTab.values) ...[
                    _chip(_label(tab, t), tab == _tab, () => setState(() => _tab = tab)),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          const LangButton(background: AppColors.sky50, color: AppColors.sky600),
          IconButton(
            tooltip: t.t('signOut'),
            onPressed: () async {
              await context.read<AppAuth>().signOut();
              if (mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/admin/login', (_) => false);
              }
            },
            icon: const Icon(Icons.logout, size: 18, color: AppColors.sky600),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) {
    return Material(
      color: active ? AppColors.sky600 : AppColors.sky50,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : AppColors.sky600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    return switch (_tab) {
      AdminTab.dispatch => DispatchView(settings: _settings),
      AdminTab.customers => const CustomersView(),
      AdminTab.drivers => const DriversView(),
      AdminTab.finance => FinanceView(settings: _settings),
      AdminTab.payouts => PayoutRequestsView(settings: _settings),
      AdminTab.complaints => const ComplaintsView(),
      AdminTab.ratings => const AdminRatingsView(),
      AdminTab.settings => SettingsView(
          settings: _settings,
          onSaved: _loadSettings,
        ),
      AdminTab.support => const AdminSupportView(),
    };
  }
}
