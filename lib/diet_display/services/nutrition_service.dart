import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/nutrition_food.dart';

class NutritionService {
  // Use the same Railway URL as your FitNova AI backend.
  // Change only this one line if your deployment URL changes.
  static const String baseUrl =
      'https://fitnova-backend-6a7l.onrender.com';

  /// The free hosting plan puts the server to sleep when idle, and the first
  /// request then takes up to a minute. Pinging it early wakes it up.
  static void warmUp() {
    http
        .get(Uri.parse('$baseUrl/nutrition/suggestions'))
        .timeout(const Duration(seconds: 90))
        .then((_) {}, onError: (_) {});
  }

  Future<NutritionSearchResponse> searchNutrition(
    String query, {
    int limit = 20,
  }) async {
    final cleaned = query.trim();

    if (cleaned.isEmpty) {
      throw Exception('Please enter a nutrition to search.');
    }

    final uri = Uri.parse(
      '$baseUrl/nutrition/search',
    ).replace(
      queryParameters: {
        'query': cleaned,
        'limit': '$limit',
      },
    );

    // Retry while the server wakes up instead of failing the first search.
    http.Response? response;
    Object? lastError;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        response = await http
            .get(uri, headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 60));
        if (response.statusCode < 500) break;
      } on TimeoutException catch (e) {
        lastError = e;
      } catch (e) {
        lastError = e;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    if (response == null) {
      throw Exception(
        'The nutrition service is not responding. Please try again in a moment.',
      );
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      final decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        throw Exception('Invalid nutrition response.');
      }

      return NutritionSearchResponse.fromJson(
        Map<String, dynamic>.from(decoded),
      );
    }

    String message = 'Nutrition search failed.';

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
    } catch (_) {
      // Keep default error.
    }

    throw Exception(
      '$message (${response.statusCode})',
    );
  }

  Future<List<Map<String, dynamic>>> getSuggestions() async {
    final uri = Uri.parse('$baseUrl/nutrition/suggestions');

    final response = await http
        .get(
          uri,
          headers: const {
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      final decoded = jsonDecode(response.body);

      if (decoded is! List) {
        return const [];
      }

      return decoded
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
          )
          .toList();
    }

    return const [];
  }
}
