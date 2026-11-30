import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GYM-P1-001 & GYM-P1-003 — 3D Asset & Web Viewer Integrity Tests', () {
    final modelsDir = Directory('assets/gym/models');
    final glbFile = File('assets/gym/models/male_anatomy.glb');
    final manifestFile = File('assets/gym/models/manifest.json');
    final licenseFile = File('assets/gym/models/LICENSE.txt');
    final noticeFile = File('assets/gym/models/NOTICE.txt');

    final webDir = Directory('assets/gym/web');
    final indexHtmlFile = File('assets/gym/web/index.html');
    final bundleJsFile = File('assets/gym/web/gym_viewer_bundle.js');
    final pubspecFile = File('pubspec.yaml');

    test('All required 3D model and license files exist', () {
      expect(modelsDir.existsSync(), isTrue, reason: 'Models directory must exist');
      expect(glbFile.existsSync(), isTrue, reason: 'male_anatomy.glb must exist');
      expect(manifestFile.existsSync(), isTrue, reason: 'manifest.json must exist');
      expect(licenseFile.existsSync(), isTrue, reason: 'LICENSE.txt must exist');
      expect(noticeFile.existsSync(), isTrue, reason: 'NOTICE.txt must exist');
    });

    test('All required web viewer bundle files exist', () {
      expect(webDir.existsSync(), isTrue, reason: 'Web assets directory must exist');
      expect(indexHtmlFile.existsSync(), isTrue, reason: 'index.html must exist');
      expect(bundleJsFile.existsSync(), isTrue, reason: 'gym_viewer_bundle.js must exist');
      expect(bundleJsFile.lengthSync(), greaterThan(100 * 1024), reason: 'Bundle must be non-trivial compiled JS');
    });

    test('pubspec.yaml registers gym assets', () {
      final pubspec = pubspecFile.readAsStringSync();
      expect(pubspec.contains('assets/gym/models/'), isTrue, reason: 'pubspec.yaml must register models dir');
      expect(pubspec.contains('assets/gym/web/'), isTrue, reason: 'pubspec.yaml must register web assets dir');
    });

    test('GLB file size is optimized for mobile (< 10MB)', () {
      final sizeInBytes = glbFile.lengthSync();
      final sizeInMB = sizeInBytes / (1024 * 1024);
      expect(sizeInMB, lessThan(10.0), reason: 'Model size should be below 10MB for fast load and low RAM footprint');
      expect(sizeInMB, greaterThan(1.0), reason: 'Model size should be reasonable for a 126-muscle segmented model');
    });

    test('GLB binary header is valid glTF 2.0', () {
      final bytes = glbFile.readAsBytesSync();
      expect(bytes.length, greaterThan(20), reason: 'GLB must have valid header');

      // Magic: 'glTF' in ASCII = 0x46546C67
      final magic = ByteData.sublistView(bytes, 0, 4).getUint32(0, Endian.little);
      expect(magic, equals(0x46546C67), reason: 'Invalid glTF magic number');

      // Version: 2
      final version = ByteData.sublistView(bytes, 4, 8).getUint32(0, Endian.little);
      expect(version, equals(2), reason: 'Expected glTF version 2');

      // Total file length matches header length
      final declaredLength = ByteData.sublistView(bytes, 8, 12).getUint32(0, Endian.little);
      expect(declaredLength, equals(bytes.length), reason: 'Declared length in header must match actual file size');
    });

    test('manifest.json contains valid 18 muscle groups and 126 anatomical regions', () {
      final jsonStr = manifestFile.readAsStringSync();
      final data = jsonDecode(jsonStr) as Map<String, dynamic>;

      expect(data['version'], equals(1));
      expect(data['model']['id'], equals('male'));

      final regions = data['regions'] as List<dynamic>;
      expect(regions.length, equals(126), reason: 'Must have exactly 126 anatomical regions');

      final muscleGroups = <String>{};
      for (final r in regions) {
        expect(r['id'], isNotNull);
        expect(r['muscle'], isNotNull);
        expect(r['side'], anyOf('left', 'right', 'both'));
        muscleGroups.add(r['muscle'] as String);
      }

      // Check essential muscle groups
      expect(muscleGroups, containsAll([
        'chest',
        'biceps',
        'triceps',
        'quads',
        'hamstrings',
        'glutes',
        'lats',
        'abdominals',
        'calves',
        'front-shoulders',
        'rear-shoulders',
        'traps',
        'lowerback',
      ]));
      expect(muscleGroups.length, equals(18), reason: 'Must cover 18 distinct anatomical muscle groups');
    });

    test('GLB internal nodes contain mesh targets matching anatomical manifest', () {
      final bytes = glbFile.readAsBytesSync();
      // First chunk is JSON
      final chunkLength = ByteData.sublistView(bytes, 12, 16).getUint32(0, Endian.little);
      final chunkType = ByteData.sublistView(bytes, 16, 20).getUint32(0, Endian.little);
      expect(chunkType, equals(0x4E4F534A));

      final jsonBytes = bytes.sublist(20, 20 + chunkLength);
      final gltf = jsonDecode(utf8.decode(jsonBytes)) as Map<String, dynamic>;

      final nodes = (gltf['nodes'] as List<dynamic>).cast<Map<String, dynamic>>();
      final nodeNames = nodes.map((n) => n['name'] as String? ?? '').toList();

      expect(nodeNames.length, greaterThanOrEqualTo(126));

      // Check key muscle node names are present in the GLB
      final sampleExpectedSubstrings = [
        'pectoralis-major',
        'anterior-deltoid',
        'lateral-deltoid',
        'posterior-deltoid',
        'biceps',
        'triceps',
        'rectus-abdominis',
        'latissimus-dorsi',
        'rectus-femoris',
        'gluteus-maximus',
        'gastrocnemius',
      ];

      for (final expected in sampleExpectedSubstrings) {
        final matches = nodeNames.where((name) => name.contains(expected));
        expect(
          matches.isNotEmpty,
          isTrue,
          reason: 'Expected node containing "$expected" to be present in GLB, found none',
        );
      }
    });

    test('index.html contains interaction mode hooks and container', () {
      final html = indexHtmlFile.readAsStringSync();
      expect(html.contains('id="viewer-container"'), isTrue);
      expect(html.contains('setInteractionMode'), isTrue);
      expect(html.contains('setCameraView'), isTrue);
      expect(html.contains('selectMuscle'), isTrue);
      expect(html.contains('gym_viewer_bundle.js'), isTrue);
    });

    test('Optional generated anatomical sample exercise assets exist and are non-empty', () {
      final sampleFiles = [
        'assets/exercises/bench_press_anatomy.jpg',
        'assets/exercises/chest_dips_anatomy.jpg',
        'assets/exercises/incline_dumbbell_press_anatomy.jpg',
      ];
      for (final path in sampleFiles) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: '$path must exist');
        expect(file.lengthSync(), greaterThan(10 * 1024), reason: '$path must be non-empty');
      }
    });
  });
}
