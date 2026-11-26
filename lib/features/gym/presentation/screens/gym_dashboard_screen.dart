import 'dart:io';

import 'package:bike_track/features/gym/data/category_repository.dart';
import 'package:bike_track/features/gym/data/exercise_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/data/muscle_repository.dart';
import 'package:bike_track/features/gym/data/workout_repository.dart';
import 'package:bike_track/features/gym/models/muscle.dart';
import 'package:bike_track/features/gym/models/workout_category.dart';
import 'package:bike_track/features/gym/models/workout_session.dart';
import 'package:bike_track/features/gym/presentation/screens/active_workout_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/category_detail_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/category_list_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/exercise_library_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/muscle_3d_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/muscle_detail_screen.dart';
import 'package:bike_track/features/gym/services/gym_backup_service.dart';
import 'package:bike_track/l10n/app_strings.dart';
import 'package:bike_track/l10n/locale_controller.dart';
import 'package:bike_track/theme/app_theme.dart';
import 'package:bike_track/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class GymDashboardScreen extends StatefulWidget {
  final GymDatabaseService? dbService;
  final GymBackupService? backupService;
  final ThemeController? themeController;
  final LocaleController? localeController;

  const GymDashboardScreen({
    super.key,
    this.dbService,
    this.backupService,
    this.themeController,
    this.localeController,
  });

  @override
  State<GymDashboardScreen> createState() => _GymDashboardScreenState();
}

class _GymDashboardScreenState extends State<GymDashboardScreen> {
  late final GymDatabaseService _dbService;
  late final MuscleRepository _muscleRepo;
  late final WorkoutRepository _workoutRepo;
  late final ExerciseRepository _exerciseRepo;
  late final CategoryRepository _categoryRepo;
  late final GymBackupService _backupService;

  AppThemeTokens get _theme =>
      widget.themeController?.tokens ?? AppTheme.of(context);

  bool _isLoading = true;
  bool _isExportingBackup = false;
  WorkoutSession? _activeSession;
  List<WorkoutSession> _recentSessions = [];
  List<Muscle> _muscles = [];
  List<WorkoutCategory> _categories = [];
  int _exerciseCount = 0;
  String _selectedCategory = 'all';

  List<Muscle> get _filteredMuscles {
    if (_selectedCategory == 'all') return _muscles;
    return _muscles.where((m) {
      final reg = m.anatomyRegion.toLowerCase();
      switch (_selectedCategory) {
        case 'upper':
          return reg.contains('chest') ||
              reg.contains('back') ||
              reg.contains('shoulder') ||
              reg.contains('arm') ||
              reg.contains('forearm');
        case 'lower':
          return reg.contains('thigh') ||
              reg.contains('leg') ||
              reg.contains('hip') ||
              reg.contains('calf');
        case 'core':
          return reg.contains('core') || reg.contains('ab');
        default:
          return true;
      }
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _dbService = widget.dbService ?? GymDatabaseService.instance;
    _muscleRepo = MuscleRepository(dbService: _dbService);
    _workoutRepo = WorkoutRepository(dbService: _dbService);
    _exerciseRepo = ExerciseRepository(dbService: _dbService);
    _categoryRepo = CategoryRepository(dbService: _dbService);
    _backupService =
        widget.backupService ?? GymBackupService(dbService: _dbService);
    _refreshData();
  }

  Future<void> _refreshData() async {
    try {
      if (!_dbService.isInitialized) {
        await _dbService.initialize();
      }
      final active = await _workoutRepo.getActiveSession();
      final recent = await _workoutRepo.getRecentSessions(limit: 5);
      final muscles = await _muscleRepo.getAllMuscles();
      final exercises = await _exerciseRepo.getAllExercises();
      final categories = await _categoryRepo.getAllCategories();

      if (mounted) {
        setState(() {
          _activeSession = active;
          _recentSessions = recent;
          _muscles = muscles;
          _exerciseCount = exercises.length;
          _categories = categories;
          _isLoading = false;
        });
      }
    } catch (e, stack) {
      debugPrint('_exportBackup error: $e\n$stack');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _exportBackup() async {
    if (_isExportingBackup) return;
    HapticFeedback.mediumImpact();
    setState(() => _isExportingBackup = true);

    try {
      final backupFile = await _backupService.createBackupFile();
      if (!mounted) return;

      final fileName = backupFile.path.split(Platform.pathSeparator).last;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _theme.surface,
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF34C759),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Backup created: $fileName',
                  style: TextStyle(color: _theme.textPrimary, fontSize: 13),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );

      await _backupService.exportBackupToFiles(backupFile: backupFile);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: _theme.surface,
            content: Text(
              'Failed to export backup: $e',
              style: TextStyle(color: _theme.error, fontSize: 13),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExportingBackup = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final listenable = Listenable.merge([
      if (widget.themeController != null) widget.themeController!,
      if (widget.localeController != null) widget.localeController!,
    ]);

    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final theme =
            widget.themeController?.currentTheme ?? AppTheme.of(context);
        final strings =
            widget.localeController?.strings ?? AppStrings.of(context);
        final isArabic = strings.isArabic;

        final bgDark = theme.background;
        final cardDark = theme.surface;
        final accentLime = theme.primary;
        final accentCyan = theme.tertiary;

        return Scaffold(
          backgroundColor: bgDark,
          appBar: AppBar(
            backgroundColor: bgDark,
            elevation: 0,
            title: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.fitness_center_rounded,
                    color: accentLime,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'ProBike Gym',
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                key: const Key('gym_backup_button'),
                icon: _isExportingBackup
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accentCyan,
                        ),
                      )
                    : Icon(Icons.backup_rounded, color: accentCyan),
                tooltip: isArabic
                    ? 'نسخة احتياطية للبيانات'
                    : 'Export Database Backup',
                onPressed: _exportBackup,
              ),
              IconButton(
                icon: Icon(Icons.refresh_rounded, color: theme.textSecondary),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _refreshData();
                },
              ),
            ],
            iconTheme: IconThemeData(color: theme.textPrimary),
          ),
          body: _isLoading
              ? Center(child: CircularProgressIndicator(color: accentLime))
              : RefreshIndicator(
                  onRefresh: _refreshData,
                  color: accentLime,
                  backgroundColor: cardDark,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    children: [
                      // Active Workout Banner (if in progress)
                      if (_activeSession != null) ...[
                        _buildActiveSessionCard(cardDark, accentLime),
                        const SizedBox(height: 12),
                      ],

                      // 3D Muscle Map Entry Hero Card
                      _build3DHeroCard(cardDark, accentCyan),
                      const SizedBox(height: 12),

                      // Custom Library & Categories Entry Row
                      _buildLibraryAndCategoriesRow(theme, isArabic),
                      const SizedBox(height: 12),

                      // Quick Categories Strip (if user has created categories)
                      if (_categories.isNotEmpty) ...[
                        _buildQuickCategoriesStrip(theme, isArabic),
                        const SizedBox(height: 12),
                      ],

                      // Start Free Workout Action
                      _buildStartWorkoutCard(accentLime),
                      const SizedBox(height: 16),

                      // Muscle Groups Section Header & Count
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'MUSCLE GROUPS (المجموعات العضلية)',
                              style: TextStyle(
                                color: theme.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_filteredMuscles.length} Groups',
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Muscle Category Filter Chips
                      _buildMuscleCategoryFilter(theme, isArabic),
                      const SizedBox(height: 10),

                      _buildMuscleGroupsGrid(cardDark, accentLime),
                      const SizedBox(height: 20),

                      // Recent Sessions Section
                      Text(
                        isArabic ? 'آخر الجلسات' : 'RECENT WORKOUTS',
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildRecentWorkoutsSection(theme, isArabic),
                      const SizedBox(height: 24),

                      // Manual Database Backup Card (GYM-P4-004)
                      _buildBackupCard(theme, isArabic),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _buildActiveSessionCard(Color cardDark, Color accentLime) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accentLime.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: accentLime.withValues(alpha: 0.1),
            blurRadius: 12,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accentLime.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.play_arrow_rounded, color: accentLime, size: 24),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Workout In Progress',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Tap to resume logging sets',
                  style: TextStyle(color: Color(0xFF8E9BAE), fontSize: 13),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accentLime,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => ActiveWorkoutScreen(
                        sessionId: _activeSession!.id,
                        dbService: _dbService,
                        themeController: widget.themeController,
                        localeController: widget.localeController,
                      ),
                    ),
                  )
                  .then((_) => _refreshData());
            },
            child: const Text(
              'RESUME',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _build3DHeroCard(Color cardDark, Color accentCyan) {
    return GestureDetector(
      key: const Key('open_3d_muscle_map_button'),
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => Muscle3DScreen(
              dbService: _dbService,
              themeController: widget.themeController,
              localeController: widget.localeController,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: cardDark,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accentCyan.withValues(alpha: 0.25)),
          gradient: LinearGradient(
            colors: [cardDark, accentCyan.withValues(alpha: 0.10)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: accentCyan.withValues(alpha: 0.12),
              blurRadius: 18,
              spreadRadius: 1,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accentCyan.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accentCyan.withValues(alpha: 0.35)),
              ),
              child: Icon(
                Icons.view_in_ar_rounded,
                color: accentCyan,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      const Text(
                        'Interactive 3D Body',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: accentCyan.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: accentCyan.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          '3D',
                          style: TextStyle(
                            color: accentCyan,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Explore 126 muscles & view heatmap',
                    style: TextStyle(color: Color(0xFF8E9BAE), fontSize: 13),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF8E9BAE)),
          ],
        ),
      ),
    );
  }

  Widget _buildLibraryAndCategoriesRow(AppThemeTokens theme, bool isArabic) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            key: const Key('open_my_exercises_button'),
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => ExerciseLibraryScreen(
                        dbService: _dbService,
                        themeController: widget.themeController,
                        localeController: widget.localeController,
                      ),
                    ),
                  )
                  .then((_) => _refreshData());
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.list_alt_rounded,
                      color: theme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isArabic ? 'تماريني' : 'My Exercises',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          isArabic ? '$_exerciseCount تمرين' : '$_exerciseCount saved',
                          style: TextStyle(
                            color: theme.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            key: const Key('open_my_categories_button'),
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => CategoryListScreen(
                        dbService: _dbService,
                        themeController: widget.themeController,
                        localeController: widget.localeController,
                      ),
                    ),
                  )
                  .then((_) => _refreshData());
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.tertiary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.folder_special_rounded,
                      color: theme.tertiary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isArabic ? 'التصنيفات' : 'My Categories',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          isArabic ? '${_categories.length} تصنيف' : '${_categories.length} groups',
                          style: TextStyle(
                            color: theme.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickCategoriesStrip(AppThemeTokens theme, bool isArabic) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = _categories[index];
          return ActionChip(
            key: Key('dashboard_category_${cat.id}'),
            backgroundColor: cat.color.withValues(alpha: 0.14),
            side: BorderSide(color: cat.color.withValues(alpha: 0.5)),
            avatar: CircleAvatar(
              backgroundColor: cat.color,
              radius: 5,
            ),
            label: Text(
              cat.name,
              style: TextStyle(
                color: theme.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => CategoryDetailScreen(
                        category: cat,
                        dbService: _dbService,
                        themeController: widget.themeController,
                        localeController: widget.localeController,
                      ),
                    ),
                  )
                  .then((_) => _refreshData());
            },
          );
        },
      ),
    );
  }

  Widget _buildStartWorkoutCard(Color accentLime) {
    return SizedBox(
      height: 52,
      child: ElevatedButton.icon(
        key: const Key('start_free_workout_button'),
        style: ElevatedButton.styleFrom(
          backgroundColor: accentLime,
          foregroundColor: Colors.black,
          elevation: 2,
          shadowColor: accentLime.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: const Icon(Icons.play_arrow_rounded, size: 26, color: Colors.black),
        label: const Text(
          'Start Free Workout (بدء تمرين حر)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.3),
        ),
        onPressed: () async {
          HapticFeedback.mediumImpact();
          final session = await _workoutRepo.startSession();
          if (mounted) {
            Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (_) => ActiveWorkoutScreen(
                      sessionId: session.id,
                      dbService: _dbService,
                      themeController: widget.themeController,
                      localeController: widget.localeController,
                    ),
                  ),
                )
                .then((_) => _refreshData());
          }
        },
      ),
    );
  }

  Widget _buildMuscleCategoryFilter(AppThemeTokens theme, bool isArabic) {
    final categories = [
      {'id': 'all', 'label': isArabic ? 'الكل' : 'All'},
      {'id': 'upper', 'label': isArabic ? 'العلوي' : 'Upper Body'},
      {'id': 'lower', 'label': isArabic ? 'السفلي' : 'Lower Body'},
      {'id': 'core', 'label': isArabic ? 'الجذع' : 'Core'},
    ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = _selectedCategory == cat['id'];
          return ChoiceChip(
            label: Text(
              cat['label'] as String,
              style: TextStyle(
                color: isSelected ? Colors.black : theme.textSecondary,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 12,
              ),
            ),
            selected: isSelected,
            selectedColor: theme.primary,
            backgroundColor: theme.surface,
            side: BorderSide(
              color: isSelected ? theme.primary : theme.border,
              width: 1,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            onSelected: (val) {
              if (val) {
                HapticFeedback.selectionClick();
                setState(() => _selectedCategory = cat['id'] as String);
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildMuscleGroupsGrid(Color cardDark, Color accentLime) {
    final displayMuscles = _filteredMuscles;
    if (displayMuscles.isEmpty) {
      return const SizedBox.shrink();
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: displayMuscles.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.3,
      ),
      itemBuilder: (context, index) {
        final muscle = displayMuscles[index];
        return GestureDetector(
          key: Key('muscle_chip_${muscle.id}'),
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MuscleDetailScreen(
                  muscleId: muscle.id,
                  dbService: _dbService,
                  themeController: widget.themeController,
                  localeController: widget.localeController,
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: cardDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.fitness_center,
                    size: 16,
                    color: Color(0xFF8E9BAE),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        muscle.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        muscle.anatomyRegion,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF8E9BAE),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRecentWorkoutsSection(AppThemeTokens theme, bool isArabic) {
    if (_recentSessions.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.border),
        ),
        child: Center(
          child: Text(
            isArabic
                ? 'لا توجد جلسات مكتملة بعد.\nاضغط على "بدء تمرين حر" لتسجيل تمارينك!'
                : 'No completed workouts yet.\nTap "Start Free Workout" to record your sets!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
      );
    }

    final dateFormat = DateFormat('EEE, MMM d · h:mm a');

    return Column(
      children: _recentSessions.map((s) {
        final formattedDate = dateFormat.format(s.startedAt.toLocal());
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_rounded, color: theme.primary, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formattedDate,
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isArabic
                          ? 'المدة: ${s.duration.inMinutes} دقيقة'
                          : 'Duration: ${s.duration.inMinutes} mins',
                      style: TextStyle(
                        color: theme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: theme.textSecondary, size: 18),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildBackupCard(AppThemeTokens theme, bool isArabic) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.tertiary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.storage_rounded, color: theme.tertiary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isArabic ? 'نسخة احتياطية للبيانات' : 'Database Backup',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isArabic
                      ? 'حفظ وتصدير التمارين غير المتصلة'
                      : 'Offline SQLite database export',
                  style: TextStyle(color: theme.textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          ElevatedButton(
            key: const Key('export_backup_card_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.tertiary.withValues(alpha: 0.2),
              foregroundColor: theme.tertiary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(60, 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: _isExportingBackup ? null : _exportBackup,
            child: _isExportingBackup
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.tertiary,
                    ),
                  )
                : Text(
                    isArabic ? 'تصدير' : 'Export',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
