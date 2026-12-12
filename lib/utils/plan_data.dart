/// Read-only helpers for the saved meal plan JSON.
library;

Map<String, dynamic> asMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

/// The plan alternates Day1 and Day2, starting on the day it was generated.
Map<String, dynamic> todayOfMealPlan(Map<String, dynamic>? plan) {
  final days = asMap(plan?['days']);
  final start = DateTime.tryParse('${plan?['generatedAt']}')?.toLocal();
  var index = 1;
  if (start != null) {
    final now = DateTime.now();
    final passed = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;
    index = passed % 2 + 1;
  }
  return asMap(days['Day$index'] ?? days['Day1']);
}

/// Food entries only: water reminders and sleep are not meals.
List<Map<String, dynamic>> mealsOf(Map<String, dynamic> day) {
  final timeline = day['timeline'];
  if (timeline is! List) return [];
  return timeline.map(asMap).where((meal) {
    final type = '${meal['type']}'.toLowerCase();
    return !type.contains('hydration') &&
        !type.contains('water') &&
        !type.contains('sleep');
  }).toList();
}

String mealId(Map<String, dynamic> meal) =>
    'meal:${meal['time']}|${meal['title']}';

/// First number in a value such as "25 g" or "1,800 kcal".
double amount(dynamic value) {
  final match = RegExp(r'\d+(\.\d+)?').firstMatch(
    '${value ?? ''}'.replaceAll(',', ''),
  );
  return match == null ? 0 : double.parse(match[0]!);
}
