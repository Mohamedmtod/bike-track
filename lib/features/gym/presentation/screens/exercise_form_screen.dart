import 'package:bike_track/features/gym/data/exercise_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/data/muscle_repository.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/models/muscle.dart';
import 'package:bike_track/l10n/app_strings.dart';
import 'package:bike_track/l10n/locale_controller.dart';
import 'package:bike_track/theme/app_theme.dart';
import 'package:bike_track/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ExerciseFormScreen extends StatefulWidget {
  final Exercise? exercise;
  final String? initialMuscleId;
  final GymDatabaseService? dbService;
  final ThemeController? themeController;
  final LocaleController? localeController;

  const ExerciseFormScreen({
    super.key,
    this.exercise,
    this.initialMuscleId,
    this.dbService,
    this.themeController,
    this.localeController,
  });

  @override
  State<ExerciseFormScreen> createState() => _ExerciseFormScreenState();
}

class _ExerciseFormScreenState extends State<ExerciseFormScreen> {
  late final GymDatabaseService _dbService;
  late final ExerciseRepository _exerciseRepo;
  late final MuscleRepository _muscleRepo;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _notesController;

  List<Muscle> _muscles = [];
  String? _selectedMuscleId;
  String _laterality = 'bilateral';
  bool _isLoading = true;
  bool _isSaving = false;

  bool get _isEditing => widget.exercise != null;

  @override
  void initState() {
    super.initState();
    _dbService = widget.dbService ?? GymDatabaseService.instance;
    _exerciseRepo = ExerciseRepository(dbService: _dbService);
    _muscleRepo = MuscleRepository(dbService: _dbService);

    _nameController = TextEditingController(text: widget.exercise?.name ?? '');
    _notesController = TextEditingController(
      text: widget.exercise?.notes ?? widget.exercise?.instructions ?? '',
    );
    _laterality = widget.exercise?.laterality ?? 'bilateral';
    _selectedMuscleId = widget.initialMuscleId;

    _loadData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      if (!_dbService.isInitialized) {
        await _dbService.initialize();
      }
      final muscles = await _muscleRepo.getAllMuscles();
      String? currentMuscle = _selectedMuscleId;
      if (_isEditing && currentMuscle == null) {
        currentMuscle = await _exerciseRepo.getPrimaryMuscleId(widget.exercise!.id);
      }

      if (mounted) {
        setState(() {
          _muscles = muscles;
          _selectedMuscleId = currentMuscle;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    try {
      final name = _nameController.text.trim();
      final notes = _notesController.text.trim();
      final cleanNotes = notes.isEmpty ? null : notes;

      Exercise result;
      if (_isEditing) {
        final updated = widget.exercise!.copyWith(
          name: name,
          laterality: _laterality,
          notes: cleanNotes,
          instructions: cleanNotes,
        );
        await _exerciseRepo.updateExercise(
          updated,
          targetMuscleId: _selectedMuscleId,
          updateMuscle: true,
        );
        result = updated;
      } else {
        result = await _exerciseRepo.createExercise(
          name: name,
          targetMuscleId: _selectedMuscleId,
          laterality: _laterality,
          loggingType: ExerciseLoggingType.weightAndReps,
          equipment: 'other',
          notes: cleanNotes,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(result);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save exercise: $e')),
        );
      }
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
        title: Text(
          _isEditing
              ? (isArabic ? 'تعديل التمرين' : 'Edit Exercise')
              : (isArabic ? 'إضافة تمرين جديد' : 'New Exercise'),
          style: TextStyle(color: theme.textPrimary, fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: theme.primary))
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Exercise Name (Required)
                  Text(
                    isArabic ? 'اسم التمرين *' : 'Exercise Name *',
                    style: TextStyle(
                      color: theme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('exercise_name_field'),
                    controller: _nameController,
                    autofocus: !_isEditing,
                    style: TextStyle(color: theme.textPrimary),
                    decoration: InputDecoration(
                      hintText: isArabic ? 'مثال: بنش برس بار' : 'e.g. Barbell Bench Press',
                      hintStyle: TextStyle(color: theme.textSecondary.withValues(alpha: 0.6)),
                      filled: true,
                      fillColor: theme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.primary, width: 1.5),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return isArabic ? 'يرجى إدخال اسم التمرين' : 'Exercise name is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // Target Muscle Group (Optional)
                  Text(
                    isArabic ? 'العضلة المستهدفة (اختياري)' : 'Target Muscle Group (Optional)',
                    style: TextStyle(
                      color: theme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    key: const Key('exercise_muscle_dropdown'),
                    initialValue: _muscles.any((m) => m.id == _selectedMuscleId)
                        ? _selectedMuscleId
                        : null,
                    dropdownColor: theme.surface,
                    style: TextStyle(color: theme.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: theme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.border),
                      ),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(
                          isArabic ? 'بدون تحديد' : 'None (Unspecified)',
                          style: TextStyle(color: theme.textSecondary),
                        ),
                      ),
                      ..._muscles.map(
                        (m) => DropdownMenuItem<String?>(
                          value: m.id,
                          child: Text(
                            strings.muscleName(m.id),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) => setState(() => _selectedMuscleId = val),
                  ),
                  const SizedBox(height: 20),

                  // Laterality (bilateral / unilateral)
                  Text(
                    isArabic ? 'نمط الحركة (Laterality)' : 'Laterality',
                    style: TextStyle(
                      color: theme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildLateralityChip(
                          key: const Key('laterality_bilateral'),
                          label: isArabic ? 'ثنائي (Bilateral)' : 'Bilateral',
                          selected: _laterality == 'bilateral',
                          theme: theme,
                          onTap: () => setState(() => _laterality = 'bilateral'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildLateralityChip(
                          key: const Key('laterality_unilateral'),
                          label: isArabic ? 'أحادي (Unilateral)' : 'Unilateral',
                          selected: _laterality == 'unilateral',
                          theme: theme,
                          onTap: () => setState(() => _laterality = 'unilateral'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Notes (Optional)
                  Text(
                    isArabic ? 'ملاحظات (اختياري)' : 'Notes (Optional)',
                    style: TextStyle(
                      color: theme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('exercise_notes_field'),
                    controller: _notesController,
                    maxLines: 3,
                    style: TextStyle(color: theme.textPrimary),
                    decoration: InputDecoration(
                      hintText: isArabic
                          ? 'ملاحظات الأداء أو ارتفاع الكرسي...'
                          : 'Form cues, seat settings, grip width...',
                      hintStyle: TextStyle(color: theme.textSecondary.withValues(alpha: 0.6)),
                      filled: true,
                      fillColor: theme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.primary, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Save Button
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      key: const Key('save_exercise_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primary,
                        foregroundColor: theme.onPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isSaving ? null : _save,
                      icon: _isSaving
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.onPrimary,
                              ),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text(
                        _isEditing
                            ? (isArabic ? 'حفظ التعديلات' : 'Save Changes')
                            : (isArabic ? 'إضافة التمرين' : 'Create Exercise'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildLateralityChip({
    required Key key,
    required String label,
    required bool selected,
    required AppThemeTokens theme,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? theme.primary.withValues(alpha: 0.18) : theme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? theme.primary : theme.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? theme.primary : theme.textSecondary,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

