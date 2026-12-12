import 'workout_fill.dart';
import 'dart:convert';

import 'package:fitnova/models/user_profile_model.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class WorkoutAIService {
  WorkoutAIService();

  String get workoutApiKey => dotenv.get('GEMINI_API_KEY_WORKOUT');

  static const String _model = 'gemini-2.5-flash';

  static const int _maxOutputTokens = 100000;

  static const Duration _requestTimeout = Duration(minutes: 3);

  final SupabaseClient _supabase = Supabase.instance.client;

  // GENERATE WORKOUT PLAN
  Future<Map<String, dynamic>> generateWorkoutPlan(
    UserProfileModel profile, {
    String request = '',
  }) async {
    final catalog = await _getExerciseCatalog();

    if (catalog.isEmpty) {
      throw Exception(
        'Exercise catalog is empty. '
        'Please check exercise_catalog in Supabase.',
      );
    }

    final catalogNames = catalog
        .map((e) => e['normalized_name'] ?? '')
        .where((e) => e.isNotEmpty)
        .toList();

    final catalogMap = <String, Map<String, String>>{};

    for (final exercise in catalog) {
      final normalized =
          exercise['normalized_name']?.trim().toLowerCase() ?? '';

      if (normalized.isEmpty) {
        continue;
      }

      catalogMap[normalized] = exercise;
    }

    var prompt = _buildPrompt(profile, catalogNames);
    if (request.isNotEmpty) {
      prompt +=
          '\n\nUSER REQUEST FOR THIS PLAN (follow it unless a medical or safety '
          'rule above says otherwise):\n$request';
    }

    var workoutPlan = await _requestPlan(prompt, catalogMap);

    // Ask once more if a training day came back incomplete.
    final problems = _incompleteDays(workoutPlan);
    if (problems.isNotEmpty) {
      try {
        final retry = await _requestPlan(
          '$prompt\n\nYOUR PREVIOUS ANSWER WAS INCOMPLETE: '
          '${problems.join('; ')}. Return the full plan again with this fixed.',
          catalogMap,
        );
        if (_incompleteDays(retry).length < problems.length) {
          workoutPlan = retry;
        }
      } catch (_) {
        // Keep the first valid plan.
      }
    }

    // The AI can still come back short. Fill from the catalog, unless the user
    // has a medical limitation that automatic picks could not respect.
    if (hasMedicalLimit(profile.medical)) {
      if (_incompleteDays(workoutPlan).isNotEmpty) {
        workoutPlan['note'] =
            '${workoutPlan['note'] ?? ''} Some days have fewer exercises '
            'because of your medical notes.';
      }
    } else {
      fillMainExercises(
        workoutPlan,
        catalogMap,
        equipment: '${profile.equipmentPrefer} ${profile.workoutPrefer}',
      );
    }

    _limitMainExercises(workoutPlan);
    completePreparation(workoutPlan);

    // ----------------------------------------------------------
    // Generate substitutes automatically from Supabase.
    // ----------------------------------------------------------

    _generateSubstituteExercises(workoutPlan, catalogMap);

    // ----------------------------------------------------------
    // Add ExerciseDB/Supabase information.
    // ----------------------------------------------------------

    _enrichWorkoutPlan(workoutPlan, catalogMap);

    return workoutPlan;
  }

  static List<Map<String, String>>? _savedCatalog;

  /// Brings a plan saved earlier up to the current rules: enough main
  /// exercises, plus separate warm-up, stretching and cool down. It gives the
  /// same result every time and does not write anything back.
  Future<Map<String, dynamic>> completeSavedPlan(
    Map<String, dynamic> saved,
    UserProfileModel profile,
  ) async {
    final rawDays = saved['days'];
    if (rawDays is! Map) return saved;

    final days = <String, dynamic>{
      for (final entry in rawDays.entries)
        entry.key.toString(): entry.value is Map
            ? Map<String, dynamic>.from(entry.value as Map)
            : entry.value,
    };
    final plan = <String, dynamic>{...saved, 'days': days};

    final short = days.values.any(
      (day) =>
          day is Map &&
          day['restDay'] != true &&
          day['workout'] is List &&
          (day['workout'] as List).length < minimumExercises(day),
    );

    if (short && hasMedicalLimit(profile.medical)) {
      for (final day in days.values) {
        if (day is Map && day['restDay'] != true) {
          day['motivation'] =
              'No exercises were added automatically because your profile '
              'lists: "${profile.medical.trim()}".';
        }
      }
    } else if (short) {
      final catalog = _savedCatalog ??= await _getExerciseCatalog();
      final catalogMap = {
        for (final exercise in catalog) exercise['normalized_name']!: exercise,
      };
      fillMainExercises(
        plan,
        catalogMap,
        equipment: '${profile.equipmentPrefer} ${profile.workoutPrefer}',
      );
      _enrichWorkoutPlan(plan, catalogMap);
    }

    completePreparation(plan);
    return plan;
  }

  Future<Map<String, dynamic>> _requestPlan(
    String prompt,
    Map<String, Map<String, String>> catalogMap,
  ) async {
    final response = await _callGemini(prompt);
    final plan = _parseGeminiResponse(response);

    // Repair catalog-name formatting/alias problems before validation.
    _resolveGeminiCatalogNames(plan, catalogMap);
    _validateWorkoutPlan(plan, catalogMap);

    return plan;
  }

  List<String> _incompleteDays(Map<String, dynamic> plan) {
    final problems = <String>[];

    for (final entry in (plan['days'] as Map).entries) {
      final day = entry.value as Map;
      if (day['restDay'] == true) continue;

      final count = (day['workout'] as List).length;
      final minimum = minimumExercises(day);
      if (count < minimum) {
        problems.add(
          '${entry.key} has only $count main exercises, needs at least $minimum',
        );
      }

      for (final key in const ['warmUp', 'stretching', 'coolDown']) {
        final list = day[key];
        if (list is! List || list.isEmpty) {
          problems.add('${entry.key} has no $key');
        }
      }
    }

    return problems;
  }

  void _limitMainExercises(Map<String, dynamic> plan) {
    for (final value in (plan['days'] as Map).values) {
      final day = value as Map;
      final workout = day['workout'];
      final maximum = isBigDay(day) ? 12 : 8;
      if (workout is List && workout.length > maximum) {
        day['workout'] = workout.sublist(0, maximum);
      }
    }
  }

  // GEMINI REQUEST
  Future<http.Response> _callGemini(String prompt) async {
    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '$_model:generateContent?key=$workoutApiKey',
    );

    http.Response? lastResponse;

    for (int attempt = 1; attempt <= 2; attempt++) {
      try {
        final stopwatch = Stopwatch()..start();

        final response = await http
            .post(
              url,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'contents': [
                  {
                    'parts': [
                      {'text': prompt},
                    ],
                  },
                ],
                'generationConfig': {
                  'temperature': 0.2,
                  'responseMimeType': 'application/json',
                  'maxOutputTokens': _maxOutputTokens,
                },
              }),
            )
            .timeout(_requestTimeout);

        stopwatch.stop();

        print(
          'Workout Gemini attempt '
          '$attempt completed in '
          '${stopwatch.elapsed.inSeconds}s '
          'with status '
          '${response.statusCode}.',
        );

        lastResponse = response;

        if (response.statusCode == 200) {
          return response;
        }

        if (response.statusCode == 429 ||
            response.statusCode == 500 ||
            response.statusCode == 502 ||
            response.statusCode == 503 ||
            response.statusCode == 504) {
          if (attempt < 2) {
            await Future.delayed(const Duration(seconds: 3));

            continue;
          }
        }

        throw Exception(
          'Gemini Error '
          '(${response.statusCode}): '
          '${response.body}',
        );
      } on http.ClientException catch (e) {
        if (attempt == 2) {
          throw Exception('Unable to connect to Gemini.\n$e');
        }

        await Future.delayed(const Duration(seconds: 3));
      } on FormatException catch (e) {
        throw Exception('Invalid Gemini response.\n$e');
      } catch (e) {
        if (e.toString().contains('TimeoutException')) {
          if (attempt == 2) {
            throw Exception(
              'Workout generation timed out '
              'after ${_requestTimeout.inMinutes} '
              'minutes.',
            );
          }

          await Future.delayed(const Duration(seconds: 3));

          continue;
        }

        rethrow;
      }
    }

    throw Exception(
      'Gemini request failed with status '
      '${lastResponse?.statusCode ?? 'unknown'}.',
    );
  }

  // GET EXERCISE CATALOG
  Future<List<Map<String, String>>> _getExerciseCatalog() async {
    try {
      final response = await _supabase
          .from('exercise_catalog')
          .select(
            'exercise_name, '
            'normalized_name, '
            'exercise_db_id, '
            'gif_url, '
            'body_parts, '
            'equipments, '
            'target_muscles, '
            'secondary_muscles, '
            'instructions',
          )
          .order('normalized_name');

      final List<Map<String, String>> catalog = [];

      final Set<String> seen = {};

      for (final row in response) {
        final normalized =
            row['normalized_name']?.toString().trim().toLowerCase() ?? '';

        if (normalized.isEmpty) {
          continue;
        }

        if (seen.contains(normalized)) {
          continue;
        }

        seen.add(normalized);

        catalog.add({
          'normalized_name': normalized,

          'exercise_name': row['exercise_name']?.toString().trim() ?? '',

          'exercise_db_id': row['exercise_db_id']?.toString().trim() ?? '',

          'gif_url': row['gif_url']?.toString().trim() ?? '',

          'body_parts': _encodeCatalogList(row['body_parts']),

          'equipments': _encodeCatalogList(row['equipments']),

          'target_muscles': _encodeCatalogList(row['target_muscles']),

          'secondary_muscles': _encodeCatalogList(row['secondary_muscles']),

          'instructions': _encodeCatalogList(row['instructions']),
        });
      }

      print(
        'Exercise catalog loaded: '
        '${catalog.length}',
      );

      return catalog;
    } catch (e) {
      throw Exception(
        'Failed to load exercise catalog '
        'from Supabase.\n'
        'Error: $e',
      );
    }
  }

  // ENCODE SUPABASE LIST
  String _encodeCatalogList(dynamic value) {
    if (value is List) {
      return jsonEncode(
        value
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(),
      );
    }

    if (value == null) {
      return '[]';
    }

    final text = value.toString().trim();

    if (text.isEmpty) {
      return '[]';
    }

    try {
      final decoded = jsonDecode(text);

      if (decoded is List) {
        return jsonEncode(
          decoded
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(),
        );
      }
    } catch (_) {}

    return jsonEncode(
      text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
    );
  }

  // NORMALIZE EXERCISE NAME
  String _normalizeExerciseName(String value) {
    return value
        .toLowerCase()
        .trim()
        .replaceAll('°', ' degrees ')
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r'[\[\],:/\\-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  // RESOLVE GEMINI EXERCISE NAMES
  void _resolveGeminiCatalogNames(
    Map<String, dynamic> plan,
    Map<String, Map<String, String>> catalog,
  ) {
    final days = plan['days'];

    if (days is! Map) {
      return;
    }

    for (final dayEntry in days.entries) {
      final day = dayEntry.value;

      if (day is! Map) {
        continue;
      }

      final workout = day['workout'];

      if (workout is! List) {
        continue;
      }

      for (final rawExercise in workout) {
        if (rawExercise is! Map) {
          continue;
        }

        final generatedName =
            rawExercise['catalogName']?.toString().trim() ?? '';

        if (generatedName.isEmpty) {
          continue;
        }

        final resolved = _resolveSingleCatalogName(generatedName, catalog);

        if (resolved != null) {
          rawExercise['catalogName'] = resolved;
        }
      }
    }
  }

  // RESOLVE ONE NAME
  String? _resolveSingleCatalogName(
    String generatedName,
    Map<String, Map<String, String>> catalog,
  ) {
    final original = generatedName.trim().toLowerCase();

    if (original.isEmpty) {
      return null;
    }

    // ==========================================================
    // 1. EXACT MATCH
    // ==========================================================

    if (catalog.containsKey(original)) {
      return original;
    }

    // ==========================================================
    // 2. NORMALIZED MATCH
    // ==========================================================

    final normalized = _normalizeExerciseName(original);

    for (final entry in catalog.entries) {
      final candidate = _normalizeExerciseName(entry.key);

      if (candidate == normalized) {
        print(
          'Exercise normalized match: '
          '$generatedName -> ${entry.key}',
        );

        return entry.key;
      }
    }

    // ==========================================================
    // 3. EXPLICIT ALIAS MATCH
    // ==========================================================

    final aliasCandidates = _exerciseAliases(normalized);

    for (final alias in aliasCandidates) {
      final aliasNormalized = _normalizeExerciseName(alias);

      // First check exact catalog key.
      if (catalog.containsKey(aliasNormalized)) {
        print(
          'Exercise alias resolved: '
          '$generatedName -> $aliasNormalized',
        );

        return aliasNormalized;
      }

      // Then compare normalized catalog names.
      for (final entry in catalog.entries) {
        final candidate = _normalizeExerciseName(entry.key);

        if (candidate == aliasNormalized) {
          print(
            'Exercise alias resolved: '
            '$generatedName -> ${entry.key}',
          );

          return entry.key;
        }
      }
    }

    // ==========================================================
    // 4. PREFIX MATCH
    // ==========================================================

    final prefixMatches = <String>[];

    for (final entry in catalog.entries) {
      final candidate = _normalizeExerciseName(entry.key);

      if (candidate.startsWith(normalized)) {
        prefixMatches.add(entry.key);
      }
    }

    if (prefixMatches.length == 1) {
      print(
        'Exercise prefix resolved: '
        '$generatedName -> ${prefixMatches.first}',
      );

      return prefixMatches.first;
    }

    // ==========================================================
    // 5. CONTAINS MATCH
    // ==========================================================

    final containsMatches = <String>[];

    for (final entry in catalog.entries) {
      final candidate = _normalizeExerciseName(entry.key);

      if (candidate.contains(normalized)) {
        containsMatches.add(entry.key);
      }
    }

    if (containsMatches.length == 1) {
      print(
        'Exercise contains resolved: '
        '$generatedName -> ${containsMatches.first}',
      );

      return containsMatches.first;
    }

    // ==========================================================
    // 6. STRONG TOKEN MATCH
    // ==========================================================

    final generatedTokens = normalized
        .split(' ')
        .where((word) => word.length >= 3)
        .toSet();

    if (generatedTokens.isEmpty) {
      return null;
    }

    final scored = <String, double>{};

    for (final entry in catalog.entries) {
      final candidate = _normalizeExerciseName(entry.key);

      final candidateTokens = candidate
          .split(' ')
          .where((word) => word.length >= 3)
          .toSet();

      if (candidateTokens.isEmpty) {
        continue;
      }

      final overlap = generatedTokens.intersection(candidateTokens).length;

      if (overlap == 0) {
        continue;
      }

      double score = overlap.toDouble();

      // Strong bonus if the generated phrase appears
      // inside the catalog name.
      if (candidate.contains(normalized)) {
        score += 3;
      }

      // Strong bonus for exact token count.
      if (candidateTokens.length == generatedTokens.length) {
        score += 1;
      }

      scored[entry.key] = score;
    }

    if (scored.isEmpty) {
      return null;
    }

    final sorted = scored.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final bestScore = sorted.first.value;

    final best = sorted.where((entry) => entry.value == bestScore).toList();

    // Only accept a strong unique result.
    if (best.length == 1 && bestScore >= 3) {
      print(
        'Exercise fuzzy resolved: '
        '$generatedName -> ${best.first.key}',
      );

      return best.first.key;
    }

    print(
      'Could not safely resolve exercise: '
      '$generatedName',
    );

    return null;
  }

  List<String> _exerciseAliases(String normalized) {
    final aliases = <String>[];

    void add(String value) {
      final normalizedValue = _normalizeExerciseName(value);

      if (normalizedValue.isNotEmpty && !aliases.contains(normalizedValue)) {
        aliases.add(normalizedValue);
      }
    }

    // ==========================================================
    // SHOULDER PRESS
    // ==========================================================

    if (normalized == 'dumbbell shoulder press') {
      add('seated dumbbell shoulder press');
      add('dumbbell shoulder press seated');
      add('dumbbell shoulder press (seated)');
    }

    if (normalized == 'seated shoulder press') {
      add('seated dumbbell shoulder press');
      add('dumbbell shoulder press seated');
      add('dumbbell shoulder press (seated)');
    }

    if (normalized == 'shoulder press dumbbell') {
      add('seated dumbbell shoulder press');
      add('dumbbell shoulder press seated');
      add('dumbbell shoulder press (seated)');
    }

    if (normalized == 'dumbbell overhead press') {
      add('seated dumbbell shoulder press');
      add('dumbbell shoulder press seated');
      add('dumbbell shoulder press (seated)');
    }

    // ==========================================================
    // BENCH PRESS
    // ==========================================================

    if (normalized == 'barbell bench press') {
      add('flat bench press - barbell');
      add('flat bench press barbell');
    }

    if (normalized == 'dumbbell bench press') {
      add('flat bench press - dumbbell');
      add('flat bench press dumbbell');
    }

    if (normalized == 'incline barbell bench press') {
      add('incline bench press - barbell');
      add('incline bench press barbell');
    }

    if (normalized == 'incline dumbbell bench press') {
      add('incline bench press - dumbbell');
      add('incline bench press dumbbell');
    }

    // ==========================================================
    // SQUAT
    // ==========================================================

    if (normalized == 'barbell squat') {
      add('barbell full squat');
    }

    // ==========================================================
    // PULL UP
    // ==========================================================

    if (normalized == 'pull up') {
      add('pull-up');
    }

    if (normalized == 'pullup') {
      add('pull-up');
    }

    // ==========================================================
    // PUSH UP
    // ==========================================================

    if (normalized == 'push up') {
      add('push-up');
    }

    if (normalized == 'pushup') {
      add('push-up');
    }

    // ==========================================================
    // BICEPS
    // ==========================================================

    if (normalized == 'hammer curl') {
      add('dumbbell hammer curl');
    }

    if (normalized == 'barbell curl') {
      add('barbell biceps curl');
    }

    // ==========================================================
    // TRICEPS
    // ==========================================================

    if (normalized == 'tricep pushdown') {
      add('triceps pushdown');
      add('cable triceps pushdown');
      add('triceps pressdown');
    }

    if (normalized == 'triceps pushdown') {
      add('tricep pushdown');
      add('cable triceps pushdown');
      add('triceps pressdown');
    }

    // ==========================================================
    // LAT PULLDOWN
    // ==========================================================

    if (normalized == 'lat pulldown') {
      add('cable lat pulldown');
    }

    // ==========================================================
    // ROW
    // ==========================================================

    if (normalized == 'seated row') {
      add('seated cable row');
    }

    // ==========================================================
    // CALF
    // ==========================================================

    if (normalized == 'calf raise') {
      add('standing calf raise');
      add('seated calf raise');
    }

    // ==========================================================
    // HAMSTRING
    // ==========================================================

    if (normalized == 'hamstring curl') {
      add('lying leg curl');
      add('seated leg curl');
    }

    return aliases;
  }

  // KNOWN EXERCISE ALIASES
  String? _knownExerciseAlias(String normalized) {
    const aliases = <String, List<String>>{
      // ==========================================================
      // SHOULDER
      // ==========================================================
      'dumbbell shoulder press': [
        'seated dumbbell shoulder press',
        'dumbbell shoulder press seated',
        'dumbbell shoulder press (seated)',
      ],

      'seated shoulder press': [
        'seated dumbbell shoulder press',
        'dumbbell shoulder press seated',
        'dumbbell shoulder press (seated)',
      ],

      'seated dumbbell press': [
        'seated dumbbell shoulder press',
        'dumbbell shoulder press seated',
        'dumbbell shoulder press (seated)',
      ],

      'dumbbell overhead press': [
        'seated dumbbell shoulder press',
        'dumbbell shoulder press seated',
        'dumbbell shoulder press (seated)',
      ],

      'shoulder press dumbbell': [
        'seated dumbbell shoulder press',
        'dumbbell shoulder press seated',
        'dumbbell shoulder press (seated)',
      ],

      // ==========================================================
      // BENCH PRESS
      // ==========================================================
      'barbell bench press': [
        'flat bench press - barbell',
        'barbell bench press',
      ],

      'dumbbell bench press': [
        'flat bench press - dumbbell',
        'dumbbell bench press',
      ],

      'incline barbell bench press': ['incline bench press - barbell'],

      'incline dumbbell bench press': ['incline bench press - dumbbell'],

      // ==========================================================
      // SQUAT
      // ==========================================================
      'barbell squat': ['barbell full squat', 'barbell squat'],

      'squat': ['barbell full squat', 'barbell squat'],

      // ==========================================================
      // PULL UPS
      // ==========================================================
      'pull up': ['pull-up'],

      'pullup': ['pull-up'],

      // ==========================================================
      // PUSH UPS
      // ==========================================================
      'push up': ['push-up'],

      'pushup': ['push-up'],

      // ==========================================================
      // BICEPS
      // ==========================================================
      'hammer curl': ['dumbbell hammer curl', 'hammer curl'],

      'dumbbell hammer curl': ['dumbbell hammer curl', 'hammer curl'],

      'barbell curl': ['barbell biceps curl', 'barbell curl'],

      'barbell biceps curl': ['barbell biceps curl', 'barbell curl'],

      // ==========================================================
      // TRICEPS
      // ==========================================================
      'tricep pushdown': [
        'triceps pushdown',
        'cable triceps pushdown',
        'triceps pressdown',
      ],

      'triceps pushdown': [
        'triceps pushdown',
        'cable triceps pushdown',
        'triceps pressdown',
      ],

      'triceps pressdown': [
        'triceps pushdown',
        'cable triceps pushdown',
        'triceps pressdown',
      ],

      // ==========================================================
      // LAT PULLDOWN
      // ==========================================================
      'lat pulldown': ['lat pulldown', 'cable lat pulldown'],

      'cable lat pulldown': ['cable lat pulldown', 'lat pulldown'],

      // ==========================================================
      // ROW
      // ==========================================================
      'seated row': ['seated cable row', 'seated row'],

      'seated cable row': ['seated cable row', 'seated row'],

      // ==========================================================
      // CALVES
      // ==========================================================
      'calf raise': ['standing calf raise', 'seated calf raise', 'calf raise'],

      'standing calf raise': ['standing calf raise', 'calf raise'],

      // ==========================================================
      // LEG
      // ==========================================================
      'leg extension': ['leg extension'],

      'hamstring curl': ['lying leg curl', 'seated leg curl', 'leg curl'],
    };

    final candidates = aliases[normalized];

    if (candidates == null) {
      return null;
    }

    for (final candidate in candidates) {
      final candidateNormalized = _normalizeExerciseName(candidate);

      // The alias itself must actually exist in the
      // current Supabase catalog.
      if (candidateNormalized.isNotEmpty) {
        return candidateNormalized;
      }
    }

    return null;
  }

  // PARSE GEMINI RESPONSE
  Map<String, dynamic> _parseGeminiResponse(http.Response response) {
    try {
      final data = Map<String, dynamic>.from(jsonDecode(response.body));

      final candidates = data['candidates'];

      if (candidates is! List || candidates.isEmpty) {
        throw Exception('Gemini returned no candidates.');
      }

      final candidate = candidates.first;

      if (candidate is! Map) {
        throw Exception('Invalid Gemini candidate.');
      }

      final finishReason = candidate['finishReason']?.toString();

      print(
        'Workout Gemini finishReason: '
        '$finishReason',
      );

      if (finishReason == 'MAX_TOKENS') {
        throw Exception(
          'Gemini stopped because the '
          'response reached the output limit. '
          'The workout response was incomplete.',
        );
      }

      final content = candidate['content'];

      if (content is! Map) {
        throw Exception('Gemini response has no content.');
      }

      final parts = content['parts'];

      if (parts is! List || parts.isEmpty) {
        throw Exception('Gemini response has no parts.');
      }

      final buffer = StringBuffer();

      for (final part in parts) {
        if (part is Map && part['text'] != null) {
          buffer.write(part['text'].toString());
        }
      }

      final rawText = buffer.toString().trim();

      if (rawText.isEmpty) {
        throw Exception('Gemini returned an empty workout plan.');
      }

      final cleaned = _cleanJson(rawText);

      dynamic decoded;

      try {
        decoded = jsonDecode(cleaned);
      } catch (e) {
        print(
          'Gemini JSON length: '
          '${cleaned.length}',
        );

        final previewStart = cleaned.length > 300
            ? cleaned.substring(cleaned.length - 300)
            : cleaned;

        print(
          'End of Gemini response:\n'
          '$previewStart',
        );

        rethrow;
      }

      if (decoded is! Map) {
        throw Exception('Gemini returned invalid workout JSON.');
      }

      return Map<String, dynamic>.from(decoded);
    } catch (e) {
      if (e is Exception && e.toString().startsWith('Exception:')) {
        rethrow;
      }

      throw Exception(
        'Could not parse Gemini workout JSON.\n'
        'Error: $e',
      );
    }
  }

  // CLEAN JSON
  String _cleanJson(String text) {
    var cleaned = text.trim();

    if (cleaned.startsWith('```json')) {
      cleaned = cleaned.substring(7);
    } else if (cleaned.startsWith('```')) {
      cleaned = cleaned.substring(3);
    }

    if (cleaned.endsWith('```')) {
      cleaned = cleaned.substring(0, cleaned.length - 3);
    }

    return cleaned.trim();
  }

  // GENERATE SUBSTITUTE EXERCISES
  void _generateSubstituteExercises(
    Map<String, dynamic> plan,
    Map<String, Map<String, String>> catalog,
  ) {
    final days = plan['days'];

    if (days is! Map) {
      return;
    }

    for (final dayEntry in days.entries) {
      final day = dayEntry.value;

      if (day is! Map) {
        continue;
      }

      final workout = day['workout'];

      if (workout is! List) {
        continue;
      }

      for (final rawExercise in workout) {
        if (rawExercise is! Map) {
          continue;
        }

        final mainName = rawExercise['catalogName']?.toString().trim() ?? '';

        if (mainName.isEmpty) {
          continue;
        }

        final mainData = catalog[mainName];

        if (mainData == null) {
          continue;
        }

        final mainTargetMuscles = _decodeList(mainData['target_muscles']);

        final mainBodyParts = _decodeList(mainData['body_parts']);

        final mainEquipment = _decodeList(mainData['equipments']);

        final candidates = <Map<String, String>>[];

        for (final entry in catalog.entries) {
          final candidateName = entry.key;

          final candidate = entry.value;

          // Never use the same exercise.
          if (candidateName == mainName) {
            continue;
          }

          final candidateTargetMuscles = _decodeList(
            candidate['target_muscles'],
          );

          final candidateBodyParts = _decodeList(candidate['body_parts']);

          final candidateEquipment = _decodeList(candidate['equipments']);

          int score = 0;

          // Same target muscle.
          if (_hasOverlap(mainTargetMuscles, candidateTargetMuscles)) {
            score += 5;
          }

          // Same body part.
          if (_hasOverlap(mainBodyParts, candidateBodyParts)) {
            score += 3;
          }

          // Similar equipment.
          if (_hasOverlap(mainEquipment, candidateEquipment)) {
            score += 1;
          }

          if (score > 0) {
            candidates.add({
              'catalogName': candidateName,
              '_score': score.toString(),
            });
          }
        }

        candidates.sort((a, b) {
          final scoreA = int.tryParse(a['_score'] ?? '0') ?? 0;

          final scoreB = int.tryParse(b['_score'] ?? '0') ?? 0;

          return scoreB.compareTo(scoreA);
        });

        final selected = <Map<String, String>>[];

        final used = <String>{};

        for (final candidate in candidates) {
          if (selected.length >= 2) {
            break;
          }

          final name = candidate['catalogName'];

          if (name == null) {
            continue;
          }

          if (used.contains(name)) {
            continue;
          }

          used.add(name);

          selected.add({'catalogName': name});
        }

        rawExercise['substituteExercises'] = selected;
      }
    }
  }

  // OVERLAP
  bool _hasOverlap(List<String> first, List<String> second) {
    if (first.isEmpty || second.isEmpty) {
      return false;
    }

    final firstSet = first.map((e) => e.trim().toLowerCase()).toSet();

    for (final value in second) {
      if (firstSet.contains(value.trim().toLowerCase())) {
        return true;
      }
    }

    return false;
  }

  // VALIDATE WORKOUT PLAN
  void _validateWorkoutPlan(
    Map<String, dynamic> plan,
    Map<String, Map<String, String>> catalog,
  ) {
    final days = plan['days'];

    if (days is! Map) {
      throw Exception('Workout plan does not contain days.');
    }

    const requiredDays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    for (final dayName in requiredDays) {
      if (!days.containsKey(dayName)) {
        throw Exception(
          'Workout plan is missing '
          '$dayName.',
        );
      }

      final day = days[dayName];

      if (day is! Map) {
        throw Exception(
          'Invalid data for '
          '$dayName.',
        );
      }

      final isRestDay = day['restDay'] == true;

      final workout = day['workout'];

      if (isRestDay) {
        if (workout is List && workout.isNotEmpty) {
          throw Exception(
            '$dayName is marked as '
            'rest day but contains '
            'exercises.',
          );
        }

        continue;
      }

      if (workout is! List) {
        throw Exception(
          '$dayName has no valid '
          'workout list.',
        );
      }

      for (final exercise in workout) {
        if (exercise is! Map) {
          throw Exception(
            'Invalid exercise on '
            '$dayName.',
          );
        }

        final catalogName = exercise['catalogName']?.toString().trim() ?? '';

        if (catalogName.isEmpty) {
          throw Exception(
            'Missing catalogName '
            'on $dayName.',
          );
        }

        // At this point the name should already
        // be resolved.
        if (!catalog.containsKey(catalogName)) {
          throw Exception(
            'Exercise could not be '
            'matched with Supabase:\n'
            '$catalogName\n'
            'Day: $dayName',
          );
        }
      }
    }
  }

  // ENRICH WORKOUT PLAN
  void _enrichWorkoutPlan(
    Map<String, dynamic> plan,
    Map<String, Map<String, String>> catalog,
  ) {
    final days = plan['days'];

    if (days is! Map) {
      return;
    }

    for (final entry in days.entries) {
      final day = entry.value;

      if (day is! Map) {
        continue;
      }

      final workout = day['workout'];

      if (workout is! List) {
        continue;
      }

      for (final rawExercise in workout) {
        if (rawExercise is! Map) {
          continue;
        }

        final catalogName = rawExercise['catalogName']?.toString().trim() ?? '';

        final catalogData = catalog[catalogName];

        if (catalogData == null) {
          continue;
        }

        final exerciseName = catalogData['exercise_name'] ?? '';

        rawExercise['exerciseName'] = exerciseName.isNotEmpty
            ? exerciseName
            : catalogName;

        rawExercise['exerciseId'] = catalogData['exercise_db_id'] ?? '';

        rawExercise['gifUrl'] = catalogData['gif_url'] ?? '';

        rawExercise['bodyParts'] = _decodeList(catalogData['body_parts']);

        rawExercise['targetMuscles'] = _decodeList(
          catalogData['target_muscles'],
        );

        rawExercise['secondaryMuscles'] = _decodeList(
          catalogData['secondary_muscles'],
        );

        rawExercise['equipment'] = _decodeList(catalogData['equipments']);

        rawExercise['catalogInstructions'] = _decodeList(
          catalogData['instructions'],
        );

        rawExercise['catalogSecondaryMuscles'] = _decodeList(
          catalogData['secondary_muscles'],
        );

        final alternatives = rawExercise['substituteExercises'];

        if (alternatives is List) {
          for (final rawAlternative in alternatives) {
            if (rawAlternative is! Map) {
              continue;
            }

            final alternativeName =
                rawAlternative['catalogName']?.toString().trim() ?? '';

            final alternativeData = catalog[alternativeName];

            if (alternativeData == null) {
              continue;
            }

            rawAlternative['exerciseName'] =
                alternativeData['exercise_name']?.isNotEmpty == true
                ? alternativeData['exercise_name']
                : alternativeName;
          }
        }
      }
    }
  }

  // DECODE LIST
  List<String> _decodeList(String? value) {
    if (value == null || value.trim().isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(value);

      if (decoded is List) {
        return decoded
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    } catch (_) {}

    return [];
  }

  // GEMINI PROMPT
  String _buildPrompt(UserProfileModel profile, List<String> catalogNames) {
    final catalog = jsonEncode(catalogNames);

    return '''
You are FitNova's evidence-informed personal trainer and strength-and-conditioning coach. Create a practical, safe, personalized 7-day workout plan using ONLY exact exercise names from the supplied Supabase catalog.

USER PROFILE
Name: ${profile.fullName}
Age: ${profile.age}; gender: ${profile.gender}
Height: ${profile.height} cm; weight: ${profile.weight} kg; target weight: ${profile.targetWeight}
Goal: ${profile.goal}; duration: ${profile.durationMonths} months
Muscle gain target: ${profile.muscleGainTarget}
Strength goal: ${profile.strengthGoal}; primary lift: ${profile.primaryLift}; rep range: ${profile.repRange}
Endurance goal: ${profile.enduranceGoal}; cardio preference: ${profile.cardioPreference}
Fitness goals: ${profile.fitnessGoals.join(', ')}
Workout place: ${profile.workoutPlace}; sport: ${profile.sportName}
Performance goals: ${profile.performanceGoals.join(', ')}; competition level: ${profile.competitionLevel}
Selected workout days: ${profile.workoutDays}; activity level: ${profile.activityLevel}
Comments/preferences: ${profile.comments}; usual sleep: ${profile.sleepHours}
Preferred exercise style: ${profile.exercise}; workout location: ${profile.workoutPrefer}
Workout time: ${profile.workoutTime}; equipment: ${profile.equipmentPrefer}
Split: ${profile.split}; custom split (use only if split is custom): ${profile.customSplit}
Body type (not a definitive scientific predictor): ${profile.bodyType}
Body goal: ${profile.bodyGoal}; experience: ${profile.fitnessLevel}
MEDICAL RECORDS / INJURIES / LIMITATIONS: ${profile.medical}

GOAL-SPECIFIC PERSONALIZATION
- Muscle gain: prioritize appropriate resistance-training volume, technique, progressive overload, and recovery.
- Strength/power: use the primary lift, strength goal, and rep range when relevant; put technically demanding compound lifts early and allow adequate rest.
- Endurance: prioritize the endurance goal and cardio preference; increase duration/intensity gradually.
- General fitness: use fitness goals, workout place, equipment, and sustainable balanced training.
- Athletic performance: use sport, performance goals, and competition level to guide strength, conditioning, mobility, and power where suitable.
- When multiple goals exist, balance them realistically. Do not maximize every quality at once.
- Use only fields relevant to the selected goal. Do not infer a training prescription from body type alone.

MEDICAL AND SAFETY RULES
1. Medical records, injuries, pain, mobility limits, and clinician restrictions take priority over all goals.
2. Do not diagnose, prescribe rehabilitation, or claim exercise will treat a medical condition.
3. Avoid movements that conflict with stated limitations. If a condition needs professional clearance or the information is unclear, choose conservative options and mention a concise precaution.
4. Never encourage training through sharp/worsening pain, chest pain, dizziness, or unusual breathlessness. Advise stopping and seeking appropriate care for concerning symptoms.
5. Avoid maximal lifts, forced reps, extreme intensity, and advanced techniques for beginners.
6. For minors, emphasize supervised technique, manageable resistance, and general activity; do not prescribe maximal-load testing.
7. Match complexity, sets, reps, rest, and volume to experience, recovery, equipment, and available time.
8. This is general fitness guidance, not a substitute for individualized medical, physiotherapy, or qualified sports coaching advice.
9. Never promise guaranteed results or a particular transformation.

SCHEDULE AND RECOVERY
- Return exactly seven days: Monday, Tuesday, Wednesday, Thursday, Friday, Saturday, Sunday.
- Only selected workout days may contain workouts. Interpret ${profile.workoutDays} carefully. If it is missing or ambiguous, use a conservative schedule and state the assumption briefly in "note".
- Every non-training day MUST have "restDay": true and "workout": [].
- Every training day MUST have "restDay": false and a non-empty "workout" list.
- Respect the selected split. Use custom split details only when split is custom.
- Avoid hard training of the same muscle group on consecutive days unless overlap and recovery are deliberately managed.
- Keep estimatedDuration realistic. A short session length is met with shorter rest, supersets, and fewer sets, never with fewer exercises than the counts below.
- Do not cram a full week's training volume into a small number of workout days.
- Rest-day activity may suggest gentle walking/mobility, but do not put resistance exercises in a rest-day workout list.

PROGRAMMING QUALITY
- Balance movement patterns as appropriate: push, pull, squat/knee-dominant, hinge/hip-dominant, single-leg, core, cardio, and mobility.
- Order exercises sensibly: skill/compound movements first, accessories next, then core or conditioning as appropriate.
- Use realistic sets, reps, duration, tempo, and rest. Use duration for timed/cardio exercises and reps for resistance exercises.
- Beginners should use manageable volume and prioritize technique; intermediate/advanced complexity is allowed only if supported by experience and recovery.
- MAIN EXERCISE COUNT (required for every non-rest day, in "workout"):
  * Upper body days and full body days: 10-12 main exercises.
  * All other training days: 7-8 main exercises.
  * Never exceed these maximums and never repeat an exercise within a day.
  * For beginners keep the count and reduce sets (2-3) and intensity. Go below the count only when a medical or safety restriction truly requires it, and say why in "note".
- Put "Upper" or "Full Body" in "focus" for upper body and full body days.
- Focused muscle days should have a coherent sequence rather than random muscle mixing.
- Upper days cover chest, back, shoulders, biceps, and triceps.
- Lower days can cover quadriceps, hamstrings, glutes, calves, and core as appropriate. Forearms are optional.
- Cardio/endurance days should use relevant catalog exercises compatible with available equipment. Never invent an uncatalogued exercise name.
- Every non-rest day must have all four parts: warmUp, workout, stretching, coolDown.
- warmUp, stretching, and coolDown entries are objects, never plain strings: {"exerciseName": "name", "bodyPart": "area", "duration": "e.g. 45 seconds", "instructions": ["1-2 short steps"]}. Use an exact catalog name when one fits; otherwise a simple common name. They do not need catalogName.
- Explain gradual progression briefly: add reps or load only when form is controlled and the current target is completed comfortably.
- Include adequate recovery and avoid high-intensity training every day.

STRICT CATALOG RULE
Every main exercise "catalogName" must be copied character-for-character from the supplied catalog.
Do not invent, shorten, paraphrase, translate, or change punctuation/capitalization. Do not substitute generic exercise names. Do not select exercises that conflict with equipment or location. If no suitable catalog exercise exists, do not fabricate one.
Catalog names:
$catalog

EXERCISE OBJECT
Each workout item must contain only these fields:
{
  "catalogName": "exact catalog value",
  "sets": "e.g. 3",
  "reps": "e.g. 8-12 or 10 each side",
  "duration": "e.g. 30 seconds or empty string",
  "rest": "e.g. 60-90 seconds",
  "tempo": "controlled pace or e.g. 2-1-2",
  "difficulty": "Beginner, Intermediate, or Advanced",
  "instructions": ["2-3 short actionable steps"],
  "precautions": ["0-2 relevant safety notes"],
  "commonMistakes": ["0-2 common mistakes"],
  "substituteExercises": [],
  "tips": ["0-2 practical tips"]
}
- Keep values as strings where shown. For rep-based exercises, duration may be empty. For timed exercises, state a useful duration and clear rep guidance if relevant.
- Instructions must be exercise-specific and must not contradict known catalog instructions.
- Always return "substituteExercises": []. The app generates substitutes from Supabase.
- Do not output exercise IDs, GIF URLs, body parts, target muscles, secondary muscles, equipment metadata, or database instructions. The app enriches these from Supabase.
- Do not add extra exercise-object fields.

REQUIRED DAILY OBJECT
Every day must use this complete structure:
{
  "dayName": "Monday",
  "focus": "short focus",
  "estimatedDuration": "e.g. 45-60 minutes or Rest day",
  "difficulty": "Beginner, Intermediate, Advanced, or Recovery",
  "restDay": false,
  "activity": "short activity/recovery suggestion",
  "recoveryTips": ["short tips"],
  "warmUp": [4-5 entry objects],
  "workout": [],
  "stretching": [4-5 entry objects],
  "coolDown": [2-3 entry objects],
  "motivation": "short realistic encouragement",
  "scientificEvidence": "one short accepted training principle"
}
- Rest days: "restDay": true, "workout": [], difficulty "Recovery", and focus/duration should reflect rest or active recovery.
- Include one short "scientificEvidence" statement for every day based on accepted principles such as progressive overload, specificity, gradual aerobic progression, or recovery.
- Do not invent studies, researchers, statistics, citations, or claims that a study proves the plan.
- Keep text concise to reduce truncation and improve usability.

FINAL SELF-CHECK
Before returning, verify:
1. One valid JSON object only, with no Markdown or code fences.
2. All seven day keys exist in Monday-to-Sunday order.
3. Every day has the complete required structure.
4. Workout days match selected days as closely as profile information permits.
5. Every rest day has restDay=true and workout=[]; every workout day has restDay=false and a non-empty workout list.
6. Every catalogName is an exact catalog value.
7. Every exercise has all required fields and substituteExercises=[].
8. No invented IDs, GIFs, catalog metadata, studies, or citations.
   Also count: 10-12 main exercises on upper/full body days, 7-8 on other training days, and no empty warmUp, stretching, or coolDown.
9. Plan is safe, realistic, goal-specific, and recoverable.
10. JSON strings are escaped, with no trailing commas.
11. Return no text before or after JSON.

JSON OUTPUT
{
  "note": "Brief overview and any necessary schedule assumption or safety limitation.",
  "days": {
    "Monday": {"dayName":"Monday","focus":"","estimatedDuration":"","difficulty":"","restDay":false,"activity":"","recoveryTips":[],"warmUp":[],"workout":[],"stretching":[],"coolDown":[],"motivation":"","scientificEvidence":""},
    "Tuesday": {"dayName":"Tuesday","focus":"","estimatedDuration":"","difficulty":"","restDay":false,"activity":"","recoveryTips":[],"warmUp":[],"workout":[],"stretching":[],"coolDown":[],"motivation":"","scientificEvidence":""},
    "Wednesday": {"dayName":"Wednesday","focus":"","estimatedDuration":"","difficulty":"","restDay":false,"activity":"","recoveryTips":[],"warmUp":[],"workout":[],"stretching":[],"coolDown":[],"motivation":"","scientificEvidence":""},
    "Thursday": {"dayName":"Thursday","focus":"","estimatedDuration":"","difficulty":"","restDay":false,"activity":"","recoveryTips":[],"warmUp":[],"workout":[],"stretching":[],"coolDown":[],"motivation":"","scientificEvidence":""},
    "Friday": {"dayName":"Friday","focus":"","estimatedDuration":"","difficulty":"","restDay":false,"activity":"","recoveryTips":[],"warmUp":[],"workout":[],"stretching":[],"coolDown":[],"motivation":"","scientificEvidence":""},
    "Saturday": {"dayName":"Saturday","focus":"","estimatedDuration":"","difficulty":"","restDay":false,"activity":"","recoveryTips":[],"warmUp":[],"workout":[],"stretching":[],"coolDown":[],"motivation":"","scientificEvidence":""},
    "Sunday": {"dayName":"Sunday","focus":"","estimatedDuration":"","difficulty":"","restDay":false,"activity":"","recoveryTips":[],"warmUp":[],"workout":[],"stretching":[],"coolDown":[],"motivation":"","scientificEvidence":""}
  }
}

Return ONLY valid JSON. No Markdown, no code fences, and no text outside the JSON.
''';
  }
}
