import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/enums.dart';
import 'supabase_service.dart';

/// Port of `src/lib/auth.tsx` — session plus the user's roles, which live in a
/// separate `user_roles` table rather than on the JWT.
class AppAuth extends ChangeNotifier {
  Session? _session;
  List<AppRole> _roles = const [];
  bool _loading = true;
  StreamSubscription<dynamic>? _sub;

  Session? get session => _session;
  User? get user => _session?.user;
  String? get userId => _session?.user.id;
  bool get loading => _loading;
  List<AppRole> get roles => _roles;
  bool get isAdmin => _roles.contains(AppRole.admin);
  bool get isSignedIn => _session != null;

  /// Admin wins, then driver, then customer — same precedence as the web app.
  AppRole? get primaryRole {
    if (_roles.contains(AppRole.admin)) return AppRole.admin;
    if (_roles.contains(AppRole.driver)) return AppRole.driver;
    if (_roles.contains(AppRole.customer)) return AppRole.customer;
    return null;
  }

  Future<void> init() async {
    _sub = Api.auth.onAuthStateChange.listen((data) async {
      _session = data.session;
      switch (data.event) {
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.signedOut:
        case AuthChangeEvent.userUpdated:
          await _loadRoles(_session?.user.id);
        default:
          notifyListeners();
      }
    });

    _session = Api.auth.currentSession;
    await _loadRoles(_session?.user.id);
    _loading = false;
    notifyListeners();
  }

  Future<void> _loadRoles(String? uid) async {
    if (uid == null) {
      _roles = const [];
    } else {
      try {
        _roles = await Api.loadRoles(uid);
      } catch (_) {
        _roles = const [];
      }
    }
    notifyListeners();
  }

  Future<void> refresh() => _loadRoles(_session?.user.id);

  Future<void> signOut() async {
    // Drop protected UI immediately; a slow network must never make the
    // logout button feel unresponsive.
    _session = null;
    _roles = const [];
    notifyListeners();
    try {
      await Api.signOut();
    } catch (e) {
      debugPrint('Local sign-out cleanup failed: $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
