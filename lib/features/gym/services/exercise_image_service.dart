import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Handles Gallery image picking and persistent local storage under
/// `<ApplicationDocumentsDirectory>/gym_exercise_images/`.
class ExerciseImageService {
  static const String _imagesDirName = 'gym_exercise_images';
  static int _fileCounter = 0;

  final Future<String?> Function()? _pickGalleryImagePath;
  final Future<Directory> Function() _documentsDirectoryProvider;

  ExerciseImageService({
    ImagePicker? picker,
    Future<String?> Function()? pickGalleryImagePath,
    Future<Directory> Function()? documentsDirectoryProvider,
  })  : _pickGalleryImagePath = pickGalleryImagePath ??
            (() async {
              final resolvedPicker = picker ?? ImagePicker();
              final picked = await resolvedPicker.pickImage(
                source: ImageSource.gallery,
              );
              return picked?.path;
            }),
        _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  /// Opens the device Gallery (never the camera), copies the chosen image into
  /// permanent app documents storage, and returns the copied file path.
  /// Returns `null` if the user cancels or the selected source file is invalid.
  Future<String?> pickAndCopyFromGallery() async {
    final sourcePath = await _pickGalleryImagePath!();
    if (sourcePath == null || sourcePath.trim().isEmpty) return null;

    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) return null;

    final docsDir = await _documentsDirectoryProvider();
    final imagesDir = Directory(p.join(docsDir.path, _imagesDirName));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }

    final rawExt = p.extension(sourcePath).toLowerCase();
    final ext = rawExt.isNotEmpty ? rawExt : '.jpg';
    final fileName =
        'ex_img_${DateTime.now().microsecondsSinceEpoch}_${_fileCounter++}$ext';
    final destPath = p.join(imagesDir.path, fileName);

    final copiedFile = await sourceFile.copy(destPath);
    return copiedFile.path;
  }

  /// Safely deletes a locally stored exercise image if it exists on disk.
  Future<void> deleteImage(String? imagePath) async {
    if (imagePath == null || imagePath.trim().isEmpty) return;
    final file = File(imagePath);
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        if (await file.exists()) {
          await file.delete();
        }
        return;
      } catch (_) {
        if (attempt < 2) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }
    }
  }

  /// Synchronous validity check used before rendering `Image.file`.
  static bool isValidImageFile(String? imagePath) {
    if (imagePath == null || imagePath.trim().isEmpty) return false;
    try {
      return File(imagePath).existsSync();
    } catch (_) {
      return false;
    }
  }
}
