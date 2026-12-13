import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sends a generateContent request to Gemini.
///
/// Published builds set `GEMINI_PROXY_URL`, so the request goes to our own
/// server, which holds the key and only answers signed-in users. Local builds
/// without it call Google directly with [keyName] from `.env`.
Future<http.Response> postGemini({
  required String purpose,
  required String keyName,
  required String model,
  required String body,
}) {
  const headers = {'Content-Type': 'application/json'};
  final proxy = dotenv.maybeGet('GEMINI_PROXY_URL') ?? '';

  if (proxy.isEmpty) {
    return http.post(
      Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/'
        '$model:generateContent?key=${dotenv.get(keyName)}',
      ),
      headers: headers,
      body: body,
    );
  }

  final token = Supabase.instance.client.auth.currentSession?.accessToken;

  return http.post(
    Uri.parse(proxy),
    headers: {...headers, 'Authorization': 'Bearer ${token ?? ''}'},
    body: jsonEncode({
      'purpose': purpose,
      'model': model,
      'request': jsonDecode(body),
    }),
  );
}
