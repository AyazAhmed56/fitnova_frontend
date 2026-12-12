import 'dart:convert';

/// Makes sure every training day has enough main exercises.
///
/// The AI is asked for the right number but does not always return it, so any
/// shortfall is filled from the exercise catalog, matched to the day's focus
/// and the user's equipment.

bool isBigDay(Map day) {
  final focus = day['focus']?.toString().toLowerCase() ?? '';
  return focus.contains('upper') || focus.contains('full');
}

int minimumExercises(Map day) => isBigDay(day) ? 10 : 7;

/// True when the profile text describes an injury or medical condition.
bool hasMedicalLimit(String medical) {
  final text = medical.toLowerCase().replaceAll(RegExp(r'[^a-z ]'), ' ').trim();
  if (text.isEmpty) return false;
  return !_nothingToReport.hasMatch(text);
}

final _nothingToReport = RegExp(
  r'^(no|none|nil|na|n a|nothing|not applicable)'
  r'( (any|such|medical|health|major|known))*'
  r'( (issues?|injur(y|ies)|problems?|history|conditions?|records?|'
  r'limitations?|diseases?|complications?))?$',
);

/// Lets "Pull-Up" and "pull up" count as the same exercise.
String _key(Object? name) =>
    (name?.toString() ?? '').toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

/// The catalog name of a main exercise. Older saved plans only have
/// `exerciseName`.
String _nameOf(Map exercise) =>
    (exercise['catalogName'] ?? exercise['exerciseName'] ?? '')
        .toString()
        .toLowerCase();

/// Body parts to train for a day, taken from its focus.
List<String> _bodyParts(String focus) {
  final f = focus.toLowerCase();
  if (f.contains('upper')) {
    return ['chest', 'back', 'shoulders', 'upper arms'];
  }
  if (f.contains('lower') || f.contains('leg') || f.contains('glute')) {
    return ['upper legs', 'lower legs', 'waist'];
  }

  const words = {
    'chest': 'chest',
    'back': 'back',
    'pull': 'back',
    'shoulder': 'shoulders',
    'push': 'chest',
    'arm': 'upper arms',
    'bicep': 'upper arms',
    'tricep': 'upper arms',
    'core': 'waist',
    'abs': 'waist',
    'cardio': 'cardio',
    'endurance': 'cardio',
  };
  final parts = <String>{
    for (final entry in words.entries)
      if (f.contains(entry.key)) entry.value,
  };
  if (f.contains('push')) parts.addAll(['shoulders', 'upper arms']);
  if (f.contains('pull')) parts.add('upper arms');
  if (f.contains('cardio') || f.contains('endurance')) {
    parts.addAll(['waist', 'upper legs']);
  }
  if (parts.isEmpty || f.contains('full')) {
    return ['upper legs', 'chest', 'back', 'shoulders', 'upper arms', 'waist'];
  }
  // A single muscle still needs some support work to reach the count.
  if (parts.length == 1) parts.add('waist');
  return parts.toList();
}

Set<String> _equipmentFor(String preference) {
  final p = preference.toLowerCase();
  return {
    'body weight',
    if (p.contains('dumbbell')) 'dumbbell',
    if (p.contains('band')) ...['band', 'resistance band'],
    if (p.contains('barbell')) ...['barbell', 'ez barbell', 'olympic barbell'],
    if (p.contains('machine') || p.contains('full gym')) ...[
      'leverage machine',
      'cable',
      'smith machine',
      'sled machine',
    ],
    if (p.contains('kettlebell')) 'kettlebell',
  };
}

List<String> _list(String? value) {
  try {
    final decoded = jsonDecode(value ?? '[]');
    if (decoded is List) {
      return decoded.map((e) => e.toString().trim().toLowerCase()).toList();
    }
  } catch (_) {}
  return [];
}

const _avoid = [
  'stretch',
  'assisted',
  'partner',
  'version',
  'male',
  'snatch',
  'clean',
  'jerk',
  'muscle up',
  'handstand',
  'planche',
  'pistol',
  'one arm',
  'one leg',
  'single leg',
  'behind neck',
  'jump',
  'plyo',
  'v. ',
  'maltese',
  'front lever',
  'back lever',
  'impossible',
  'yoga',
  'circle',
  'archer',
  'isometric',
  'clock',
  'gorilla',
  'crawl',
  'l-sit',
  'on knees',
  'reverse grip',
];

/// Everyday gym movements, offered before anything unusual.
final _common = RegExp(
  r'(press|squat|lunge|row|curl|raise|fly|pulldown|pushdown|push-up|push up|'
  r'crunch|plank|deadlift|bridge|extension|dip|pull-up|step-up|climber|'
  r'burpee|shrug|sit-up|kickback)',
);

/// Adds exercises to short training days. [catalog] is keyed by the name the
/// plan stores in `catalogName`.
void fillMainExercises(
  Map<String, dynamic> plan,
  Map<String, Map<String, String>> catalog, {
  required String equipment,
}) {
  final days = plan['days'];
  if (days is! Map) return;

  // Whatever the plan already uses is available to the user too.
  final allowed = _equipmentFor(equipment);
  for (final day in days.values) {
    if (day is! Map || day['workout'] is! List) continue;
    for (final exercise in day['workout'] as List) {
      if (exercise is! Map) continue;
      final data = catalog[_nameOf(exercise)];
      allowed.addAll(_list(data?['equipments']));
    }
  }
  allowed.remove('assisted');

  final usable = [
    for (final entry in catalog.entries)
      if (!_avoid.any(entry.key.contains) &&
          _list(entry.value['equipments']).every(allowed.contains))
        entry,
  ]..sort((a, b) {
    final rank = (_common.hasMatch(a.key) ? 0 : 1).compareTo(
      _common.hasMatch(b.key) ? 0 : 1,
    );
    return rank != 0 ? rank : a.key.length.compareTo(b.key.length);
  });

  var dayNumber = 0;
  for (final day in days.values) {
    dayNumber++;
    if (day is! Map || day['restDay'] == true || day['workout'] is! List) {
      continue;
    }

    final workout = List<dynamic>.from(day['workout'] as List);
    final used = {
      for (final e in workout)
        if (e is Map) _key(_nameOf(e)),
    };
    final groups = [
      for (final part in _bodyParts(day['focus']?.toString() ?? ''))
        [
          for (final entry in usable)
            if (_list(entry.value['body_parts']).contains(part)) entry,
        ],
    ]..removeWhere((group) => group.isEmpty);
    if (groups.isEmpty) continue;

    // Take one body part at a time. Each day starts at a different place so
    // the week does not repeat the same exercises.
    final target = minimumExercises(day);
    for (var turn = 0; workout.length < target && turn < 200; turn++) {
      final group = groups[turn % groups.length];
      final start = dayNumber * 3 + turn ~/ groups.length;
      for (var i = 0; i < group.length; i++) {
        // Short names are the common, basic movements, so stay among them.
        final pool = group.length < 30 ? group.length : 30;
        final entry = i < pool ? group[(start + i) % pool] : group[i];
        if (used.add(_key(entry.key))) {
          workout.add(_exercise(entry.key, entry.value, day));
          break;
        }
      }
    }
    day['workout'] = workout;
  }
}

Map<String, dynamic> _exercise(
  String name,
  Map<String, String> data,
  Map day,
) {
  List<String> instructions = [];
  try {
    final decoded = jsonDecode(data['instructions'] ?? '[]');
    if (decoded is List) {
      instructions = decoded.take(3).map((e) => e.toString()).toList();
    }
  } catch (_) {}

  final cardio = _list(data['body_parts']).contains('cardio');

  return {
    'catalogName': name,
    'sets': '3',
    'reps': cardio ? '' : '10-12',
    'duration': cardio ? '45 seconds' : '',
    'rest': '60 seconds',
    'tempo': 'controlled',
    'difficulty': day['difficulty']?.toString() ?? 'Beginner',
    'instructions': instructions,
    'precautions': <String>[],
    'commonMistakes': <String>[],
    'substituteExercises': <dynamic>[],
    'tips': <String>[],
  };
}

typedef _Move = (String, String);

const _upperWarmUp = <_Move>[
  ('Arm circles', 'shoulders'),
  ('Shoulder rolls', 'shoulders'),
  ('Torso twists', 'waist'),
  ('March in place', 'full body'),
  ('Wall slides', 'upper back'),
  ('Wrist circles', 'forearms'),
];
const _lowerWarmUp = <_Move>[
  ('March in place', 'full body'),
  ('Leg swings', 'hips'),
  ('Hip circles', 'hips'),
  ('Bodyweight good mornings', 'hamstrings'),
  ('Ankle circles', 'ankles'),
  ('High knees at an easy pace', 'full body'),
];
const _upperStretch = <_Move>[
  ('Doorway chest stretch', 'chest'),
  ('Cross-body shoulder stretch', 'shoulders'),
  ('Overhead triceps stretch', 'upper arms'),
  ('Lat stretch on a wall', 'back'),
  ('Biceps wall stretch', 'upper arms'),
  ('Upper back hug stretch', 'back'),
];
const _lowerStretch = <_Move>[
  ('Standing quad stretch', 'upper legs'),
  ('Seated hamstring stretch', 'upper legs'),
  ('Kneeling hip flexor stretch', 'hips'),
  ('Figure four glute stretch', 'glutes'),
  ('Wall calf stretch', 'lower legs'),
  ('Butterfly stretch', 'inner thighs'),
];
const _coolDown = <_Move>[
  ('Slow walking', 'full body'),
  ('Deep belly breathing', 'full body'),
  ('Cat-cow', 'back'),
  ('Child\'s pose', 'back'),
  ('Lying spinal twist', 'waist'),
];

/// Gives every training day a warm-up, stretching and cool down of its own,
/// with no exercise repeated between those sections or the main workout.
void completePreparation(Map<String, dynamic> plan) {
  final days = plan['days'];
  if (days is! Map) return;

  for (final day in days.values) {
    if (day is! Map || day['restDay'] == true) continue;

    final focus = day['focus']?.toString().toLowerCase() ?? '';
    final lower = ['lower', 'leg', 'glute'].any(focus.contains);
    final both = focus.contains('full') || focus.contains('cardio');
    List<_Move> mixed(List<_Move> upper, List<_Move> legs) => both
        ? [for (var i = 0; i < upper.length; i++) ...[upper[i], legs[i]]]
        : lower
        ? legs
        : upper;

    final used = <String>{
      for (final e in day['workout'] is List ? day['workout'] as List : const [])
        if (e is Map) _key(_nameOf(e)),
    };

    void section(String name, int count, List<_Move> spares, String time) {
      final result = <Map<String, dynamic>>[];
      for (final item in day[name] is List ? day[name] as List : const []) {
        final entry = item is Map
            ? Map<String, dynamic>.from(item)
            : <String, dynamic>{'exerciseName': item.toString()};
        final key = _key(entry['exerciseName']);
        if (key.isNotEmpty && used.add(key)) result.add(entry);
      }
      for (final (move, part) in spares) {
        if (result.length >= count) break;
        if (used.add(_key(move))) {
          result.add({
            'exerciseName': move,
            'bodyPart': part,
            'duration': time,
            'instructions': <String>[],
          });
        }
      }
      day[name] = result;
    }

    section('warmUp', 4, mixed(_upperWarmUp, _lowerWarmUp), '60 seconds');
    section('stretching', 4, mixed(_upperStretch, _lowerStretch), '30 seconds');
    section('coolDown', 3, _coolDown, '60 seconds');
  }
}
