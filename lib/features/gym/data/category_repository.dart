import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/models/workout_category.dart';
import 'package:sqflite/sqflite.dart';

class CategoryRepository {
  static int _idSequence = 0;
  final GymDatabaseService _dbService;

  CategoryRepository({GymDatabaseService? dbService})
      : _dbService = dbService ?? GymDatabaseService.instance;

  Database get _db => _dbService.database;

  Future<List<WorkoutCategory>> getAllCategories() async {
    final results = await _db.query(
      'WORKOUT_CATEGORY',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return results.map(WorkoutCategory.fromMap).toList();
  }

  Future<WorkoutCategory?> getCategoryById(String id) async {
    final results = await _db.query(
      'WORKOUT_CATEGORY',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (results.isEmpty) return null;
    return WorkoutCategory.fromMap(results.first);
  }

  Future<WorkoutCategory> createCategory({
    required String name,
    int? colorValue,
  }) async {
    final countResult = await _db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 as next_order FROM WORKOUT_CATEGORY',
    );
    final nextOrder = Sqflite.firstIntValue(countResult) ?? 0;

    final seq = _idSequence++;
    final category = WorkoutCategory(
      id: 'cat_${DateTime.now().microsecondsSinceEpoch}_$seq',
      name: name.trim(),
      colorValue: colorValue ?? WorkoutCategory.paletteColors.first,
      sortOrder: nextOrder,
      createdAt: DateTime.now().toUtc(),
    );

    await _db.insert('WORKOUT_CATEGORY', category.toMap());
    return category;
  }

  Future<void> updateCategory(WorkoutCategory category) async {
    await _db.update(
      'WORKOUT_CATEGORY',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  /// Deletes a category and its CATEGORY_EXERCISE join rows.
  /// Never deletes any EXERCISE rows.
  Future<void> deleteCategory(String id) async {
    await _db.delete(
      'WORKOUT_CATEGORY',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> reorderCategories(List<WorkoutCategory> orderedCategories) async {
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (int i = 0; i < orderedCategories.length; i++) {
        batch.update(
          'WORKOUT_CATEGORY',
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [orderedCategories[i].id],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Exercise>> getExercisesForCategory(String categoryId) async {
    final results = await _db.rawQuery('''
      SELECT e.*
      FROM EXERCISE e
      JOIN CATEGORY_EXERCISE ce ON e.id = ce.exercise_id
      WHERE ce.category_id = ? AND e.is_archived = 0
      ORDER BY ce.sort_order ASC, e.name ASC
    ''', [categoryId]);
    return results.map(Exercise.fromMap).toList();
  }

  Future<Map<String, int>> getExerciseCountsByCategory() async {
    final results = await _db.rawQuery('''
      SELECT ce.category_id, COUNT(*) as count
      FROM CATEGORY_EXERCISE ce
      JOIN EXERCISE e ON e.id = ce.exercise_id
      WHERE e.is_archived = 0
      GROUP BY ce.category_id
    ''');
    final map = <String, int>{};
    for (final row in results) {
      map[row['category_id'] as String] = (row['count'] as int?) ?? 0;
    }
    return map;
  }

  Future<List<WorkoutCategory>> getCategoriesForExercise(String exerciseId) async {
    final results = await _db.rawQuery('''
      SELECT wc.*
      FROM WORKOUT_CATEGORY wc
      JOIN CATEGORY_EXERCISE ce ON wc.id = ce.category_id
      WHERE ce.exercise_id = ?
      ORDER BY wc.sort_order ASC, wc.created_at ASC
    ''', [exerciseId]);
    return results.map(WorkoutCategory.fromMap).toList();
  }

  Future<void> addExerciseToCategory(String categoryId, String exerciseId) async {
    final orderRes = await _db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 as next_order FROM CATEGORY_EXERCISE WHERE category_id = ?',
      [categoryId],
    );
    final nextOrder = Sqflite.firstIntValue(orderRes) ?? 0;

    await _db.insert(
      'CATEGORY_EXERCISE',
      {
        'category_id': categoryId,
        'exercise_id': exerciseId,
        'sort_order': nextOrder,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> addExercisesToCategory(String categoryId, List<String> exerciseIds) async {
    if (exerciseIds.isEmpty) return;
    await _db.transaction((txn) async {
      final orderRes = await txn.rawQuery(
        'SELECT COALESCE(MAX(sort_order), -1) + 1 as next_order FROM CATEGORY_EXERCISE WHERE category_id = ?',
        [categoryId],
      );
      int nextOrder = Sqflite.firstIntValue(orderRes) ?? 0;

      final batch = txn.batch();
      for (final exId in exerciseIds) {
        batch.insert(
          'CATEGORY_EXERCISE',
          {
            'category_id': categoryId,
            'exercise_id': exId,
            'sort_order': nextOrder++,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> removeExerciseFromCategory(String categoryId, String exerciseId) async {
    await _db.delete(
      'CATEGORY_EXERCISE',
      where: 'category_id = ? AND exercise_id = ?',
      whereArgs: [categoryId, exerciseId],
    );
  }

  Future<void> reorderExercisesInCategory(
    String categoryId,
    List<Exercise> orderedExercises,
  ) async {
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (int i = 0; i < orderedExercises.length; i++) {
        batch.update(
          'CATEGORY_EXERCISE',
          {'sort_order': i},
          where: 'category_id = ? AND exercise_id = ?',
          whereArgs: [categoryId, orderedExercises[i].id],
        );
      }
      await batch.commit(noResult: true);
    });
  }
}

