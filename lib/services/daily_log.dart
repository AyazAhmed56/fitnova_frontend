import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Meals and exercises ticked off today, kept on this device.
class DailyLog {
  static final done = ValueNotifier<Set<String>>({});

  static String get _key {
    final user = Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    return 'done_${user}_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    done.value = (prefs.getStringList(_key) ?? []).toSet();
  }

  static Future<void> toggle(String id) => set(id, !done.value.contains(id));

  static Future<void> set(String id, bool ticked) async {
    final next = {...done.value};
    ticked ? next.add(id) : next.remove(id);
    done.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next.toList());
  }
}
