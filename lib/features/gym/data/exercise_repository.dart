import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/models/set_log.dart';
import 'package:bike_track/features/gym/services/exercise_image_service.dart';
import 'package:sqflite/sqflite.dart';

class ExerciseRepository {
  final GymDatabaseService _dbService;

  ExerciseRepository({GymDatabaseService? dbService})
    : _dbService = dbService ?? GymDatabaseService.instance;

  Database get _db => _dbService.database;

  /// Fetches all exercises. By default excludes archived exercises.
  Future<List<Exercise>> getAllExercises({bool includeArchived = false}) async {
    final results = await _db.query(
      'EXERCISE',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'name ASC',
    );
    return results.map(Exercise.fromMap).toList();
  }

  /// Fetches an exercise by ID regardless of archive status so workout history remains accessible.
  Future<Exercise?> getExerciseById(String id) async {
    final results = await _db.query(
      'EXERCISE',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (results.isEmpty) return null;
    return Exercise.fromMap(results.first);
  }

  Future<List<Exercise>> getExercisesForMuscle(
    String muscleId, {
    bool includeArchived = false,
  }) async {
    final archivedClause = includeArchived ? '' : 'AND e.is_archived = 0';
    final results = await _db.rawQuery(
      '''
      SELECT e.*
      FROM EXERCISE e
      JOIN EXERCISE_MUSCLE em ON e.id = em.exercise_id
      WHERE em.muscle_id = ? $archivedClause
      ORDER BY em.role ASC, e.name ASC
    ''',
      [muscleId],
    );
    return results.map(Exercise.fromMap).toList();
  }

  Future<List<Exercise>> searchExercises(
    String query, {
    bool includeArchived = false,
  }) async {
    final cleanQuery = '%${query.trim().toLowerCase()}%';
    final archivedClause = includeArchived ? '' : 'AND is_archived = 0';
    final results = await _db.rawQuery(
      '''
      SELECT * FROM EXERCISE
      WHERE (LOWER(name) LIKE ? OR LOWER(equipment) LIKE ? OR LOWER(COALESCE(notes, '')) LIKE ?)
      $archivedClause
      ORDER BY name ASC
    ''',
      [cleanQuery, cleanQuery, cleanQuery],
    );
    return results.map(Exercise.fromMap).toList();
  }

  /// Fetches alternative active exercises targeting the same primary muscle(s).
  Future<List<Exercise>> getAlternativeExercises(String exerciseId) async {
    final results = await _db.rawQuery(
      '''
      SELECT DISTINCT e.*
      FROM EXERCISE e
      JOIN EXERCISE_MUSCLE em ON e.id = em.exercise_id
      WHERE em.muscle_id IN (
        SELECT muscle_id FROM EXERCISE_MUSCLE WHERE exercise_id = ? AND role = 'PRIMARY'
      )
      AND e.id != ?
      AND e.is_archived = 0
      ORDER BY e.name ASC
    ''',
      [exerciseId, exerciseId],
    );
    return results.map(Exercise.fromMap).toList();
  }

  /// Returns the primary target muscle ID for an exercise, if any.
  Future<String?> getPrimaryMuscleId(String exerciseId) async {
    final results = await _db.query(
      'EXERCISE_MUSCLE',
      columns: ['muscle_id'],
      where: "exercise_id = ? AND role = 'PRIMARY'",
      whereArgs: [exerciseId],
      limit: 1,
    );
    if (results.isEmpty) return null;
    return results.first['muscle_id'] as String?;
  }

  /// Returns a map of exerciseId -> primary muscleId for all exercises.
  Future<Map<String, String>> getPrimaryMuscleMap() async {
    final results = await _db.query(
      'EXERCISE_MUSCLE',
      where: "role = 'PRIMARY'",
    );
    final map = <String, String>{};
    for (final row in results) {
      map[row['exercise_id'] as String] = row['muscle_id'] as String;
    }
    return map;
  }

  /// Checks how many session exercise entries reference this exercise.
  Future<int> getWorkoutHistoryCount(String exerciseId) async {
    final results = await _db.rawQuery(
      '''
      SELECT COUNT(*) as count
      FROM SESSION_EXERCISE
      WHERE exercise_id = ? OR performed_exercise_id = ?
    ''',
      [exerciseId, exerciseId],
    );
    return Sqflite.firstIntValue(results) ?? 0;
  }

  Future<bool> hasWorkoutHistory(String exerciseId) async {
    return (await getWorkoutHistoryCount(exerciseId)) > 0;
  }

  /// Creates a new custom exercise and optionally links a primary target muscle.
  Future<Exercise> createExercise({
    required String name,
    String? targetMuscleId,
    String laterality = 'bilateral',
    ExerciseLoggingType loggingType = ExerciseLoggingType.weightAndReps,
    String equipment = 'other',
    String? notes,
    String? imagePath,
  }) async {
    final id = 'ex_${DateTime.now().microsecondsSinceEpoch}';
    final cleanNotes = (notes != null && notes.trim().isNotEmpty)
        ? notes.trim()
        : null;
    final cleanImagePath = (imagePath != null && imagePath.trim().isNotEmpty)
        ? imagePath.trim()
        : null;
    final exercise = Exercise(
      id: id,
      name: name.trim(),
      loggingType: loggingType,
      laterality: laterality,
      equipment: equipment,
      instructions: cleanNotes,
      notes: cleanNotes,
      imagePath: cleanImagePath,
      isArchived: false,
    );

    await _db.transaction((txn) async {
      await txn.insert('EXERCISE', exercise.toMap());
      if (targetMuscleId != null && targetMuscleId.isNotEmpty) {
        await txn.insert('EXERCISE_MUSCLE', {
          'exercise_id': id,
          'muscle_id': targetMuscleId,
          'role': 'PRIMARY',
        });
      }
    });

    return exercise;
  }

  /// Updates an existing exercise and optionally updates its primary target muscle.
  Future<void> updateExercise(
    Exercise exercise, {
    String? targetMuscleId,
    bool updateMuscle = false,
  }) async {
    await _db.transaction((txn) async {
      await txn.update(
        'EXERCISE',
        exercise.toMap(),
        where: 'id = ?',
        whereArgs: [exercise.id],
      );

      if (updateMuscle) {
        await txn.delete(
          'EXERCISE_MUSCLE',
          where: "exercise_id = ? AND role = 'PRIMARY'",
          whereArgs: [exercise.id],
        );
        if (targetMuscleId != null && targetMuscleId.isNotEmpty) {
          await txn.insert('EXERCISE_MUSCLE', {
            'exercise_id': exercise.id,
            'muscle_id': targetMuscleId,
            'role': 'PRIMARY',
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  /// Archives an exercise so it is hidden from libraries/pickers while preserving history.
  Future<void> archiveExercise(String id) async {
    await _db.transaction((txn) async {
      await txn.update(
        'EXERCISE',
        {'is_archived': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        'CATEGORY_EXERCISE',
        where: 'exercise_id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Updates only the persisted local image path for an exercise.
  Future<void> updateExerciseImagePath(
    String exerciseId,
    String? imagePath,
  ) async {
    await _db.update(
      'EXERCISE',
      {'image_path': imagePath},
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
  }

  /// Permanently deletes an exercise (cascading to session history and category links)
  /// and removes any locally copied image file from app storage.
  Future<void> deleteExercise(String id) async {
    final existing = await getExerciseById(id);
    await _db.delete('EXERCISE', where: 'id = ?', whereArgs: [id]);
    if (existing?.imagePath != null) {
      await ExerciseImageService().deleteImage(existing!.imagePath);
    }
  }

  /// Fetches the last completed set performance for a list of exercise IDs.
  Future<Map<String, SetLog>> getLastPerformanceForExercises(
    List<String> exerciseIds,
  ) async {
    if (exerciseIds.isEmpty) return {};
    final placeholders = List.filled(exerciseIds.length, '?').join(',');
    final results = await _db.rawQuery('''
      SELECT s.*, se.exercise_id
      FROM SET_LOG s
      JOIN SESSION_EXERCISE se ON s.session_exercise_id = se.id
      JOIN WORKOUT_SESSION ws ON se.session_id = ws.id
      WHERE se.exercise_id IN ($placeholders) AND s.completed = 1
      ORDER BY ws.started_at DESC, s.set_number DESC
    ''', exerciseIds);

    final map = <String, SetLog>{};
    for (final row in results) {
      final exId = row['exercise_id'] as String;
      if (!map.containsKey(exId)) {
        map[exId] = SetLog.fromMap(row);
      }
    }
    return map;
  }
}
