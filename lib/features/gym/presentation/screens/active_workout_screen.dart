import 'dart:async';

import 'package:bike_track/features/gym/data/category_repository.dart';
import 'package:bike_track/features/gym/data/exercise_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/data/workout_repository.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/models/set_log.dart';
import 'package:bike_track/features/gym/models/workout_category.dart';
import 'package:bike_track/features/gym/models/workout_session.dart';
import 'package:bike_track/features/gym/presentation/screens/exercise_form_screen.dart';
import 'package:bike_track/features/gym/services/audio_session_coordinator.dart';
import 'package:bike_track/features/gym/services/gym_live_activity_service.dart';
import 'package:bike_track/features/gym/presentation/widgets/exercise_thumbnail_widget.dart';
import 'package:bike_track/l10n/app_strings.dart';
import 'package:bike_track/l10n/locale_controller.dart';
import 'package:bike_track/theme/app_theme.dart';
import 'package:bike_track/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ActiveWorkoutScreen extends StatefulWidget {
  final String sessionId;
  final GymDatabaseService? dbService;
  final ThemeController? themeController;
  final LocaleController? localeController;

  const ActiveWorkoutScreen({
    super.key,
    required this.sessionId,
    this.dbService,
    this.themeController,
    this.localeController,
  });

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutExerciseItem {
  SessionExercise sessionExercise;
  Exercise exercise;
  final List<SetLog> sets;
  SetLog? ghostSet;

  _ActiveWorkoutExerciseItem({
    required this.sessionExercise,
    required this.exercise,
    required this.sets,
    this.ghostSet,
  });
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen> {
  late final GymDatabaseService _dbService;
  late final WorkoutRepository _workoutRepo;
  late final ExerciseRepository _exerciseRepo;
  late final CategoryRepository _categoryRepo;

  AppThemeTokens get _theme =>
      widget.themeController?.tokens ?? AppTheme.of(context);

  WorkoutSession? _session;
  List<_ActiveWorkoutExerciseItem> _exerciseItems = [];
  bool _isLoading = true;

  // Live session elapsed duration timer
  Timer? _durationTimer;
  Duration _elapsed = Duration.zero;

  // Monotonic rest countdown timer
  Timer? _restTimer;
  DateTime? _restTargetEndTime;
  int _restSecondsRemaining = 0;
  int _initialRestDuration = 90;

  // Auto-scroll controller: scrolls to the next exercise card after completing a set
  final ScrollController _exerciseListController = ScrollController();

  @override
  void initState() {
    super.initState();
    _dbService = widget.dbService ?? GymDatabaseService.instance;
    _workoutRepo = WorkoutRepository(dbService: _dbService);
    _exerciseRepo = ExerciseRepository(dbService: _dbService);
    _categoryRepo = CategoryRepository(dbService: _dbService);
    AppAudioSessionCoordinator.instance.initialize();
    _loadSessionData();
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _restTimer?.cancel();
    _exerciseListController.dispose();
    GymLiveActivityService.instance.endRestTimerActivity();
    super.dispose();
  }

  Future<void> _loadSessionData() async {
    try {
      if (!_dbService.isInitialized) {
        await _dbService.initialize();
      }

      final session = await _workoutRepo.getActiveSession();
      if (session == null || session.id != widget.sessionId) {
        final allRecent = await _workoutRepo.getRecentSessions(limit: 10);
        final found = allRecent
            .where((s) => s.id == widget.sessionId)
            .firstOrNull;
        _session = found ?? session;
      } else {
        _session = session;
      }

      if (_session != null) {
        _elapsed = DateTime.now().difference(_session!.startedAt.toLocal());
        _startDurationTimer();

        // Resume rest countdown if active in database
        if (_session!.restEndsAtUtc != null) {
          final diff = _session!.restEndsAtUtc!
              .difference(DateTime.now().toUtc())
              .inSeconds;
          if (diff > 0) {
            _startRestTimer(duration: diff, persist: false);
          }
        }
      }

      final sessionExercises = await _workoutRepo.getSessionExercises(
        widget.sessionId,
      );
      // Include archived exercises when loading historical/in-progress sessions
      final allExercises = await _exerciseRepo.getAllExercises(
        includeArchived: true,
      );
      final exerciseMap = {for (final e in allExercises) e.id: e};

      // Query ghost performances for exercises
      final targetExerciseIds = sessionExercises
          .map((se) => se.performedExerciseId ?? se.exerciseId)
          .toList();
      final ghostMap = await _exerciseRepo.getLastPerformanceForExercises(
        targetExerciseIds,
      );

      final items = <_ActiveWorkoutExerciseItem>[];
      for (final se in sessionExercises) {
        final effectiveExId = se.performedExerciseId ?? se.exerciseId;
        final ex = exerciseMap[effectiveExId] ?? exerciseMap[se.exerciseId];
        if (ex != null) {
          final sets = await _workoutRepo.getSetsForSessionExercise(se.id);
          items.add(
            _ActiveWorkoutExerciseItem(
              sessionExercise: se,
              exercise: ex,
              sets: sets,
              ghostSet: ghostMap[ex.id],
            ),
          );
        }
      }

      if (mounted) {
        setState(() {
          _exerciseItems = items;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _session != null) {
        setState(() {
          _elapsed = DateTime.now().difference(_session!.startedAt.toLocal());
        });
      }
    });
  }

  void _startRestTimer({
    int duration = 90,
    bool persist = true,
    String? exerciseName,
    int? setNumber,
  }) {
    HapticFeedback.mediumImpact();
    _initialRestDuration = duration > 0 ? duration : 90;
    _restTargetEndTime = DateTime.now().add(Duration(seconds: duration));
    _restTimer?.cancel();

    if (persist) {
      _workoutRepo.updateRestEndsAt(
        widget.sessionId,
        _restTargetEndTime,
        durationSeconds: duration,
      );
    }

    GymLiveActivityService.instance.startRestTimerActivity(
      restDurationSeconds: duration,
      endsAtUtc: _restTargetEndTime!,
      exerciseName: exerciseName,
      setNumber: setNumber,
    );

    setState(() {
      _restSecondsRemaining = duration;
    });

    _restTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      if (_restTargetEndTime == null) {
        timer.cancel();
        return;
      }
      final remaining = _restTargetEndTime!
          .difference(DateTime.now())
          .inSeconds;
      if (remaining <= 0) {
        timer.cancel();
        HapticFeedback.heavyImpact();
        AppAudioSessionCoordinator.instance.playRestCompleteSound();
        GymLiveActivityService.instance.endRestTimerActivity();
        _workoutRepo.updateRestEndsAt(widget.sessionId, null);
        if (mounted) {
          setState(() {
            _restSecondsRemaining = 0;
            _restTargetEndTime = null;
          });
        }
      } else {
        if (mounted && remaining != _restSecondsRemaining) {
          setState(() {
            _restSecondsRemaining = remaining;
          });
        }
      }
    });
  }

  void _addRestTime(int seconds) {
    if (_restTargetEndTime != null) {
      _restTargetEndTime = _restTargetEndTime!.add(Duration(seconds: seconds));
      final remaining = _restTargetEndTime!
          .difference(DateTime.now())
          .inSeconds;
      if (remaining <= 0) {
        _skipRestTimer();
        return;
      }
      _initialRestDuration = (_initialRestDuration + seconds).clamp(10, 600);
      _workoutRepo.updateRestEndsAt(
        widget.sessionId,
        _restTargetEndTime,
        durationSeconds: remaining,
      );
      GymLiveActivityService.instance.startRestTimerActivity(
        restDurationSeconds: remaining,
        endsAtUtc: _restTargetEndTime!,
      );
      setState(() {
        _restSecondsRemaining = remaining;
      });
    }
  }

  void _skipRestTimer() {
    _restTimer?.cancel();
    _restTargetEndTime = null;
    GymLiveActivityService.instance.endRestTimerActivity();
    _workoutRepo.updateRestEndsAt(widget.sessionId, null);
    setState(() => _restSecondsRemaining = 0);
  }

  Future<void> _addExerciseToWorkout(Exercise exercise) async {
    HapticFeedback.lightImpact();
    final se = await _workoutRepo.addExerciseToSession(
      widget.sessionId,
      exercise.id,
    );
    final ghost = (await _exerciseRepo.getLastPerformanceForExercises([
      exercise.id,
    ]))[exercise.id];

    final newItem = _ActiveWorkoutExerciseItem(
      sessionExercise: se,
      exercise: exercise,
      sets: [],
      ghostSet: ghost,
    );

    setState(() {
      _exerciseItems.add(newItem);
    });

    // Automatically add first set for quick entry
    await _addSetToExercise(newItem);
  }

  Future<void> _addSetToExercise(_ActiveWorkoutExerciseItem item) async {
    HapticFeedback.lightImpact();
    final nextSetNum = item.sets.length + 1;
    final lastSet = item.sets.isNotEmpty ? item.sets.last : item.ghostSet;

    final defaultSide = item.exercise.laterality == 'unilateral'
        ? 'left'
        : 'both';

    final newSet = SetLog(
      id: 'set_${item.sessionExercise.id}_$nextSetNum',
      sessionExerciseId: item.sessionExercise.id,
      setNumber: nextSetNum,
      setType: SetType.working,
      weightKg: lastSet?.weightKg,
      reps: lastSet?.reps,
      durationSeconds:
          lastSet?.durationSeconds ??
          (item.exercise.loggingType == ExerciseLoggingType.durationOnly
              ? 45
              : null),
      side: defaultSide,
      completed: false,
    );

    await _workoutRepo.saveSetLog(newSet);
    setState(() {
      item.sets.add(newSet);
    });
  }

  Future<void> _cycleSetType(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
  ) async {
    HapticFeedback.selectionClick();
    final current = item.sets[setIndex];
    SetType nextType;
    switch (current.setType) {
      case SetType.working:
        nextType = SetType.warmup;
        break;
      case SetType.warmup:
        nextType = SetType.drop;
        break;
      case SetType.drop:
        nextType = SetType.working;
        break;
    }

    final updated = current.copyWith(setType: nextType);
    setState(() {
      item.sets[setIndex] = updated;
    });
    await _workoutRepo.saveSetLog(updated);
  }

  Future<void> _cycleSide(_ActiveWorkoutExerciseItem item, int setIndex) async {
    HapticFeedback.selectionClick();
    final current = item.sets[setIndex];
    String nextSide;
    switch (current.side.toLowerCase()) {
      case 'left':
        nextSide = 'right';
        break;
      case 'right':
        nextSide = 'both';
        break;
      default:
        nextSide = 'left';
        break;
    }

    final updated = current.copyWith(side: nextSide);
    setState(() {
      item.sets[setIndex] = updated;
    });
    await _workoutRepo.saveSetLog(updated);
  }

  Future<void> _applyGhostValues(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
  ) async {
    final ghost =
        item.ghostSet ?? (setIndex > 0 ? item.sets[setIndex - 1] : null);
    if (ghost == null) return;

    HapticFeedback.mediumImpact();
    final current = item.sets[setIndex];
    final updated = current.copyWith(
      weightKg: ghost.weightKg,
      reps: ghost.reps,
      durationSeconds: ghost.durationSeconds,
    );

    setState(() {
      item.sets[setIndex] = updated;
    });
    await _workoutRepo.saveSetLog(updated);
  }

  Future<void> _toggleSetCompleted(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
  ) async {
    final current = item.sets[setIndex];
    final updated = current.copyWith(completed: !current.completed);

    HapticFeedback.mediumImpact();
    setState(() {
      item.sets[setIndex] = updated;
    });
    await _workoutRepo.saveSetLog(updated);

    if (updated.completed) {
      _startRestTimer(
        duration: 90,
        exerciseName: item.exercise.name,
        setNumber: setIndex + 1,
      );

      // Auto-scroll to the next exercise card after completing a set,
      // so the user can immediately see what comes next without scrolling manually.
      final itemIndex = _exerciseItems.indexOf(item);
      final nextIndex = itemIndex + 1;
      if (nextIndex < _exerciseItems.length &&
          _exerciseListController.hasClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // Estimate ~220px per exercise card (header + 2 sets + padding)
          const double estimatedCardHeight = 220.0;
          final double targetOffset =
              (nextIndex * estimatedCardHeight).clamp(
            0.0,
            _exerciseListController.position.maxScrollExtent,
          );
          _exerciseListController.animateTo(
            targetOffset,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeInOut,
          );
        });
      }
    }
  }

  Future<void> _updateSetWeight(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
    double delta,
  ) async {
    final current = item.sets[setIndex];
    final currentWeight = current.weightKg ?? item.ghostSet?.weightKg ?? 0.0;
    final newWeight = (currentWeight + delta).clamp(0.0, 500.0);

    final updated = current.copyWith(weightKg: newWeight);
    setState(() {
      item.sets[setIndex] = updated;
    });
    await _workoutRepo.saveSetLog(updated);
  }

  Future<void> _updateSetReps(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
    int delta,
  ) async {
    final current = item.sets[setIndex];
    final currentReps = current.reps ?? item.ghostSet?.reps ?? 10;
    final newReps = (currentReps + delta).clamp(1, 100);

    final updated = current.copyWith(reps: newReps);
    setState(() {
      item.sets[setIndex] = updated;
    });
    await _workoutRepo.saveSetLog(updated);
  }

  Future<void> _updateSetDuration(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
    int deltaSeconds,
  ) async {
    final current = item.sets[setIndex];
    final currentDuration =
        current.durationSeconds ?? item.ghostSet?.durationSeconds ?? 45;
    final newDuration = (currentDuration + deltaSeconds).clamp(5, 600);

    final updated = current.copyWith(durationSeconds: newDuration);
    setState(() {
      item.sets[setIndex] = updated;
    });
    await _workoutRepo.saveSetLog(updated);
  }

  Future<void> _showQuickWeightDialog(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
  ) async {
    final current = item.sets[setIndex];
    double val = current.weightKg ?? item.ghostSet?.weightKg ?? 60.0;
    final textController = TextEditingController(
      text: val.toStringAsFixed(val % 1 == 0 ? 0 : 1),
    );

    await showModalBottomSheet(
      context: context,
      backgroundColor: _theme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Set Weight (${item.exercise.name})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 120,
                        child: TextField(
                          controller: textController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFCCFF00),
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: const InputDecoration(
                            suffixText: 'kg',
                            suffixStyle: TextStyle(
                              color: Color(0xFF8E9BAE),
                              fontSize: 16,
                            ),
                            border: InputBorder.none,
                          ),
                          onChanged: (text) {
                            final parsed = double.tryParse(text);
                            if (parsed != null) val = parsed;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Quick adjustment chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [-10.0, -5.0, -2.5, 2.5, 5.0, 10.0].map((step) {
                      final isPos = step > 0;
                      return ActionChip(
                        backgroundColor: const Color(0xFF1F2232),
                        side: BorderSide(
                          color: isPos
                              ? const Color(0xFFCCFF00).withValues(alpha: 0.4)
                              : Colors.white12,
                        ),
                        label: Text(
                          isPos ? '+$step kg' : '$step kg',
                          style: TextStyle(
                            color: isPos
                                ? const Color(0xFFCCFF00)
                                : Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        onPressed: () {
                          val = (val + step).clamp(0.0, 500.0);
                          textController.text = val.toStringAsFixed(
                            val % 1 == 0 ? 0 : 1,
                          );
                          setSheetState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFCCFF00),
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        final parsed =
                            double.tryParse(textController.text) ?? val;
                        final updated = current.copyWith(weightKg: parsed);
                        _workoutRepo.saveSetLog(updated);
                        setState(() {
                          item.sets[setIndex] = updated;
                        });
                        Navigator.of(ctx).pop();
                      },
                      child: const Text(
                        'Confirm Weight',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _swapExercise(_ActiveWorkoutExerciseItem item) async {
    final alternatives = await _exerciseRepo.getAlternativeExercises(
      item.exercise.id,
    );
    if (!mounted) return;

    if (alternatives.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No alternative exercises found targeting the same primary muscle.',
            style: TextStyle(color: _theme.textPrimary),
          ),
          backgroundColor: _theme.surface,
        ),
      );
      return;
    }

    final selected = await showModalBottomSheet<Exercise>(
      context: context,
      backgroundColor: _theme.surface,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Swap "${item.exercise.name}" with:',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: alternatives.length,
                  separatorBuilder: (context, index) =>
                      const Divider(color: Colors.white10),
                  itemBuilder: (ctx, i) {
                    final alt = alternatives[i];
                    return ListTile(
                      key: Key('swap_item_${alt.id}'),
                      leading: ExerciseThumbnailWidget(exercise: alt, size: 40),
                      title: Text(
                        alt.name,
                        style: const TextStyle(color: Colors.white),
                      ),
                      subtitle: Text(
                        '${alt.equipment} • ${alt.laterality}',
                        style: const TextStyle(
                          color: Color(0xFF8E9BAE),
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.swap_horiz_rounded,
                        color: Color(0xFF00E5FF),
                      ),
                      onTap: () => Navigator.of(ctx).pop(alt),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (selected != null) {
      setState(() {
        item.exercise = selected;
        item.sessionExercise = SessionExercise(
          id: item.sessionExercise.id,
          sessionId: item.sessionExercise.sessionId,
          exerciseId: item.sessionExercise.exerciseId,
          performedExerciseId: selected.id,
          sortOrder: item.sessionExercise.sortOrder,
        );
      });
      await _workoutRepo.swapExerciseInSession(
        item.sessionExercise.id,
        selected.id,
      );
      final ghost = (await _exerciseRepo.getLastPerformanceForExercises([
        selected.id,
      ]))[selected.id];
      if (!mounted) return;
      setState(() {
        item.ghostSet = ghost;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Swapped to ${selected.name}! 🔄',
            style: TextStyle(color: _theme.textPrimary),
          ),
          backgroundColor: _theme.surface,
        ),
      );
    }
  }

  Future<void> _removeExercise(_ActiveWorkoutExerciseItem item) async {
    setState(() {
      _exerciseItems.remove(item);
    });
    await _workoutRepo.removeExerciseFromSession(item.sessionExercise.id);
  }

  Future<void> _finishWorkout() async {
    HapticFeedback.heavyImpact();
    await _workoutRepo.endSession(widget.sessionId);
    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Workout completed and saved! Great job! 💪',
            style: TextStyle(color: _theme.textPrimary),
          ),
          backgroundColor: _theme.surface,
        ),
      );
    }
  }

  Future<void> _discardWorkout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _theme.surface,
        title: Text(
          'Discard Workout?',
          style: TextStyle(color: _theme.textPrimary),
        ),
        content: Text(
          'Are you sure you want to discard this workout? Recorded sets will be removed.',
          style: TextStyle(color: _theme.textSecondary),
        ),
        actions: [
          TextButton(
            child: Text(
              'Cancel',
              style: TextStyle(color: _theme.textSecondary),
            ),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Discard', style: TextStyle(color: Colors.white)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _workoutRepo.cancelSession(widget.sessionId);
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  void _showExercisePicker() async {
    final allExercises = await _exerciseRepo.getAllExercises();
    final categories = await _categoryRepo.getAllCategories();
    final categoryExercises = <String, Set<String>>{};
    for (final cat in categories) {
      final exs = await _categoryRepo.getExercisesForCategory(cat.id);
      categoryExercises[cat.id] = exs.map((e) => e.id).toSet();
    }
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: _theme.surface,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return _ExercisePickerSheet(
          exercises: allExercises,
          categories: categories,
          categoryExerciseIds: categoryExercises,
          onCreateExercise: () async {
            Navigator.of(ctx).pop();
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
              await _addExerciseToWorkout(created);
            }
          },
          onExerciseSelected: (ex) {
            Navigator.of(ctx).pop();
            _addExerciseToWorkout(ex);
          },
        );
      },
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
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

        final bgDark = theme.background;
        final cardDark = theme.surface;
        final accentLime = theme.primary;
        final accentCyan = theme.tertiary;

        return Scaffold(
          backgroundColor: bgDark,
          appBar: AppBar(
            backgroundColor: bgDark,
            elevation: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.isArabic ? 'جلسة التمرين الحالية' : 'Active Workout',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  strings.isArabic
                      ? 'الوقت المنقضي: ${_formatDuration(_elapsed)}'
                      : 'Elapsed: ${_formatDuration(_elapsed)}',
                  style: TextStyle(
                    color: accentLime,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            iconTheme: IconThemeData(color: theme.textPrimary),
            actions: [
              IconButton(
                key: const Key('discard_workout_button'),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.textSecondary,
                ),
                tooltip: strings.isArabic ? 'إلغاء' : 'Discard',
                onPressed: _discardWorkout,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: ElevatedButton(
                  key: const Key('finish_workout_button'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentLime,
                    foregroundColor: theme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: _finishWorkout,
                  child: Text(
                    strings.isArabic ? 'إنهاء' : 'FINISH',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: _isLoading
              ? Center(child: CircularProgressIndicator(color: accentLime))
              : Column(
                  children: [
                    // Rest Countdown Banner (if active)
                    if (_restSecondsRemaining > 0)
                      _buildRestBanner(cardDark, accentCyan),

                    // Main Exercise List
                    Expanded(
                      child: _exerciseItems.isEmpty
                          ? _buildEmptyState(accentLime)
                          : ListView.builder(
                              controller: _exerciseListController,
                              padding: const EdgeInsets.all(16),
                              itemCount: _exerciseItems.length,
                              itemBuilder: (context, index) {
                                return _buildExerciseSection(
                                  _exerciseItems[index],
                                  cardDark,
                                  accentLime,
                                );
                              },
                            ),
                    ),

                    // Bottom Add Exercise Bar
                    _buildBottomBar(cardDark, accentLime),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildRestBanner(Color cardDark, Color accentCyan) {
    final total = _initialRestDuration > 0 ? _initialRestDuration : 90;
    final progress = (_restSecondsRemaining / total).clamp(0.0, 1.0);

    return Container(
      key: const Key('rest_timer_banner'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: cardDark.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentCyan.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: accentCyan.withValues(alpha: 0.12),
            blurRadius: 14,
            spreadRadius: 1,
            offset: const Offset(0, 3),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                cardDark.withValues(alpha: 0.95),
                accentCyan.withValues(alpha: 0.10),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              // Circular Monotonic Progress HUD
              SizedBox(
                width: 44,
                height: 44,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 3.5,
                      backgroundColor: accentCyan.withValues(alpha: 0.15),
                      color: accentCyan,
                    ),
                    Center(
                      child: Text(
                        '${_restSecondsRemaining}s',
                        style: TextStyle(
                          color: accentCyan,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Rest Info Labels
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'REST: ${_restSecondsRemaining}s',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        letterSpacing: 0.2,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'خُذ نفساً للتعافي',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Quick Rest Adjustment Buttons (-15s, +30s)
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  minimumSize: const Size(32, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _addRestTime(-15),
                child: Text(
                  '-15s',
                  style: TextStyle(
                    color: accentCyan.withValues(alpha: 0.8),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  minimumSize: const Size(32, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _addRestTime(30),
                child: Text(
                  '+30s',
                  style: TextStyle(
                    color: accentCyan,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              // Skip Button with clean styling
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  foregroundColor: const Color(0xFF8E9BAE),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: const Size(38, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                onPressed: _skipRestTimer,
                child: const Text(
                  'SKIP',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(Color accentLime) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.fitness_center_rounded,
            color: Colors.white24,
            size: 48,
          ),
          const SizedBox(height: 16),
          const Text(
            'No exercises in this workout yet.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap "+ Add Exercise" below to pick your first exercise!',
            style: TextStyle(color: Color(0xFF8E9BAE), fontSize: 13),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            key: const Key('empty_add_exercise_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: accentLime,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text(
              'Add Exercise (إضافة تمرينة)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: _showExercisePicker,
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseSection(
    _ActiveWorkoutExerciseItem item,
    Color cardDark,
    Color accentLime,
  ) {
    final isDurationOnly =
        item.exercise.loggingType == ExerciseLoggingType.durationOnly;

    return Container(
      key: Key('workout_exercise_${item.exercise.id}'),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Exercise Name, Equipment, and Movement Thumbnail
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ExerciseThumbnailWidget(exercise: item.exercise, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.exercise.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.exercise.equipment.toUpperCase()} • ${item.exercise.laterality.toUpperCase()}',
                        style: const TextStyle(
                          color: Color(0xFF8E9BAE),
                          fontSize: 11,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                // Options menu (Swap & Remove)
                PopupMenuButton<String>(
                  key: Key('exercise_menu_${item.exercise.id}'),
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: Color(0xFF8E9BAE),
                    size: 20,
                  ),
                  color: const Color(0xFF1A1C29),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onSelected: (val) {
                    if (val == 'swap') {
                      _swapExercise(item);
                    } else if (val == 'remove') {
                      _removeExercise(item);
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'swap',
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.swap_horiz_rounded,
                              color: Color(0xFF00E5FF),
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Swap Exercise (استبدال)',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'remove',
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.redAccent,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Remove Exercise (حذف)',
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Sets Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.white.withValues(alpha: 0.03),
            child: Row(
              children: [
                const SizedBox(
                  width: 44,
                  child: Text(
                    'SET',
                    style: TextStyle(
                      color: Color(0xFF8E9BAE),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 74,
                  child: Text(
                    'PREVIOUS',
                    style: TextStyle(
                      color: Color(0xFF8E9BAE),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (isDurationOnly) ...[
                  const Expanded(
                    child: Center(
                      child: Text(
                        'TIME',
                        style: TextStyle(
                          color: Color(0xFF8E9BAE),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  const Expanded(
                    child: Center(
                      child: Text(
                        'KG',
                        style: TextStyle(
                          color: Color(0xFF8E9BAE),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'REPS',
                        style: TextStyle(
                          color: Color(0xFF8E9BAE),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(
                  width: 44,
                  child: Center(
                    child: Text(
                      'DONE',
                      style: TextStyle(
                        color: Color(0xFF8E9BAE),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Sets List
          ...item.sets.asMap().entries.map((entry) {
            final idx = entry.key;
            final setLog = entry.value;
            return _buildSetRow(item, idx, setLog, accentLime, isDurationOnly);
          }),

          // Add Set Button
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('add_set_${item.exercise.id}'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accentLime,
                      side: BorderSide(
                        color: accentLime.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      '+ Add Set',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => _addSetToExercise(item),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSetRow(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
    SetLog setLog,
    Color accentLime,
    bool isDurationOnly,
  ) {
    final ghost = item.ghostSet;
    final ghostText =
        ghost != null && ghost.weightKg != null && ghost.reps != null
        ? '${ghost.weightKg!.toStringAsFixed(ghost.weightKg! % 1 == 0 ? 0 : 1)}k × ${ghost.reps}'
        : (ghost?.durationSeconds != null ? '${ghost!.durationSeconds}s' : '-');

    final isUnilateral = item.exercise.laterality.toLowerCase() == 'unilateral';

    return Container(
      key: Key('set_row_${setLog.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: setLog.completed
            ? accentLime.withValues(alpha: 0.08)
            : Colors.transparent,
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.04)),
        ),
      ),
      child: Row(
        children: [
          // Set Type Badge (Working, Warmup, Drop) + Side Badge (if unilateral)
          SizedBox(
            width: 44,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildSetTypeBadge(item, setIndex, setLog),
                if (isUnilateral) _buildSideBadge(item, setIndex, setLog),
              ],
            ),
          ),

          // Previous Ghost Text with Quick-Fill Tap
          SizedBox(
            width: 74,
            child: InkWell(
              key: Key('ghost_prefill_${setLog.id}'),
              onTap: () => _applyGhostValues(item, setIndex),
              borderRadius: BorderRadius.circular(4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      ghostText,
                      style: const TextStyle(
                        color: Color(0xFF8E9BAE),
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (ghost != null && !setLog.completed) ...[
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.copy_rounded,
                      color: Color(0xFF8E9BAE),
                      size: 10,
                    ),
                  ],
                ],
              ),
            ),
          ),

          if (isDurationOnly) ...[
            // Duration column for timed exercises (Plank, etc.)
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    InkWell(
                      key: Key('decrement_duration_${setLog.id}'),
                      onTap: () => _updateSetDuration(item, setIndex, -5),
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Icon(
                          Icons.remove_circle_outline,
                          color: Color(0xFF8E9BAE),
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${setLog.durationSeconds ?? item.ghostSet?.durationSeconds ?? 45}s',
                      style: TextStyle(
                        color: setLog.durationSeconds != null
                            ? Colors.white
                            : Colors.white38,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      key: Key('increment_duration_${setLog.id}'),
                      onTap: () => _updateSetDuration(item, setIndex, 5),
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Icon(
                          Icons.add_circle_outline,
                          color: Color(0xFF8E9BAE),
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            // Weight KG with Quick Increment Buttons and Modal dialog tap
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    InkWell(
                      key: Key('decrement_weight_${setLog.id}'),
                      onTap: () => _updateSetWeight(item, setIndex, -2.5),
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Icon(
                          Icons.remove_circle_outline,
                          color: Color(0xFF8E9BAE),
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      key: Key('edit_weight_${setLog.id}'),
                      onTap: () => _showQuickWeightDialog(item, setIndex),
                      child: Text(
                        setLog.weightKg != null
                            ? setLog.weightKg!.toStringAsFixed(
                                setLog.weightKg! % 1 == 0 ? 0 : 1,
                              )
                            : (item.ghostSet?.weightKg?.toString() ?? '0'),
                        style: TextStyle(
                          color: setLog.weightKg != null
                              ? Colors.white
                              : Colors.white38,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      key: Key('increment_weight_${setLog.id}'),
                      onTap: () => _updateSetWeight(item, setIndex, 2.5),
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Icon(
                          Icons.add_circle_outline,
                          color: Color(0xFF8E9BAE),
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Reps column with Stepper
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    InkWell(
                      key: Key('decrement_reps_${setLog.id}'),
                      onTap: () => _updateSetReps(item, setIndex, -1),
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Icon(
                          Icons.remove_circle_outline,
                          color: Color(0xFF8E9BAE),
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      setLog.reps?.toString() ??
                          (item.ghostSet?.reps?.toString() ?? '10'),
                      style: TextStyle(
                        color: setLog.reps != null
                            ? Colors.white
                            : Colors.white38,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      key: Key('increment_reps_${setLog.id}'),
                      onTap: () => _updateSetReps(item, setIndex, 1),
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Icon(
                          Icons.add_circle_outline,
                          color: Color(0xFF8E9BAE),
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Checkmark (Complete Set)
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              key: Key('complete_set_${setLog.id}'),
              padding: EdgeInsets.zero,
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: Tween<double>(begin: 0.7, end: 1.0).animate(
                    CurvedAnimation(parent: animation, curve: Curves.elasticOut),
                  ),
                  child: child,
                ),
                child: Icon(
                  setLog.completed
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  key: ValueKey<bool>(setLog.completed),
                  color: setLog.completed ? accentLime : const Color(0xFF8E9BAE),
                  size: 26,
                ),
              ),
              onPressed: () => _toggleSetCompleted(item, setIndex),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSetTypeBadge(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
    SetLog setLog,
  ) {
    Color color;
    String label;
    switch (setLog.setType) {
      case SetType.warmup:
        color = const Color(0xFFFFB300); // Amber
        label = 'W';
        break;
      case SetType.drop:
        color = const Color(0xFFBA68C8); // Purple
        label = 'D';
        break;
      case SetType.working:
        color = setLog.completed ? const Color(0xFFCCFF00) : Colors.white;
        label = '${setIndex + 1}';
        break;
    }

    return InkWell(
      key: Key('set_type_${setLog.id}'),
      onTap: () => _cycleSetType(item, setIndex),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 11,
          ),
        ),
      ),
    );
  }

  Widget _buildSideBadge(
    _ActiveWorkoutExerciseItem item,
    int setIndex,
    SetLog setLog,
  ) {
    String label;
    Color color;
    switch (setLog.side.toLowerCase()) {
      case 'left':
        label = 'L';
        color = const Color(0xFF00E5FF);
        break;
      case 'right':
        label = 'R';
        color = const Color(0xFFFF4081);
        break;
      default:
        label = 'B';
        color = const Color(0xFF8E9BAE);
        break;
    }

    return InkWell(
      key: Key('set_side_${setLog.id}'),
      onTap: () => _cycleSide(item, setIndex),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        margin: const EdgeInsets.only(left: 3),
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 9,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(Color cardDark, Color accentLime) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: cardDark,
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            key: const Key('add_exercise_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: accentLime,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 22),
            label: const Text(
              'Add Exercise (إضافة تمرينة)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            onPressed: _showExercisePicker,
          ),
        ),
      ),
    );
  }
}

class _ExercisePickerSheet extends StatefulWidget {
  final List<Exercise> exercises;
  final List<WorkoutCategory> categories;
  final Map<String, Set<String>> categoryExerciseIds;
  final VoidCallback? onCreateExercise;
  final ValueChanged<Exercise> onExerciseSelected;

  const _ExercisePickerSheet({
    required this.exercises,
    this.categories = const [],
    this.categoryExerciseIds = const {},
    this.onCreateExercise,
    required this.onExerciseSelected,
  });

  @override
  State<_ExercisePickerSheet> createState() => _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends State<_ExercisePickerSheet> {
  String _searchQuery = '';
  String? _selectedCategoryId;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.exercises.where((e) {
      if (_selectedCategoryId != null) {
        final allowed = widget.categoryExerciseIds[_selectedCategoryId] ?? {};
        if (!allowed.contains(e.id)) return false;
      }
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return e.name.toLowerCase().contains(q) ||
          e.equipment.toLowerCase().contains(q) ||
          (e.notes?.toLowerCase().contains(q) ?? false);
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search exercise...',
                    hintStyle: const TextStyle(color: Color(0xFF8E9BAE)),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF8E9BAE)),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
              ),
              if (widget.onCreateExercise != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  key: const Key('picker_create_exercise_button'),
                  tooltip: 'New Exercise',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFCCFF00).withValues(alpha: 0.15),
                  ),
                  icon: const Icon(Icons.add_rounded, color: Color(0xFFCCFF00)),
                  onPressed: widget.onCreateExercise,
                ),
              ],
            ],
          ),
          if (widget.categories.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: const Text('All', style: TextStyle(fontSize: 12)),
                      selected: _selectedCategoryId == null,
                      selectedColor: const Color(0xFFCCFF00),
                      labelStyle: TextStyle(
                        color: _selectedCategoryId == null ? Colors.black : const Color(0xFF8E9BAE),
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => setState(() => _selectedCategoryId = null),
                    ),
                  ),
                  ...widget.categories.map((cat) {
                    final selected = _selectedCategoryId == cat.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(cat.name, style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        selectedColor: cat.color,
                        labelStyle: TextStyle(
                          color: selected ? Colors.black : const Color(0xFF8E9BAE),
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (val) => setState(
                          () => _selectedCategoryId = val ? cat.id : null,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'No exercises available.\nCreate a custom exercise to log sets.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF8E9BAE), height: 1.5),
                        ),
                        if (widget.onCreateExercise != null) ...[
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFCCFF00),
                              foregroundColor: Colors.black,
                            ),
                            onPressed: widget.onCreateExercise,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Create Exercise'),
                          ),
                        ],
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) =>
                        const Divider(color: Colors.white10),
                    itemBuilder: (context, index) {
                      final ex = filtered[index];
                      return ListTile(
                        key: Key('picker_item_${ex.id}'),
                        leading: ExerciseThumbnailWidget(exercise: ex, size: 40),
                        title: Text(
                          ex.name,
                          style: const TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          '${ex.equipment} • ${ex.laterality}',
                          style: const TextStyle(
                            color: Color(0xFF8E9BAE),
                            fontSize: 12,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.add_circle_outline,
                          color: Color(0xFFCCFF00),
                        ),
                        onTap: () => widget.onExerciseSelected(ex),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
