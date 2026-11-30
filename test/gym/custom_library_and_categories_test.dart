import 'dart:io';

import 'package:bike_track/features/gym/data/category_repository.dart';
import 'package:bike_track/features/gym/data/exercise_repository.dart';
import 'package:bike_track/features/gym/data/gym_analytics_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/data/workout_repository.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/models/set_log.dart';
import 'package:bike_track/features/gym/models/workout_category.dart';
import 'package:bike_track/features/gym/presentation/screens/category_detail_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/category_list_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/exercise_library_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('Gym Redesign — DB Migration, Custom Exercise Library & Categories', () {
    late GymDatabaseService dbService;
    late ExerciseRepository exerciseRepo;
    late CategoryRepository categoryRepo;
    late WorkoutRepository workoutRepo;

    setUp(() async {
      dbService = GymDatabaseService(databaseFactory: databaseFactoryFfi);
      await dbService.initialize(inMemory: true);
      exerciseRepo = ExerciseRepository(dbService: dbService);
      categoryRepo = CategoryRepository(dbService: dbService);
      workoutRepo = WorkoutRepository(dbService: dbService);
    });

    tearDown(() async {
      await dbService.close();
    });

    test('Exercise CRUD works with optional target muscle, notes, and laterality', () async {
      final ex = await exerciseRepo.createExercise(
        name: 'Incline Smith Press',
        targetMuscleId: 'chest',
        laterality: 'bilateral',
        notes: 'Bench at 30 deg angle',
      );

      expect(ex.loggingType, equals(ExerciseLoggingType.weightAndReps));
      expect(ex.notes, equals('Bench at 30 deg angle'));

      final all = await exerciseRepo.getAllExercises();
      expect(all.length, equals(1));
      expect(all.first.name, equals('Incline Smith Press'));

      final byMuscle = await exerciseRepo.getExercisesForMuscle('chest');
      expect(byMuscle.length, equals(1));

      // Edit exercise & switch muscle
      await exerciseRepo.updateExercise(
        ex.copyWith(name: 'Flat Smith Press', laterality: 'unilateral', notes: 'Updated cue'),
        targetMuscleId: 'front-shoulders',
        updateMuscle: true,
      );

      final updated = await exerciseRepo.getExerciseById(ex.id);
      expect(updated!.name, equals('Flat Smith Press'));
      expect(updated.laterality, equals('unilateral'));
      expect(await exerciseRepo.getPrimaryMuscleId(ex.id), equals('front-shoulders'));
      expect(await exerciseRepo.getExercisesForMuscle('chest'), isEmpty);

      // Search
      final found = await exerciseRepo.searchExercises('Updated cue');
      expect(found.length, equals(1));
    });

    test('Archiving an exercise hides it from library while preserving workout history & PRs', () async {
      final ex = await exerciseRepo.createExercise(name: 'Custom Row');
      final s = await workoutRepo.startSession();
      final se = await workoutRepo.addExerciseToSession(s.id, ex.id);
      await workoutRepo.saveSetLog(SetLog(
        id: 'set_1',
        sessionExerciseId: se.id,
        setNumber: 1,
        setType: SetType.working,
        weightKg: 75,
        reps: 10,
        completed: true,
      ));
      await workoutRepo.endSession(s.id);

      expect(await exerciseRepo.hasWorkoutHistory(ex.id), isTrue);

      await exerciseRepo.archiveExercise(ex.id);

      // Excluded from normal library
      expect(await exerciseRepo.getAllExercises(), isEmpty);

      // Still accessible by ID and analytics
      final historical = await exerciseRepo.getExerciseById(ex.id);
      expect(historical, isNotNull);
      expect(historical!.isArchived, isTrue);

      final analytics = GymAnalyticsRepository(dbService: dbService);
      final prs = await analytics.getExercisePRs(ex.id);
      expect(prs.maxWeightKg, equals(75));
      expect(prs.totalSessions, equals(1));
    });

    test('Categories support M:N assignment, colors, reordering, and safe deletion', () async {
      final bench = await exerciseRepo.createExercise(name: 'Bench Press');
      final ohp = await exerciseRepo.createExercise(name: 'Overhead Press');
      final row = await exerciseRepo.createExercise(name: 'Barbell Row');

      final push = await categoryRepo.createCategory(
        name: 'Push',
        colorValue: WorkoutCategory.paletteColors[0],
      );
      final pull = await categoryRepo.createCategory(
        name: 'Pull',
        colorValue: WorkoutCategory.paletteColors[2],
      );
      final upper = await categoryRepo.createCategory(
        name: 'Upper',
        colorValue: WorkoutCategory.paletteColors[1],
      );

      // Same exercise in Push AND Upper without duplication
      await categoryRepo.addExercisesToCategory(push.id, [bench.id, ohp.id]);
      await categoryRepo.addExercisesToCategory(pull.id, [row.id]);
      await categoryRepo.addExercisesToCategory(upper.id, [bench.id, row.id]);

      expect((await categoryRepo.getExercisesForCategory(push.id)).length, equals(2));
      expect((await categoryRepo.getExercisesForCategory(upper.id)).length, equals(2));

      // Reorder categories: Upper first
      await categoryRepo.reorderCategories([upper, pull, push]);
      final reorderedCats = await categoryRepo.getAllCategories();
      expect(reorderedCats.map((c) => c.name).toList(), equals(['Upper', 'Pull', 'Push']));

      // Reorder exercises inside Push: ohp before bench
      await categoryRepo.reorderExercisesInCategory(push.id, [ohp, bench]);
      final pushExercises = await categoryRepo.getExercisesForCategory(push.id);
      expect(pushExercises.map((e) => e.id).toList(), equals([ohp.id, bench.id]));

      // Delete Push and Pull -> exercises MUST remain safely in library & Upper
      await categoryRepo.deleteCategory(push.id);
      await categoryRepo.deleteCategory(pull.id);

      final libraryExercises = await exerciseRepo.getAllExercises();
      expect(libraryExercises.length, equals(3));
      expect((await categoryRepo.getExercisesForCategory(upper.id)).length, equals(2));
    });

    test('Migration v1 -> v2 archives predefined with history, deletes unused predefined, preserves user exercises', () async {
      final tempDir = await Directory.systemTemp.createTemp('gym_migration_test_');
      final dbPath = p.join(tempDir.path, 'probike_gym_v1.db');

      // 1. Manually create a v1 database
      final v1Db = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE MUSCLE (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                anatomy_region TEXT NOT NULL,
                muscle_group TEXT NOT NULL
              );
            ''');
            await db.execute('''
              CREATE TABLE MUSCLE_MESH_BINDING (
                id TEXT PRIMARY KEY,
                muscle_id TEXT NOT NULL,
                mesh_id TEXT NOT NULL,
                side TEXT NOT NULL
              );
            ''');
            await db.execute('''
              CREATE TABLE EXERCISE (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                logging_type TEXT NOT NULL,
                laterality TEXT NOT NULL,
                equipment TEXT NOT NULL,
                instructions TEXT,
                asset_key TEXT
              );
            ''');
            await db.execute('''
              CREATE TABLE EXERCISE_MUSCLE (
                exercise_id TEXT NOT NULL,
                muscle_id TEXT NOT NULL,
                role TEXT NOT NULL,
                PRIMARY KEY (exercise_id, muscle_id)
              );
            ''');
            await db.execute('''
              CREATE TABLE WORKOUT_SESSION (
                id TEXT PRIMARY KEY,
                started_at TEXT NOT NULL,
                ended_at TEXT,
                status TEXT NOT NULL,
                rest_ends_at_utc TEXT,
                rest_duration_seconds INTEGER,
                notes TEXT
              );
            ''');
            await db.execute('''
              CREATE TABLE SESSION_EXERCISE (
                id TEXT PRIMARY KEY,
                session_id TEXT NOT NULL,
                exercise_id TEXT NOT NULL,
                performed_exercise_id TEXT,
                superset_group_id TEXT,
                notes TEXT,
                sort_order INTEGER NOT NULL DEFAULT 0
              );
            ''');
            await db.execute('''
              CREATE TABLE SET_LOG (
                id TEXT PRIMARY KEY,
                session_exercise_id TEXT NOT NULL,
                set_number INTEGER NOT NULL,
                logical_set_id TEXT,
                set_type TEXT NOT NULL,
                failure_status INTEGER NOT NULL DEFAULT 0,
                weight_kg REAL,
                reps INTEGER,
                duration_seconds INTEGER,
                side TEXT NOT NULL DEFAULT 'both',
                rest_taken_seconds INTEGER,
                completed INTEGER NOT NULL DEFAULT 0
              );
            ''');
          },
        ),
      );

      // Seed v1 records:
      // - bench_press (predefined, WITH history)
      // - squat (predefined, NO history)
      // - user_ex_1 (user custom exercise, NO history)
      await v1Db.insert('EXERCISE', {
        'id': 'bench_press',
        'name': 'Barbell Bench Press',
        'logging_type': 'weightAndReps',
        'laterality': 'bilateral',
        'equipment': 'barbell',
      });
      await v1Db.insert('EXERCISE', {
        'id': 'squat',
        'name': 'Barbell Back Squat',
        'logging_type': 'weightAndReps',
        'laterality': 'bilateral',
        'equipment': 'barbell',
      });
      await v1Db.insert('EXERCISE', {
        'id': 'user_ex_1',
        'name': 'My Custom Cable Press',
        'logging_type': 'weightAndReps',
        'laterality': 'bilateral',
        'equipment': 'cable',
      });
      await v1Db.insert('WORKOUT_SESSION', {
        'id': 'old_session_1',
        'started_at': DateTime.now().toUtc().toIso8601String(),
        'status': 'DONE',
      });
      await v1Db.insert('SESSION_EXERCISE', {
        'id': 'old_se_1',
        'session_id': 'old_session_1',
        'exercise_id': 'bench_press',
        'sort_order': 0,
      });
      await v1Db.insert('SET_LOG', {
        'id': 'old_set_1',
        'session_exercise_id': 'old_se_1',
        'set_number': 1,
        'set_type': 'WORKING',
        'weight_kg': 90.0,
        'reps': 8,
        'completed': 1,
      });
      await v1Db.close();

      // 2. Open with v2 GymDatabaseService (triggers onUpgrade)
      final upgradedService = GymDatabaseService(databaseFactory: databaseFactoryFfi);
      await upgradedService.initialize(customPath: dbPath);

      final upgradedRepo = ExerciseRepository(dbService: upgradedService);

      // Active library must ONLY contain user_ex_1 (bench_press archived, squat deleted)
      final activeExercises = await upgradedRepo.getAllExercises();
      expect(activeExercises.map((e) => e.id).toList(), equals(['user_ex_1']));

      // squat was unused predefined -> deleted
      expect(await upgradedRepo.getExerciseById('squat'), isNull);

      // bench_press had history -> archived, and history preserved!
      final archivedBench = await upgradedRepo.getExerciseById('bench_press');
      expect(archivedBench, isNotNull);
      expect(archivedBench!.isArchived, isTrue);

      final analytics = GymAnalyticsRepository(dbService: upgradedService);
      final prs = await analytics.getExercisePRs('bench_press');
      expect(prs.maxWeightKg, equals(90.0));
      expect(prs.totalSessions, equals(1));

      await upgradedService.close();
      await tempDir.delete(recursive: true);
    });

    test('Migration v2 -> v3 adds nullable image_path column while preserving all existing data', () async {
      final tempDir = await Directory.systemTemp.createTemp('gym_migration_v2_v3_');
      final dbPath = p.join(tempDir.path, 'probike_gym_v2.db');

      final v2Db = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE MUSCLE (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                anatomy_region TEXT NOT NULL,
                muscle_group TEXT NOT NULL
              );
            ''');
            await db.execute('''
              CREATE TABLE MUSCLE_MESH_BINDING (
                id TEXT PRIMARY KEY,
                muscle_id TEXT NOT NULL,
                mesh_id TEXT NOT NULL,
                side TEXT NOT NULL
              );
            ''');
            await db.execute('''
              CREATE TABLE EXERCISE (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                logging_type TEXT NOT NULL,
                laterality TEXT NOT NULL,
                equipment TEXT NOT NULL,
                instructions TEXT,
                asset_key TEXT,
                notes TEXT,
                is_archived INTEGER NOT NULL DEFAULT 0
              );
            ''');
            await db.execute('''
              CREATE TABLE EXERCISE_MUSCLE (
                exercise_id TEXT NOT NULL,
                muscle_id TEXT NOT NULL,
                role TEXT NOT NULL,
                PRIMARY KEY (exercise_id, muscle_id)
              );
            ''');
            await db.execute('''
              CREATE TABLE WORKOUT_SESSION (
                id TEXT PRIMARY KEY,
                started_at TEXT NOT NULL,
                ended_at TEXT,
                status TEXT NOT NULL,
                rest_ends_at_utc TEXT,
                rest_duration_seconds INTEGER,
                notes TEXT
              );
            ''');
            await db.execute('''
              CREATE TABLE SESSION_EXERCISE (
                id TEXT PRIMARY KEY,
                session_id TEXT NOT NULL,
                exercise_id TEXT NOT NULL,
                performed_exercise_id TEXT,
                superset_group_id TEXT,
                notes TEXT,
                sort_order INTEGER NOT NULL DEFAULT 0
              );
            ''');
            await db.execute('''
              CREATE TABLE SET_LOG (
                id TEXT PRIMARY KEY,
                session_exercise_id TEXT NOT NULL,
                set_number INTEGER NOT NULL,
                logical_set_id TEXT,
                set_type TEXT NOT NULL,
                failure_status INTEGER NOT NULL DEFAULT 0,
                weight_kg REAL,
                reps INTEGER,
                duration_seconds INTEGER,
                side TEXT NOT NULL DEFAULT 'both',
                rest_taken_seconds INTEGER,
                completed INTEGER NOT NULL DEFAULT 0
              );
            ''');
            await db.execute('''
              CREATE TABLE WORKOUT_CATEGORY (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                color_value INTEGER NOT NULL,
                sort_order INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL
              );
            ''');
            await db.execute('''
              CREATE TABLE CATEGORY_EXERCISE (
                category_id TEXT NOT NULL,
                exercise_id TEXT NOT NULL,
                sort_order INTEGER NOT NULL DEFAULT 0,
                PRIMARY KEY (category_id, exercise_id)
              );
            ''');
          },
        ),
      );

      await v2Db.insert('EXERCISE', {
        'id': 'user_ex_v2',
        'name': 'Existing V2 Exercise',
        'logging_type': 'weightAndReps',
        'laterality': 'bilateral',
        'equipment': 'dumbbell',
        'notes': 'Keep my data',
      });
      await v2Db.close();

      final upgradedService = GymDatabaseService(databaseFactory: databaseFactoryFfi);
      await upgradedService.initialize(customPath: dbPath);

      final upgradedRepo = ExerciseRepository(dbService: upgradedService);
      final existing = await upgradedRepo.getExerciseById('user_ex_v2');
      expect(existing, isNotNull);
      expect(existing!.name, equals('Existing V2 Exercise'));
      expect(existing.notes, equals('Keep my data'));
      expect(existing.imagePath, isNull);

      await upgradedRepo.updateExerciseImagePath('user_ex_v2', '/tmp/custom.jpg');
      final withImg = await upgradedRepo.getExerciseById('user_ex_v2');
      expect(withImg!.imagePath, equals('/tmp/custom.jpg'));

      await upgradedService.close();
      await tempDir.delete(recursive: true);
    });

    testWidgets('UI flow: ExerciseLibraryScreen & ExerciseFormScreen create custom exercise', (tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);

      Future<void> pumpUntilFound(Finder finder) async {
        for (int i = 0; i < 30; i++) {
          await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 50));
          if (finder.evaluate().isNotEmpty) return;
        }
      }

      await tester.pumpWidget(MaterialApp(home: ExerciseLibraryScreen(dbService: dbService)));
      await pumpUntilFound(find.byKey(const Key('add_exercise_fab')));
      expect(find.textContaining('library is empty'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add_exercise_fab')));
      await pumpUntilFound(find.byKey(const Key('exercise_name_field')));

      await tester.enterText(find.byKey(const Key('exercise_name_field')), 'Custom Dumbbell Fly');
      await tester.enterText(find.byKey(const Key('exercise_notes_field')), 'Deep stretch');
      await tester.ensureVisible(find.byKey(const Key('save_exercise_button')));
      await tester.tap(find.byKey(const Key('save_exercise_button')));
      await pumpUntilFound(find.text('Custom Dumbbell Fly'));
      expect(find.text('Custom Dumbbell Fly'), findsOneWidget);
    });

    testWidgets('UI flow: CategoryListScreen creates category with color and CategoryDetailScreen assigns exercise', (tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);

      late Exercise ex;
      await tester.runAsync(() async {
        ex = await exerciseRepo.createExercise(name: 'Custom Incline Press');
      });

      Future<void> pumpUntilFound(Finder finder) async {
        for (int i = 0; i < 30; i++) {
          await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 50));
          if (finder.evaluate().isNotEmpty) return;
        }
      }

      await tester.pumpWidget(MaterialApp(home: CategoryListScreen(dbService: dbService)));
      await pumpUntilFound(find.byKey(const Key('add_category_fab')));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const Key('add_category_fab')));
      await pumpUntilFound(find.byKey(const Key('category_name_field')));
      await tester.enterText(find.byKey(const Key('category_name_field')), 'Push Day');
      await tester.tap(find.byKey(Key('category_color_${WorkoutCategory.paletteColors[1]}')));
      await tester.tap(find.byKey(const Key('save_category_button')));
      await pumpUntilFound(find.text('Push Day'));
      expect(find.text('Push Day'), findsOneWidget);

      // Tap category to open CategoryDetailScreen and assign exercise
      await tester.tap(find.text('Push Day'));
      await pumpUntilFound(find.byType(CategoryDetailScreen));
      await pumpUntilFound(find.byKey(const Key('add_exercises_to_category_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('add_exercises_to_category_button')));
      await pumpUntilFound(find.byKey(Key('pick_exercise_${ex.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('pick_exercise_${ex.id}')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('confirm_add_exercises_button')));
      await pumpUntilFound(find.byKey(Key('category_exercise_${ex.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('category_exercise_${ex.id}')), findsOneWidget);
      expect(find.text('Custom Incline Press'), findsOneWidget);
    });
  });
}

