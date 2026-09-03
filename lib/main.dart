import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/i18n.dart';
import 'core/theme.dart';
import 'models/enums.dart';
import 'screens/admin/admin_screen.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/customer/customer_screen.dart';
import 'screens/driver/driver_screen.dart';
import 'screens/splash_screen.dart';
import 'services/auth_state.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: kSupabaseUrl,
    publishableKey: kSupabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.pkce),
  );

  final i18n = I18n();
  await i18n.load();

  final auth = AppAuth();
  // Kick off session restore without blocking first paint — the splash
  // screen covers the gap the way the web app's loading route does.
  unawaited(auth.init());

  runApp(SnovaApp(i18n: i18n, auth: auth));
}

class SnovaApp extends StatelessWidget {
  final I18n i18n;
  final AppAuth auth;

  const SnovaApp({super.key, required this.i18n, required this.auth});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppAuth>.value(
      value: auth,
      child: I18nScope(
        i18n: i18n,
        child: AnimatedBuilder(
          animation: i18n,
          builder: (context, _) => MaterialApp(
            title: 'Swift Deliver',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            locale: i18n.lang.locale,
            supportedLocales: const [Locale('en'), Locale('ar'), Locale('ur')],
            // Without these, Material widgets have no MaterialLocalizations
            // for ar/ur and every TextField and Tooltip throws at build time.
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => Directionality(
              textDirection: i18n.dir,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const RootRouter(),
            routes: {
              '/customer/login': (_) => const AuthScreen(role: AppRole.customer),
              '/driver/login': (_) => const AuthScreen(role: AppRole.driver),
              '/admin/login': (_) => const AuthScreen(role: AppRole.admin, allowSignup: false),
              '/forgot-password': (_) => const ForgotPasswordScreen(),
              '/customer': (_) => const CustomerScreen(),
              '/driver': (_) => const DriverScreen(),
              '/admin': (_) => const AdminScreen(),
            },
          ),
        ),
      ),
    );
  }
}

/// Port of `src/routes/index.tsx` — send each signed-in user to their portal,
/// and everyone else to the customer login.
class RootRouter extends StatelessWidget {
  const RootRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AppAuth>();

    if (auth.loading) return const SplashScreen();
    if (!auth.isSignedIn) return const AuthScreen(role: AppRole.customer);

    return switch (auth.primaryRole) {
      AppRole.admin => const AdminScreen(),
      AppRole.driver => const DriverScreen(),
      _ => const CustomerScreen(),
    };
  }
}
