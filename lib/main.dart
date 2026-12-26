import 'web_setup_stub.dart' if (dart.library.js_interop) 'web_setup_web.dart';
import 'package:fitnova/auth_gate.dart';
import 'package:fitnova/password_reset.dart';
import 'package:fitnova/theme/app_frame.dart';
import 'package:fitnova/theme/app_theme.dart';
// import 'package:dietplan/dashboard.dart';
// import 'package:dietplan/auth_wrapper.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:fitnova/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// import 'package:google_sign_in/google_sign_in.dart';
// import 'package:flutter/foundation.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerWebPlugins();
  await dotenv.load(fileName: ".env");
  await LookController.load();
  await Supabase.initialize(
    url: dotenv.get('SUPABASE_URL'),
    anonKey: dotenv.get('SUPABASE_ANON_KEY'),
  );

  // On the web the reset link reloads the page, so the stream below may have
  // fired before it was listened to. The flag set when the email was
  // requested tells us this load came from that link.
  final prefs = await SharedPreferences.getInstance();
  final url = Uri.base;
  final fromLink =
      kIsWeb &&
      prefs.getBool(AuthService.resetPendingKey) == true &&
      Supabase.instance.client.auth.currentSession != null &&
      (url.queryParameters.containsKey('code') ||
          url.fragment.contains('type=recovery'));

  // A reset link signs the user in briefly; ask for the new password.
  Supabase.instance.client.auth.onAuthStateChange.listen((data) {
    if (data.event == AuthChangeEvent.passwordRecovery) {
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ResetPasswordScreen()),
        (route) => false,
      );
    }
  });

  runApp(MyApp(startWithReset: fromLink));
}

class MyApp extends StatelessWidget {
  final bool startWithReset;
  const MyApp({super.key, this.startWithReset = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLook>(
      valueListenable: LookController.notifier,
      builder: (context, look, _) => MaterialApp(
        // A new key restarts the tree so every screen picks up the new look.
        key: ValueKey(look),
        title: 'FitNova',
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (context, child) => AppFrame(child: child!),
        home: startWithReset ? const ResetPasswordScreen() : const AuthGate(),
      ),
    );
  }
}
