import 'package:bike_track/features/gym/data/category_repository.dart';
import 'package:bike_track/features/gym/data/exercise_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/data/workout_repository.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/models/workout_category.dart';
import 'package:bike_track/features/gym/presentation/screens/active_workout_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/exercise_analytics_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/exercise_form_screen.dart';
import 'package:bike_track/features/gym/presentation/widgets/exercise_thumbnail_widget.dart';
import 'package:bike_track/l10n/app_strings.dart';
import 'package:bike_track/l10n/locale_controller.dart';
import 'package:bike_track/theme/app_theme.dart';
import 'package:bike_track/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CategoryDetailScreen extends StatefulWidget {
  final WorkoutCategory category;
  final GymDatabaseService? dbService;
  final ThemeController? themeController;
  final LocaleController? localeController;

  const CategoryDetailScreen({
    super.key,
    required this.category,
    this.dbService,
    this.themeController,
    this.localeController,
  });

  @override
  State<CategoryDetailScreen> createState() => _CategoryDetailScreenState();
}

class _CategoryDetailScreenState extends State<CategoryDetailScreen> {
  late final GymDatabaseService _dbService;
  late final CategoryRepository _categoryRepo;
  late final ExerciseRepository _exerciseRepo;
  late final WorkoutRepository _workoutRepo;

  List<Exercise> _exercises = [];
  Map<String, String> _primaryMuscles = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _dbService = widget.dbService ?? GymDatabaseService.instance;
    _categoryRepo = CategoryRepository(dbService: _dbService);
    _exerciseRepo = ExerciseRepository(dbService: _dbService);
    _workoutRepo = WorkoutRepository(dbService: _dbService);
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      if (!_dbService.isInitialized) {
        await _dbService.initialize();
      }
      final list = await _categoryRepo.getExercisesForCategory(widget.category.id);
      final muscleMap = await _exerciseRepo.getPrimaryMuscleMap();

      if (mounted) {
        setState(() {
          _exercises = list;
          _primaryMuscles = muscleMap;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openAddExercisesPicker(AppThemeTokens theme, bool isArabic) async {
    final allExercises = await _exerciseRepo.getAllExercises();
    if (!mounted) return;

    final existingIds = _exercises.map((e) => e.id).toSet();
    final selectedIds = <String>{};

    await showModalBottomSheet(
      context: context,
      backgroundColor: theme.surface,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final available = allExercises.where((e) => !existingIds.contains(e.id)).toList();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'إضافة تمارين إلى ${widget.category.name}'
                              : 'Add Exercises to ${widget.category.name}',
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final created = await Navigator.of(context).push<Exercise>(
                            MaterialPageRoute(
                              builder: (_) => ExerciseFormScreen(
                                dbService: _dbService,
                                themeController: widget.themeController,
                                localeController: widget.localeController,
                              ),
                            ),
                          );
                          if (created != null) {
                            await _categoryRepo.addExerciseToCategory(
                              widget.category.id,
                              created.id,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            await _loadData();
                          }
                        },
                        icon: Icon(Icons.add, size: 18, color: theme.primary),
                        label: Text(
                          isArabic ? 'جديد' : 'New',
                          style: TextStyle(color: theme.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: available.isEmpty
                        ? Center(
                            child: Text(
                              allExercises.isEmpty
                                  ? (isArabic
                                      ? 'مكتبة التمارين فارغة. أنشئ تمريناً أولاً.'
                                      : 'Exercise library is empty. Create an exercise first.')
                                  : (isArabic
                                      ? 'جميع تمارينك مضافة بالفعل لهذا التصنيف.'
                                      : 'All library exercises are already in this category.'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: theme.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            itemCount: available.length,
                            separatorBuilder: (_, _) => Divider(color: theme.border),
                            itemBuilder: (_, index) {
                              final ex = available[index];
                              final checked = selectedIds.contains(ex.id);
                              return CheckboxListTile(
                                key: Key('pick_exercise_${ex.id}'),
                                value: checked,
                                activeColor: theme.primary,
                                checkColor: theme.onPrimary,
                                secondary: ExerciseThumbnailWidget(
                                  exercise: ex,
                                  size: 40,
                                  primaryMuscleGroup: _primaryMuscles[ex.id],
                                ),
                                title: Text(
                                  ex.name,
                                  style: TextStyle(color: theme.textPrimary, fontSize: 14),
                                ),
                                subtitle: Text(
                                  ex.laterality,
                                  style: TextStyle(color: theme.textSecondary, fontSize: 12),
                                ),
                                onChanged: (val) {
                                  setSheetState(() {
                                    if (val == true) {
                                      selectedIds.add(ex.id);
                                    } else {
                                      selectedIds.remove(ex.id);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                  if (available.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        key: const Key('confirm_add_exercises_button'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primary,
                          foregroundColor: theme.onPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: selectedIds.isEmpty
                            ? null
                            : () async {
                                await _categoryRepo.addExercisesToCategory(
                                  widget.category.id,
                                  selectedIds.toList(),
                                );
                                if (ctx.mounted) Navigator.of(ctx).pop();
                                await _loadData();
                              },
                        child: Text(
                          isArabic
                              ? 'إضافة (${selectedIds.length})'
                              : 'Add Selected (${selectedIds.length})',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _removeExercise(Exercise exercise) async {
    await _categoryRepo.removeExerciseFromCategory(widget.category.id, exercise.id);
    await _loadData();
  }

  Future<void> _onReorderItem(int oldIndex, int newIndex) async {
    HapticFeedback.selectionClick();
    setState(() {
      final item = _exercises.removeAt(oldIndex);
      _exercises.insert(newIndex, item);
    });
    await _categoryRepo.reorderExercisesInCategory(widget.category.id, _exercises);
  }

  Future<void> _startWorkoutFromCategory() async {
    if (_exercises.isEmpty) return;
    HapticFeedback.mediumImpact();
    var session = await _workoutRepo.getActiveSession();
    session ??= await _workoutRepo.startSession(notes: widget.category.name);

    final existing = await _workoutRepo.getSessionExercises(session.id);
    final existingIds = existing.map((se) => se.exerciseId).toSet();

    for (final ex in _exercises) {
      if (!existingIds.contains(ex.id)) {
        await _workoutRepo.addExerciseToSession(session.id, ex.id);
      }
    }

    if (mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ActiveWorkoutScreen(
            sessionId: session!.id,
            dbService: _dbService,
            themeController: widget.themeController,
            localeController: widget.localeController,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final Listenable? notifier = widget.themeController != null && widget.localeController != null
        ? Listenable.merge([widget.themeController!, widget.localeController!])
        : (widget.themeController ?? widget.localeController);

    if (notifier != null) {
      return ListenableBuilder(
        listenable: notifier,
        builder: (context, _) => _buildScaffold(context),
      );
    }
    return _buildScaffold(context);
  }

  Widget _buildScaffold(BuildContext context) {
    final isArabic = widget.localeController?.isArabic ??
        (Localizations.maybeLocaleOf(context)?.languageCode == 'ar');
    final strings = widget.localeController?.strings ?? AppStrings.fromIsArabic(isArabic);
    final theme = widget.themeController?.tokens ?? AppTheme.of(context);

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: theme.background,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textPrimary),
        title: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: widget.category.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.category.name,
                style: TextStyle(color: theme.textPrimary, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (_exercises.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                key: const Key('start_category_workout_button'),
                onPressed: _startWorkoutFromCategory,
                icon: Icon(Icons.play_arrow_rounded, color: theme.primary, size: 20),
                label: Text(
                  isArabic ? 'ابدأ' : 'Start',
                  style: TextStyle(color: theme.primary, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_exercises_to_category_button'),
        heroTag: 'category_detail_fab',
        backgroundColor: theme.primary,
        foregroundColor: theme.onPrimary,
        onPressed: () => _openAddExercisesPicker(theme, isArabic),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          isArabic ? 'إضافة تمارين' : 'Add Exercises',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: theme.primary))
          : _exercises.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      isArabic
                          ? 'لا توجد تمارين في هذا التصنيف.\nاضغط على + لإضافة تمارين من مكتبتك.'
                          : 'No exercises in this category.\nTap + Add Exercises to choose from your library.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: theme.textSecondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  buildDefaultDragHandles: false,
                  itemCount: _exercises.length,
                  onReorderItem: _onReorderItem,
                  itemBuilder: (ctx, index) {
                    final ex = _exercises[index];
                    final muscleId = _primaryMuscles[ex.id];
                    return Container(
                      key: Key('category_exercise_${ex.id}'),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: theme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: theme.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        color: Colors.transparent,
                        child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        leading: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ReorderableDragStartListener(
                              index: index,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  color: theme.textSecondary,
                                ),
                              ),
                            ),
                            ExerciseThumbnailWidget(
                              exercise: ex,
                              size: 42,
                              primaryMuscleGroup: muscleId,
                            ),
                          ],
                        ),
                        title: Text(
                          ex.name,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          muscleId != null
                              ? '${strings.muscleName(muscleId)} • ${ex.laterality}'
                              : ex.laterality,
                          style: TextStyle(color: theme.textSecondary, fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.insights_rounded,
                                color: theme.tertiary,
                                size: 20,
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ExerciseAnalyticsScreen(
                                      exerciseId: ex.id,
                                      dbService: _dbService,
                                      themeController: widget.themeController,
                                      localeController: widget.localeController,
                                    ),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              key: Key('remove_from_category_${ex.id}'),
                              icon: Icon(
                                Icons.remove_circle_outline_rounded,
                                color: theme.textSecondary,
                                size: 20,
                              ),
                              tooltip: isArabic ? 'إزالة من التصنيف' : 'Remove from category',
                              onPressed: () => _removeExercise(ex),
                            ),
                          ],
                        ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
