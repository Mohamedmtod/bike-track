import 'dart:io';

import 'package:bike_track/features/gym/data/category_repository.dart';
import 'package:bike_track/features/gym/data/exercise_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/data/workout_repository.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/models/workout_category.dart';
import 'package:bike_track/features/gym/presentation/screens/exercise_analytics_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/exercise_form_screen.dart';
import 'package:bike_track/features/gym/presentation/widgets/exercise_thumbnail_widget.dart';
import 'package:bike_track/features/gym/services/exercise_image_service.dart';
import 'package:bike_track/l10n/app_strings.dart';
import 'package:bike_track/l10n/locale_controller.dart';
import 'package:bike_track/theme/app_theme.dart';
import 'package:bike_track/theme/theme_controller.dart';
import 'package:flutter/material.dart';

class ExerciseLibraryScreen extends StatefulWidget {
  final GymDatabaseService? dbService;
  final ThemeController? themeController;
  final LocaleController? localeController;

  const ExerciseLibraryScreen({
    super.key,
    this.dbService,
    this.themeController,
    this.localeController,
  });

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  late final GymDatabaseService _dbService;
  late final ExerciseRepository _exerciseRepo;
  late final CategoryRepository _categoryRepo;
  late final WorkoutRepository _workoutRepo;

  final TextEditingController _searchController = TextEditingController();
  List<Exercise> _exercises = [];
  Map<String, String> _primaryMuscles = {};
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _dbService = widget.dbService ?? GymDatabaseService.instance;
    _exerciseRepo = ExerciseRepository(dbService: _dbService);
    _categoryRepo = CategoryRepository(dbService: _dbService);
    _workoutRepo = WorkoutRepository(dbService: _dbService);
    _loadExercises();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadExercises() async {
    try {
      if (!_dbService.isInitialized) {
        await _dbService.initialize();
      }
      final list = _searchQuery.trim().isEmpty
          ? await _exerciseRepo.getAllExercises()
          : await _exerciseRepo.searchExercises(_searchQuery);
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

  Future<void> _openCreateForm() async {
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
      await _loadExercises();
    }
  }

  Future<void> _openEditForm(Exercise exercise) async {
    final updated = await Navigator.of(context).push<Exercise>(
      MaterialPageRoute(
        builder: (_) => ExerciseFormScreen(
          exercise: exercise,
          dbService: _dbService,
          themeController: widget.themeController,
          localeController: widget.localeController,
        ),
      ),
    );
    if (updated != null) {
      await _loadExercises();
    }
  }

  Future<void> _confirmDeleteExercise(
    Exercise exercise,
    AppThemeTokens theme,
    bool isArabic,
  ) async {
    final historyCount = await _exerciseRepo.getWorkoutHistoryCount(exercise.id);
    if (!mounted) return;

    if (historyCount == 0) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: theme.surface,
          title: Text(
            isArabic ? 'حذف التمرين؟' : 'Delete Exercise?',
            style: TextStyle(color: theme.textPrimary),
          ),
          content: Text(
            isArabic
                ? 'سيتم حذف "${exercise.name}" نهائياً من مكتبتك.'
                : 'Remove "${exercise.name}" from your exercise library?',
            style: TextStyle(color: theme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                isArabic ? 'إلغاء' : 'Cancel',
                style: TextStyle(color: theme.textSecondary),
              ),
            ),
            ElevatedButton(
              key: const Key('confirm_delete_exercise_button'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                isArabic ? 'حذف' : 'Delete',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );

      if (confirm == true) {
        await _exerciseRepo.deleteExercise(exercise.id);
        await _loadExercises();
      }
      return;
    }

    // Exercise has workout history: warn user and offer Archive (safe) vs Permanent Delete
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.surface,
        title: Text(
          isArabic ? 'تحذير: يوجد سجل تمرين' : 'Workout History Exists',
          style: TextStyle(color: theme.textPrimary),
        ),
        content: Text(
          isArabic
              ? 'هذا التمرين مسجل في $historyCount جلسات سابقة.\n\n• الأرشفة: تخفي التمرين من المكتبة وتحتفظ بسجل الجلسات والأرقام القياسية.\n• الحذف النهائي: يحذف التمرين وكل مجموعاته المسجلة من السجل نهائياً.'
              : 'This exercise appears in $historyCount recorded workout entries.\n\n• Archive (Safe): Hides the exercise from your library while preserving all workout history & PRs.\n• Permanent Delete: Erases this exercise and its workout history forever.',
          style: TextStyle(color: theme.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: Text(
              isArabic ? 'إلغاء' : 'Cancel',
              style: TextStyle(color: theme.textSecondary),
            ),
          ),
          ElevatedButton(
            key: const Key('archive_exercise_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.primary,
              foregroundColor: theme.onPrimary,
            ),
            onPressed: () => Navigator.of(ctx).pop('archive'),
            child: Text(isArabic ? 'أرشفة (آمن)' : 'Archive (Safe)'),
          ),
          TextButton(
            key: const Key('request_permanent_delete_button'),
            onPressed: () => Navigator.of(ctx).pop('delete'),
            child: Text(
              isArabic ? 'حذف نهائي' : 'Delete Permanently',
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (action == 'archive') {
      await _exerciseRepo.archiveExercise(exercise.id);
      await _loadExercises();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: theme.surface,
            content: Text(
              isArabic
                  ? 'تمت أرشفة "${exercise.name}" مع الحفاظ على السجل.'
                  : 'Archived "${exercise.name}". Workout history preserved.',
              style: TextStyle(color: theme.textPrimary),
            ),
          ),
        );
      }
    } else if (action == 'delete' && mounted) {
      // Second explicit confirmation for permanent history deletion
      final finalConfirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: theme.surface,
          title: Text(
            isArabic ? 'تأكيد الحذف النهائي' : 'Confirm Permanent Deletion',
            style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
          ),
          content: Text(
            isArabic
                ? 'هل أنت متأكد تماماً؟ سيتم مسح "${exercise.name}" وكل تاريخه من جلساتك السابقة ولا يمكن التراجع.'
                : 'Are you absolutely sure? "${exercise.name}" and all $historyCount workout history entries will be permanently erased.',
            style: TextStyle(color: theme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                isArabic ? 'تراجع' : 'Keep History',
                style: TextStyle(color: theme.textSecondary),
              ),
            ),
            ElevatedButton(
              key: const Key('confirm_permanent_delete_button'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                isArabic ? 'نعم، احذف نهائياً' : 'Yes, Delete Forever',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );

      if (finalConfirm == true) {
        await _exerciseRepo.deleteExercise(exercise.id);
        await _loadExercises();
      }
    }
  }

  Future<void> _showExerciseDetails(
    Exercise exercise,
    AppThemeTokens theme,
    AppStrings strings,
    bool isArabic,
  ) async {
    final primaryMuscleId = _primaryMuscles[exercise.id];
    final categories = await _categoryRepo.getCategoriesForExercise(exercise.id);
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ExerciseThumbnailWidget(
                    exercise: exercise,
                    size: 50,
                    primaryMuscleGroup: primaryMuscleId,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.name,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (primaryMuscleId != null)
                              _pill(strings.muscleName(primaryMuscleId), theme.primary.withValues(alpha: 0.15), theme.primary),
                            _pill(exercise.laterality, theme.surfaceContainer, theme.textSecondary),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (categories.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: categories.map((WorkoutCategory c) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: c.color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: c.color.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        c.name,
                        style: TextStyle(
                          color: c.color,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (ExerciseImageService.isValidImageFile(exercise.imagePath)) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 170,
                    width: double.infinity,
                    child: Image.file(
                      File(exercise.imagePath!),
                      key: Key('library_detail_image_${exercise.id}'),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
              if (exercise.notes != null && exercise.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  isArabic ? 'الملاحظات' : 'NOTES',
                  style: TextStyle(
                    color: theme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  exercise.notes!,
                  style: TextStyle(color: theme.textPrimary, fontSize: 13),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.tertiary,
                        side: BorderSide(color: theme.tertiary.withValues(alpha: 0.5)),
                      ),
                      icon: const Icon(Icons.analytics_outlined, size: 18),
                      label: Text(isArabic ? 'التحليلات' : 'Analytics'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ExerciseAnalyticsScreen(
                              exerciseId: exercise.id,
                              dbService: _dbService,
                              themeController: widget.themeController,
                              localeController: widget.localeController,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primary,
                        foregroundColor: theme.onPrimary,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(isArabic ? 'للتمرين الحالي' : 'Add to Workout'),
                      onPressed: () async {
                        var active = await _workoutRepo.getActiveSession();
                        active ??= await _workoutRepo.startSession();
                        await _workoutRepo.addExerciseToSession(active.id, exercise.id);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: theme.surface,
                              content: Text(
                                isArabic
                                    ? 'تمت إضافة "${exercise.name}" للتمرين'
                                    : 'Added "${exercise.name}" to active workout',
                                style: TextStyle(color: theme.textPrimary),
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w500)),
    );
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
        title: Text(
          isArabic ? 'مكتبة تماريني' : 'My Exercises',
          style: TextStyle(color: theme.textPrimary, fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_exercise_fab'),
        heroTag: 'exercise_library_fab',
        backgroundColor: theme.primary,
        foregroundColor: theme.onPrimary,
        onPressed: _openCreateForm,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          isArabic ? 'تمرين جديد' : 'Add Exercise',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              key: const Key('exercise_search_field'),
              controller: _searchController,
              style: TextStyle(color: theme.textPrimary),
              decoration: InputDecoration(
                hintText: isArabic ? 'ابحث في تمارينك...' : 'Search exercises...',
                hintStyle: TextStyle(color: theme.textSecondary),
                prefixIcon: Icon(Icons.search_rounded, color: theme.textSecondary),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear_rounded, color: theme.textSecondary),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                          _loadExercises();
                        },
                      )
                    : null,
                filled: true,
                fillColor: theme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: theme.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: theme.border),
                ),
              ),
              onChanged: (val) {
                setState(() => _searchQuery = val);
                _loadExercises();
              },
            ),
          ),
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: theme.primary))
                : _exercises.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.fitness_center_rounded,
                                size: 48,
                                color: theme.textSecondary.withValues(alpha: 0.5),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? (isArabic ? 'لا توجد نتائج مطابقة.' : 'No matching exercises.')
                                    : (isArabic
                                        ? 'مكتبة التمارين فارغة.\nاضغط على + لإضافة أول تمرين لك.'
                                        : 'Your exercise library is empty.\nTap + to add your first custom exercise.'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: theme.textSecondary,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                        itemCount: _exercises.length,
                        itemBuilder: (ctx, index) {
                          final ex = _exercises[index];
                          final muscleId = _primaryMuscles[ex.id];
                          return Container(
                            key: Key('library_exercise_${ex.id}'),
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
                                horizontal: 14,
                                vertical: 6,
                              ),
                              leading: ExerciseThumbnailWidget(
                                exercise: ex,
                                size: 46,
                                primaryMuscleGroup: muscleId,
                              ),
                              title: Text(
                                ex.name,
                                style: TextStyle(
                                  color: theme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (muscleId != null)
                                      _pill(
                                        strings.muscleName(muscleId),
                                        theme.primary.withValues(alpha: 0.14),
                                        theme.primary,
                                      ),
                                    _pill(
                                      ex.laterality,
                                      theme.surfaceContainer,
                                      theme.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    key: Key('edit_exercise_${ex.id}'),
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      color: theme.tertiary,
                                      size: 20,
                                    ),
                                    onPressed: () => _openEditForm(ex),
                                  ),
                                  IconButton(
                                    key: Key('delete_exercise_${ex.id}'),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: Colors.redAccent,
                                      size: 20,
                                    ),
                                    onPressed: () => _confirmDeleteExercise(ex, theme, isArabic),
                                  ),
                                ],
                              ),
                              onTap: () => _showExerciseDetails(ex, theme, strings, isArabic),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
