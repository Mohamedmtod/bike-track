import 'package:bike_track/features/gym/data/category_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/models/workout_category.dart';
import 'package:bike_track/features/gym/presentation/screens/category_detail_screen.dart';
import 'package:bike_track/l10n/locale_controller.dart';
import 'package:bike_track/theme/app_theme.dart';
import 'package:bike_track/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CategoryListScreen extends StatefulWidget {
  final GymDatabaseService? dbService;
  final ThemeController? themeController;
  final LocaleController? localeController;

  const CategoryListScreen({
    super.key,
    this.dbService,
    this.themeController,
    this.localeController,
  });

  @override
  State<CategoryListScreen> createState() => _CategoryListScreenState();
}

class _CategoryListScreenState extends State<CategoryListScreen> {
  late final GymDatabaseService _dbService;
  late final CategoryRepository _categoryRepo;

  List<WorkoutCategory> _categories = [];
  Map<String, int> _exerciseCounts = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _dbService = widget.dbService ?? GymDatabaseService.instance;
    _categoryRepo = CategoryRepository(dbService: _dbService);
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      if (!_dbService.isInitialized) {
        await _dbService.initialize();
      }
      final cats = await _categoryRepo.getAllCategories();
      final counts = await _categoryRepo.getExerciseCountsByCategory();
      if (mounted) {
        setState(() {
          _categories = cats;
          _exerciseCounts = counts;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showCategoryDialog({
    WorkoutCategory? existing,
    required AppThemeTokens theme,
    required bool isArabic,
  }) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    int selectedColor = existing?.colorValue ?? WorkoutCategory.paletteColors.first;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: theme.surface,
          title: Text(
            existing == null
                ? (isArabic ? 'تصنيف جديد' : 'New Category')
                : (isArabic ? 'تعديل التصنيف' : 'Edit Category'),
            style: TextStyle(color: theme.textPrimary, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const Key('category_name_field'),
                  controller: nameController,
                  autofocus: true,
                  style: TextStyle(color: theme.textPrimary),
                  decoration: InputDecoration(
                    labelText: isArabic ? 'اسم التصنيف' : 'Category Name',
                    labelStyle: TextStyle(color: theme.textSecondary),
                    hintText: isArabic ? 'مثال: Push / Pull / Upper' : 'e.g. Push, Pull, Legs',
                    hintStyle: TextStyle(color: theme.textSecondary.withValues(alpha: 0.5)),
                    filled: true,
                    fillColor: theme.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: theme.border),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isArabic ? 'لون التصنيف' : 'Category Color',
                  style: TextStyle(
                    color: theme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: WorkoutCategory.paletteColors.map((colorVal) {
                    final isSelected = selectedColor == colorVal;
                    return GestureDetector(
                      key: Key('category_color_$colorVal'),
                      onTap: () => setDialogState(() => selectedColor = colorVal),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Color(colorVal),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected ? Colors.white : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, color: Colors.black, size: 18)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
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
              key: const Key('save_category_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                foregroundColor: theme.onPrimary,
              ),
              onPressed: () {
                if (nameController.text.trim().isEmpty) return;
                Navigator.of(ctx).pop(true);
              },
              child: Text(isArabic ? 'حفظ' : 'Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && nameController.text.trim().isNotEmpty) {
      if (existing == null) {
        await _categoryRepo.createCategory(
          name: nameController.text.trim(),
          colorValue: selectedColor,
        );
      } else {
        await _categoryRepo.updateCategory(
          existing.copyWith(
            name: nameController.text.trim(),
            colorValue: selectedColor,
          ),
        );
      }
      await _loadCategories();
    }
    nameController.dispose();
  }

  Future<void> _confirmDeleteCategory(
    WorkoutCategory category,
    AppThemeTokens theme,
    bool isArabic,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.surface,
        title: Text(
          isArabic ? 'حذف التصنيف؟' : 'Delete Category?',
          style: TextStyle(color: theme.textPrimary),
        ),
        content: Text(
          isArabic
              ? 'سيتم حذف تصنيف "${category.name}" فقط.\nجميع تمارينك ستبقى محفوظة في مكتبة التمارين.'
              : 'Delete "${category.name}"?\nAll exercises inside it will remain safely in your Exercise Library.',
          style: TextStyle(color: theme.textSecondary, height: 1.4),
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
            key: const Key('confirm_delete_category_button'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              isArabic ? 'حذف التصنيف' : 'Delete',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _categoryRepo.deleteCategory(category.id);
      await _loadCategories();
    }
  }

  Future<void> _onReorderItem(int oldIndex, int newIndex) async {
    HapticFeedback.selectionClick();
    setState(() {
      final item = _categories.removeAt(oldIndex);
      _categories.insert(newIndex, item);
    });
    await _categoryRepo.reorderCategories(_categories);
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
    final theme = widget.themeController?.tokens ?? AppTheme.of(context);

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: theme.background,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textPrimary),
        title: Text(
          isArabic ? 'تصنيفات التمارين' : 'My Categories',
          style: TextStyle(color: theme.textPrimary, fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_category_fab'),
        heroTag: 'category_list_fab',
        backgroundColor: theme.primary,
        foregroundColor: theme.onPrimary,
        onPressed: () => _showCategoryDialog(theme: theme, isArabic: isArabic),
        icon: const Icon(Icons.create_new_folder_rounded),
        label: Text(
          isArabic ? 'تصنيف جديد' : 'New Category',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: theme.primary))
          : _categories.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.folder_open_rounded,
                          size: 48,
                          color: theme.textSecondary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isArabic
                              ? 'لا توجد تصنيفات بعد.\nأنشئ تصنيفاتك الخاصة مثل Push أو Upper أو تمارين اليوم.'
                              : 'No categories yet.\nCreate custom workout categories (e.g., Push, Pull, Legs, Upper).',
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
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  buildDefaultDragHandles: false,
                  itemCount: _categories.length,
                  onReorderItem: _onReorderItem,
                  itemBuilder: (ctx, index) {
                    final cat = _categories[index];
                    final count = _exerciseCounts[cat.id] ?? 0;
                    return Container(
                      key: Key('category_card_${cat.id}'),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: theme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: cat.color.withValues(alpha: 0.4)),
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
                            Container(
                              width: 16,
                              height: 36,
                              decoration: BoxDecoration(
                                color: cat.color,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ],
                        ),
                        title: Text(
                          cat.name,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Text(
                          isArabic ? '$count تمارين' : '$count exercises',
                          style: TextStyle(color: theme.textSecondary, fontSize: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: Key('edit_category_${cat.id}'),
                              icon: Icon(
                                Icons.edit_outlined,
                                color: theme.tertiary,
                                size: 20,
                              ),
                              onPressed: () => _showCategoryDialog(
                                existing: cat,
                                theme: theme,
                                isArabic: isArabic,
                              ),
                            ),
                            IconButton(
                              key: Key('delete_category_${cat.id}'),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.redAccent,
                                size: 20,
                              ),
                              onPressed: () => _confirmDeleteCategory(cat, theme, isArabic),
                            ),
                          ],
                        ),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CategoryDetailScreen(
                                category: cat,
                                dbService: _dbService,
                                themeController: widget.themeController,
                                localeController: widget.localeController,
                              ),
                            ),
                          );
                          await _loadCategories();
                        },
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
