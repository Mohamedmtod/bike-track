import 'dart:io';

import 'package:bike_track/features/gym/data/exercise_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/data/muscle_repository.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/models/muscle.dart';
import 'package:bike_track/features/gym/services/exercise_image_service.dart';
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
  final ExerciseImageService? imageService;

  const ExerciseFormScreen({
    super.key,
    this.exercise,
    this.initialMuscleId,
    this.dbService,
    this.themeController,
    this.localeController,
    this.imageService,
  });

  @override
  State<ExerciseFormScreen> createState() => _ExerciseFormScreenState();
}

class _ExerciseFormScreenState extends State<ExerciseFormScreen> {
  late final GymDatabaseService _dbService;
  late final ExerciseRepository _exerciseRepo;
  late final MuscleRepository _muscleRepo;
  late final ExerciseImageService _imageService;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _notesController;

  List<Muscle> _muscles = [];
  String? _selectedMuscleId;
  String _laterality = 'bilateral';
  String? _initialImagePath;
  String? _pendingImagePath;
  bool _removeImage = false;
  bool _isPickingImage = false;
  bool _didSave = false;
  bool _isLoading = true;
  bool _isSaving = false;

  bool get _isEditing => widget.exercise != null;

  String? get _activeImagePath {
    if (_removeImage) return null;
    if (_pendingImagePath != null) return _pendingImagePath;
    return _initialImagePath;
  }

  @override
  void initState() {
    super.initState();
    _dbService = widget.dbService ?? GymDatabaseService.instance;
    _exerciseRepo = ExerciseRepository(dbService: _dbService);
    _muscleRepo = MuscleRepository(dbService: _dbService);
    _imageService = widget.imageService ?? ExerciseImageService();

    _nameController = TextEditingController(text: widget.exercise?.name ?? '');
    _notesController = TextEditingController(
      text: widget.exercise?.notes ?? widget.exercise?.instructions ?? '',
    );
    _laterality = widget.exercise?.laterality ?? 'bilateral';
    _initialImagePath = widget.exercise?.imagePath;
    _selectedMuscleId = widget.initialMuscleId;

    _loadData();
  }

  @override
  void dispose() {
    if (!_didSave &&
        _pendingImagePath != null &&
        _pendingImagePath != _initialImagePath) {
      _imageService.deleteImage(_pendingImagePath);
    }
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
        currentMuscle = await _exerciseRepo.getPrimaryMuscleId(
          widget.exercise!.id,
        );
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

  Future<void> _pickImage(bool isArabic) async {
    if (_isPickingImage) return;
    setState(() => _isPickingImage = true);
    try {
      final pickedPath = await _imageService.pickAndCopyFromGallery();
      if (!mounted) return;
      if (pickedPath != null) {
        final previousPending = _pendingImagePath;
        setState(() {
          _pendingImagePath = pickedPath;
          _removeImage = false;
        });
        if (previousPending != null && previousPending != _initialImagePath) {
          await _imageService.deleteImage(previousPending);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isArabic
                  ? 'تعذر اختيار الصورة من المعرض'
                  : 'Could not import image from gallery',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Future<void> _removeSelectedImage() async {
    final pendingToDelete = _pendingImagePath;
    setState(() {
      _pendingImagePath = null;
      _removeImage = true;
    });
    if (pendingToDelete != null && pendingToDelete != _initialImagePath) {
      await _imageService.deleteImage(pendingToDelete);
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
      final finalImagePath = _activeImagePath;

      Exercise result;
      if (_isEditing) {
        final updated = widget.exercise!.copyWith(
          name: name,
          laterality: _laterality,
          notes: cleanNotes,
          instructions: cleanNotes,
          imagePath: finalImagePath,
          clearImagePath: finalImagePath == null,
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
          imagePath: finalImagePath,
        );
      }

      _didSave = true;
      if (_initialImagePath != null && _initialImagePath != finalImagePath) {
        await _imageService.deleteImage(_initialImagePath);
      }

      if (mounted) {
        Navigator.of(context).pop(result);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save exercise: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Listenable? notifier =
        widget.themeController != null && widget.localeController != null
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
    final isArabic =
        widget.localeController?.isArabic ??
        (Localizations.maybeLocaleOf(context)?.languageCode == 'ar');
    final strings =
        widget.localeController?.strings ?? AppStrings.fromIsArabic(isArabic);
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
          style: TextStyle(
            color: theme.textPrimary,
            fontWeight: FontWeight.bold,
          ),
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
                      hintText: isArabic
                          ? 'مثال: بنش برس بار'
                          : 'e.g. Barbell Bench Press',
                      hintStyle: TextStyle(
                        color: theme.textSecondary.withValues(alpha: 0.6),
                      ),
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
                        borderSide: BorderSide(
                          color: theme.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return isArabic
                            ? 'يرجى إدخال اسم التمرين'
                            : 'Exercise name is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // Target Muscle Group (Optional)
                  Text(
                    isArabic
                        ? 'العضلة المستهدفة (اختياري)'
                        : 'Target Muscle Group (Optional)',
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
                          onTap: () =>
                              setState(() => _laterality = 'bilateral'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildLateralityChip(
                          key: const Key('laterality_unilateral'),
                          label: isArabic ? 'أحادي (Unilateral)' : 'Unilateral',
                          selected: _laterality == 'unilateral',
                          theme: theme,
                          onTap: () =>
                              setState(() => _laterality = 'unilateral'),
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
                      hintStyle: TextStyle(
                        color: theme.textSecondary.withValues(alpha: 0.6),
                      ),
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
                        borderSide: BorderSide(
                          color: theme.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Image (Optional, User-Managed)
                  _buildImageSection(theme, isArabic),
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
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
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
          color: selected
              ? theme.primary.withValues(alpha: 0.18)
              : theme.surface,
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

  Widget _buildImageSection(AppThemeTokens theme, bool isArabic) {
    final activePath = _activeImagePath;
    final hasValidFile = ExerciseImageService.isValidImageFile(activePath);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isArabic ? 'صورة التمرين (اختياري)' : 'Exercise Image (Optional)',
          style: TextStyle(
            color: theme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.border),
          ),
          child: Column(
            children: [
              if (hasValidFile)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 170,
                    width: double.infinity,
                    child: Image.file(
                      File(activePath!),
                      key: const Key('exercise_form_image_preview'),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          _buildImagePlaceholder(theme, isArabic),
                    ),
                  ),
                )
              else
                _buildImagePlaceholder(theme, isArabic),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: Key(
                        hasValidFile
                            ? 'change_exercise_image_button'
                            : 'add_exercise_image_button',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.primary,
                        side: BorderSide(
                          color: theme.primary.withValues(alpha: 0.5),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      onPressed: _isPickingImage
                          ? null
                          : () => _pickImage(isArabic),
                      icon: _isPickingImage
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.primary,
                              ),
                            )
                          : Icon(
                              hasValidFile
                                  ? Icons.photo_library_rounded
                                  : Icons.add_photo_alternate_outlined,
                              size: 18,
                            ),
                      label: Text(
                        hasValidFile
                            ? (isArabic ? 'تغيير الصورة' : 'Change Image')
                            : (isArabic ? 'إضافة صورة من المعرض' : 'Add Image'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  if (hasValidFile) ...[
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      key: const Key('remove_exercise_image_button'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: BorderSide(
                          color: Colors.redAccent.withValues(alpha: 0.5),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                      onPressed: _isPickingImage ? null : _removeSelectedImage,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(
                        isArabic ? 'إزالة' : 'Remove',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildImagePlaceholder(AppThemeTokens theme, bool isArabic) {
    return Container(
      key: const Key('exercise_form_image_placeholder'),
      height: 110,
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_outlined,
            size: 32,
            color: theme.textSecondary.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 6),
          Text(
            isArabic
                ? 'لا توجد صورة (اختياري)'
                : 'No image selected (optional)',
            style: TextStyle(color: theme.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
