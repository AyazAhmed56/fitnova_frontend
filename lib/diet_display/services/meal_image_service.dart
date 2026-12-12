import 'dart:convert';

import 'package:http/http.dart' as http;

/// Adds an "imageUrl" to each food item of a generated meal plan.
///
/// Gemini cannot produce working image links, so it supplies a short
/// "imageQuery" and the photo is looked up on Wikimedia Commons. Only the
/// dish name is sent. A missing photo never fails the meal plan.
class MealImageService {
  Future<void> attachImages(Map<String, dynamic> plan) async {
    final days = plan['days'];
    if (days is! Map) return;

    final found = <String, String?>{};
    final deadline = DateTime.now().add(const Duration(seconds: 40));

    for (final day in days.values) {
      final timeline = day is Map ? day['timeline'] : null;
      if (timeline is! List) continue;

      for (final item in timeline) {
        if (item is! Map) continue;

        final query = (item['imageQuery'] ?? '').toString().trim();
        if (query.isEmpty) continue;

        if (!found.containsKey(query)) {
          if (DateTime.now().isAfter(deadline)) return;
          // One request at a time: Wikimedia refuses bursts.
          found[query] = await _search(query);
        }

        final url = found[query];
        if (url != null) item['imageUrl'] = url;
      }
    }
  }

  Future<String?> _search(String query) async {
    final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
      'action': 'query',
      'format': 'json',
      'origin': '*',
      'generator': 'search',
      'gsrsearch': '$query filetype:bitmap',
      'gsrnamespace': '6',
      'gsrlimit': '1',
      'prop': 'imageinfo',
      'iiprop': 'url',
      'iiurlwidth': '500',
    });

    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;

      final pages = jsonDecode(response.body)['query']?['pages'] as Map?;
      final info = (pages?.values.first['imageinfo'] as List?)?.first;
      return info?['thumburl'] as String?;
    } catch (_) {
      return null;
    }
  }
}
