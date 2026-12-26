import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Must match the Android intent-filter and Supabase Redirect URLs entry.
  static const String googleRedirectUrl =
      'com.example.fitnova://login-callback/';

  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signUp(
      email: email.trim(),
      password: password.trim(),
    );
  }

  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password.trim(),
    );
  }

  /// Starts Google OAuth through Supabase.
  /// The user returns to the app through [googleRedirectUrl].
  Future<bool> signInWithGoogle() async {
    return await _supabase.auth.signInWithOAuth(
      OAuthProvider.google,
      // A browser cannot open the app's custom scheme, so return to the site.
      redirectTo: kIsWeb ? Uri.base.origin : googleRedirectUrl,
    );
  }

  /// Emails a reset link. It opens the app (or the site) in recovery mode.
  Future<void> sendPasswordReset(String email) async {
    await _supabase.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: kIsWeb ? Uri.base.origin : googleRedirectUrl,
    );
    // Lets the site recognise the reset link when it opens in this browser.
    (await SharedPreferences.getInstance()).setBool(resetPendingKey, true);
  }

  static const resetPendingKey = 'password_reset_pending';

  Future<void> setNewPassword(String password) async {
    await _supabase.auth.updateUser(UserAttributes(password: password));
    (await SharedPreferences.getInstance()).remove(resetPendingKey);
  }

  Future<void> logout() async {
    await _supabase.auth.signOut();
  }

  User? get currentUser => _supabase.auth.currentUser;
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;
}
