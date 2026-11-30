import 'dart:io';

import 'package:bike_track/features/gym/data/exercise_repository.dart';
import 'package:bike_track/features/gym/data/gym_database_service.dart';
import 'package:bike_track/features/gym/models/exercise.dart';
import 'package:bike_track/features/gym/presentation/screens/exercise_form_screen.dart';
import 'package:bike_track/features/gym/presentation/screens/muscle_detail_screen.dart';
import 'package:bike_track/features/gym/presentation/widgets/exercise_thumbnail_widget.dart';
import 'package:bike_track/features/gym/services/exercise_image_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Minimal valid 1x1 transparent PNG so Image.file decodes cleanly in widget tests.
const List<int> _kSamplePngBytes = [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

void main() {
  sqfliteFfiInit();

  group('User-Managed Optional Exercise Image Tests', () {
    late GymDatabaseService dbService;
    late ExerciseRepository exerciseRepo;
    late Directory tempRoot;
    late Directory galleryDir;
    late Directory docsDir;

    setUp(() async {
      dbService = GymDatabaseService(databaseFactory: databaseFactoryFfi);
      await dbService.initialize(inMemory: true);
      GymDatabaseService.defaultInstance = dbService;
      exerciseRepo = ExerciseRepository(dbService: dbService);

      tempRoot = Directory.systemTemp.createTempSync('gym_img_test_');
      galleryDir = Directory(p.join(tempRoot.path, 'gallery'))
        ..createSync(recursive: true);
      docsDir = Directory(p.join(tempRoot.path, 'docs'))
        ..createSync(recursive: true);
    });

    tearDown(() async {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      await dbService.close();
      GymDatabaseService.defaultInstance = null;
      try {
        if (tempRoot.existsSync()) {
          tempRoot.deleteSync(recursive: true);
        }
      } catch (_) {
        // Ignore transient Windows file handle cleanup lag in tests.
      }
    });

    File createFakeGalleryImageSync(String fileName) {
      final file = File(p.join(galleryDir.path, fileName));
      file.writeAsBytesSync(_kSamplePngBytes, flush: true);
      return file;
    }

    Future<void> pumpUntilFound(
      WidgetTester tester,
      Finder finder, {
      int maxRounds = 40,
    }) async {
      for (int i = 0; i < maxRounds; i++) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (finder.evaluate().isNotEmpty) return;
      }
      await tester.pump();
    }

    test('ExerciseImageService copies gallery image into permanent app storage and handles cancel', () async {
      final galleryPhoto = createFakeGalleryImageSync('bench_photo.png');
      String? nextPickedPath = galleryPhoto.path;

      final imageService = ExerciseImageService(
        pickGalleryImagePath: () async => nextPickedPath,
        documentsDirectoryProvider: () async => docsDir,
      );

      // Copy succeeds and survives deletion of original gallery file
      final copiedPath = await imageService.pickAndCopyFromGallery();
      expect(copiedPath, isNotNull);
      expect(
        copiedPath,
        startsWith(p.join(docsDir.path, 'gym_exercise_images')),
      );
      expect(copiedPath, isNot(equals(galleryPhoto.path)));
      expect(File(copiedPath!).existsSync(), isTrue);

      galleryPhoto.deleteSync();
      expect(File(copiedPath).existsSync(), isTrue);

      // Cancelled import returns null without throwing
      nextPickedPath = null;
      expect(await imageService.pickAndCopyFromGallery(), isNull);

      // Invalid/non-existent source path returns null gracefully
      nextPickedPath = p.join(galleryDir.path, 'does_not_exist.png');
      expect(await imageService.pickAndCopyFromGallery(), isNull);

      // Delete helper removes stored file and ignores missing path
      await imageService.deleteImage(copiedPath);
      expect(File(copiedPath).existsSync(), isFalse);
      await imageService.deleteImage(copiedPath);
    });

    testWidgets(
      'ExerciseThumbnailWidget shows no default image even for Bench Press, renders valid file, and falls back on missing path',
      (tester) async {
        final validFile = createFakeGalleryImageSync('custom_thumb.png');

        const noImageBench = Exercise(
          id: 'bench_press',
          name: 'Barbell Bench Press',
        );
        final withCustomImage = Exercise(
          id: 'ex_custom_1',
          name: 'Incline Press',
          imagePath: validFile.path,
        );
        final withMissingImage = Exercise(
          id: 'ex_missing_1',
          name: 'Chest Dips',
          imagePath: p.join(tempRoot.path, 'missing_file.png'),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const ExerciseThumbnailWidget(
                    exercise: noImageBench,
                    size: 54,
                  ),
                  ExerciseThumbnailWidget(exercise: withCustomImage, size: 54),
                  ExerciseThumbnailWidget(exercise: withMissingImage, size: 54),
                ],
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        // Only the exercise with an existing user-imported file renders an Image
        expect(find.byType(Image), findsOneWidget);
        // The other two render vector fallback placeholders
        expect(find.byType(CustomPaint), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'ExerciseFormScreen supports Add, Change, Remove, and Cancel without restoring sample images',
      (tester) async {
        tester.view.physicalSize = const Size(1179, 2556);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);

        final img1 = createFakeGalleryImageSync('img1.png');
        final img2 = createFakeGalleryImageSync('img2.png');
        final img3 = createFakeGalleryImageSync('img3.png');
        String? pickedSourcePath = img1.path;

        final imageService = ExerciseImageService(
          pickGalleryImagePath: () async => pickedSourcePath,
          documentsDirectoryProvider: () async => docsDir,
        );

        // 1. Create exercise with optional image
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ExerciseFormScreen(
                          dbService: dbService,
                          imageService: imageService,
                        ),
                      ),
                    );
                  },
                  child: const Text('CreateForm'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('CreateForm'));
        await pumpUntilFound(
          tester,
          find.byKey(const Key('exercise_name_field')),
        );
        await tester.pump(const Duration(milliseconds: 400));

        expect(
          find.byKey(const Key('exercise_form_image_placeholder')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('add_exercise_image_button')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('exercise_name_field')),
          'Barbell Bench Press',
        );
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('add_exercise_image_button')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('add_exercise_image_button')));
        await pumpUntilFound(
          tester,
          find.byKey(const Key('exercise_form_image_preview')),
        );

        expect(
          find.byKey(const Key('change_exercise_image_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('remove_exercise_image_button')),
          findsOneWidget,
        );

        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('save_exercise_button')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('save_exercise_button')));
        await pumpUntilFound(tester, find.text('CreateForm'));
        await tester.pump(const Duration(milliseconds: 400));

        late Exercise created;
        await tester.runAsync(() async {
          final list = await exerciseRepo.getAllExercises();
          expect(list.length, equals(1));
          created = list.first;
        });
        final firstSavedPath = created.imagePath;
        expect(firstSavedPath, isNotNull);
        expect(File(firstSavedPath!).existsSync(), isTrue);

        // 2. Edit and Change Image -> replaces path in DB and deletes old copied file
        pickedSourcePath = img2.path;
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: Scaffold(
              body: Center(
                child: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ExerciseFormScreen(
                            exercise: created,
                            dbService: dbService,
                            imageService: imageService,
                          ),
                        ),
                      );
                    },
                    child: const Text('EditForm1'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('EditForm1'));
        await pumpUntilFound(
          tester,
          find.byKey(const Key('change_exercise_image_button')),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('change_exercise_image_button')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('change_exercise_image_button')));
        final storedImagesDir = Directory(
          p.join(docsDir.path, 'gym_exercise_images'),
        );
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(milliseconds: 50));
          if (storedImagesDir.listSync().length == 2 &&
              find.byIcon(Icons.photo_library_rounded).evaluate().isNotEmpty) {
            break;
          }
        }
        await tester.pump();
        expect(storedImagesDir.listSync().length, equals(2));
        expect(find.byIcon(Icons.photo_library_rounded), findsOneWidget);
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('save_exercise_button')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('save_exercise_button')));
        await pumpUntilFound(tester, find.text('EditForm1'));
        await tester.pump(const Duration(milliseconds: 400));

        late Exercise afterChange;
        await tester.runAsync(() async {
          afterChange = (await exerciseRepo.getExerciseById(created.id))!;
        });
        final secondSavedPath = afterChange.imagePath;
        expect(secondSavedPath, isNotNull);
        expect(secondSavedPath, isNot(equals(firstSavedPath)));
        expect(File(secondSavedPath!).existsSync(), isTrue);
        expect(File(firstSavedPath).existsSync(), isFalse);

        // 3. Pick image img3 then navigate away WITHOUT saving -> preserves secondSavedPath & cleans up uncommitted copy
        pickedSourcePath = img3.path;
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: Scaffold(
              body: Center(
                child: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ExerciseFormScreen(
                            exercise: afterChange,
                            dbService: dbService,
                            imageService: imageService,
                          ),
                        ),
                      );
                    },
                    child: const Text('EditFormCancel'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('EditFormCancel'));
        await pumpUntilFound(
          tester,
          find.byKey(const Key('change_exercise_image_button')),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('change_exercise_image_button')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('change_exercise_image_button')));
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(milliseconds: 50));
          if (storedImagesDir.listSync().length == 2 &&
              find.byIcon(Icons.photo_library_rounded).evaluate().isNotEmpty) {
            break;
          }
        }
        await tester.pump();
        expect(storedImagesDir.listSync().length, equals(2));
        expect(find.byIcon(Icons.photo_library_rounded), findsOneWidget);

        await tester.pageBack();
        await pumpUntilFound(tester, find.text('EditFormCancel'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(milliseconds: 50));
          if (storedImagesDir.listSync().length == 1) break;
        }

        expect(File(secondSavedPath).existsSync(), isTrue);
        expect(storedImagesDir.listSync().length, equals(1));

        // 4. Edit and Remove Image -> clears DB imagePath and leaves no sample image
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: Scaffold(
              body: Center(
                child: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ExerciseFormScreen(
                            exercise: afterChange,
                            dbService: dbService,
                            imageService: imageService,
                          ),
                        ),
                      );
                    },
                    child: const Text('EditFormRemove'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('EditFormRemove'));
        await pumpUntilFound(
          tester,
          find.byKey(const Key('remove_exercise_image_button')),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('remove_exercise_image_button')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('remove_exercise_image_button')));
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('exercise_form_image_placeholder')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('add_exercise_image_button')),
          findsOneWidget,
        );

        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('save_exercise_button')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('save_exercise_button')));
        await pumpUntilFound(tester, find.text('EditFormRemove'));
        await tester.pump(const Duration(milliseconds: 400));

        await tester.runAsync(() async {
          final afterRemove = (await exerciseRepo.getExerciseById(created.id))!;
          expect(afterRemove.imagePath, isNull);
        });
        expect(File(secondSavedPath).existsSync(), isFalse);
      },
    );

    testWidgets(
      'MuscleDetailScreen displays user-imported image and zoom prompt when present',
      (tester) async {
        tester.view.physicalSize = const Size(1179, 2556);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);

        final imgFile = createFakeGalleryImageSync('muscle_sheet_img.png');
        late Exercise created;
        await tester.runAsync(() async {
          created = await exerciseRepo.createExercise(
            name: 'Incline Chest Press',
            targetMuscleId: 'chest',
            imagePath: imgFile.path,
          );
        });

        await tester.pumpWidget(
          MaterialApp(
            home: MuscleDetailScreen(muscleId: 'chest', dbService: dbService),
          ),
        );

        await pumpUntilFound(
          tester,
          find.byKey(Key('exercise_card_${created.id}')),
        );
        await tester.tap(find.byKey(Key('exercise_card_${created.id}')));
        await pumpUntilFound(
          tester,
          find.byKey(const Key('add_exercise_to_workout_button')),
        );
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.byKey(Key('muscle_detail_image_${created.id}')),
          findsOneWidget,
        );
        expect(find.text('Tap to Zoom'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}
