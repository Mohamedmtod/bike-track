import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/data/gym_seed_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('TEST-DB-02 — Gym Seed Data & Empty Initial Library Tests', () {
    late GymDatabaseService dbService;
    late Database db;

    setUp(() async {
      dbService = GymDatabaseService(databaseFactory: databaseFactoryFfi);
      db = await dbService.initialize(inMemory: true);
    });

    tearDown(() async {
      await dbService.close();
    });

    test('All 18 muscle groups and 126 mesh bindings are automatically seeded', () async {
      final muscles = await db.query('MUSCLE');
      expect(muscles.length, equals(18), reason: 'Must seed exactly 18 muscle groups');

      final muscleIds = muscles.map((m) => m['id'] as String).toSet();
      expect(muscleIds, containsAll([
        'chest',
        'front-shoulders',
        'rear-shoulders',
        'biceps',
        'triceps',
        'forearms',
        'abdominals',
        'obliques',
        'traps',
        'traps-middle',
        'lats',
        'lowerback',
        'glutes',
        'quads',
        'hamstrings',
        'calves',
        'tibialis',
        'adductors',
      ]));

      final bindings = await db.query('MUSCLE_MESH_BINDING');
      expect(bindings.length, equals(126), reason: 'Must seed exactly 126 3D mesh bindings');

      for (final b in bindings) {
        expect(muscleIds.contains(b['muscle_id']), isTrue);
        expect(b['side'], anyOf('left', 'right', 'both'));
      }
    });

    test('Fresh installation starts with an empty exercise library and empty categories', () async {
      final exercises = await db.query('EXERCISE');
      expect(exercises, isEmpty, reason: 'Predefined exercises must not be seeded on fresh install');

      final targets = await db.query('EXERCISE_MUSCLE');
      expect(targets, isEmpty);

      final categories = await db.query('WORKOUT_CATEGORY');
      expect(categories, isEmpty, reason: 'Categories must not be hardcoded');
    });

    test('GymSeedData.populate is idempotent and safe to call multiple times', () async {
      await GymSeedData.populate(db);
      await GymSeedData.populate(db);

      final muscles = await db.query('MUSCLE');
      expect(muscles.length, equals(18));

      final bindings = await db.query('MUSCLE_MESH_BINDING');
      expect(bindings.length, equals(126));

      final exercises = await db.query('EXERCISE');
      expect(exercises, isEmpty);
    });
  });
}
