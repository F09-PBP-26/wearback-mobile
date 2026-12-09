import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final libDir = Directory('lib');

  List<File> dartFilesUnder(Directory dir) {
    if (!dir.existsSync()) return const [];
    return dir.listSync(recursive: true).whereType<File>().where((file) => file.path.endsWith('.dart')).toList()
      ..sort((a, b) => a.path.compareTo(b.path));
  }

  String normalizedPath(FileSystemEntity entity) => entity.path.replaceAll('\\', '/');

  group('Feature-first architecture invariants', () {
    test('lib/ contains only main.dart, core/, and features/', () {
      final entries = libDir.listSync().map((e) => normalizedPath(e).split('/').last).toSet();
      expect(entries, equals({'main.dart', 'core', 'features'}));
    });

    test('lib/core/ contains only allowed subdirectories and no empty folders', () {
      const allowedCoreDirs = {'config', 'navigation', 'network', 'widgets'};
      final coreDir = Directory('lib/core');
      final children = coreDir.listSync();

      for (final child in children) {
        expect(child, isA<Directory>(), reason: 'No loose files directly under lib/core/: ${child.path}');
        final name = normalizedPath(child).split('/').last;
        expect(allowedCoreDirs, contains(name), reason: 'Unexpected folder under lib/core/: $name');
        expect(dartFilesUnder(child as Directory), isNotEmpty, reason: 'Empty folder under lib/core/: $name');
      }
    });

    test('lib/features/<feature>/ uses snake_case, allowed subfolders, and *_screen.dart naming', () {
      const allowedFeatureDirs = {'models', 'screens', 'services', 'widgets'};
      final snakeCase = RegExp(r'^[a-z][a-z0-9_]*$');
      final featuresDir = Directory('lib/features');

      for (final feature in featuresDir.listSync()) {
        expect(feature, isA<Directory>(), reason: 'No loose files directly under lib/features/: ${feature.path}');
        final featureName = normalizedPath(feature).split('/').last;
        expect(snakeCase.hasMatch(featureName), isTrue, reason: 'Feature folder must be snake_case: $featureName');

        final subEntries = (feature as Directory).listSync();
        expect(subEntries, isNotEmpty, reason: 'Empty feature directory: $featureName');

        for (final sub in subEntries) {
          expect(
            sub,
            isA<Directory>(),
            reason: 'Place files in models/screens/services/widgets, not directly under ${feature.path}: ${sub.path}',
          );
          final subName = normalizedPath(sub).split('/').last;
          expect(
            allowedFeatureDirs,
            contains(subName),
            reason: 'Unexpected subfolder "$subName" in feature "$featureName"',
          );

          final files = dartFilesUnder(sub as Directory);
          expect(files, isNotEmpty, reason: 'Do not keep empty subfolder: ${sub.path}');

          if (subName == 'screens') {
            for (final file in files) {
              final fileName = normalizedPath(file).split('/').last;
              expect(
                fileName.endsWith('_screen.dart'),
                isTrue,
                reason: 'Screen file must end with _screen.dart: ${file.path}',
              );
            }
          }
        }
      }
    });

    test('module boundaries: no cross-feature imports and no feature imports from core/config or core/widgets', () {
      final importPattern = RegExp(r'''^\s*import\s+['"]([^'"]+)['"]''', multiLine: true);
      final featureImportPattern = RegExp(r'^package:wearback_mobile/features/([^/]+)/');

      for (final file in dartFilesUnder(libDir)) {
        final path = normalizedPath(file);
        final content = file.readAsStringSync();
        final imports = importPattern.allMatches(content).map((m) => m.group(1)!).toList();

        for (final uri in imports) {
          expect(
            uri.startsWith('.'),
            isFalse,
            reason: 'Use package:wearback_mobile/... imports instead of relative import "$uri" in $path',
          );

          final targetFeature = featureImportPattern.firstMatch(uri)?.group(1);
          if (targetFeature == null) continue;

          if (path.startsWith('lib/core/config/') || path.startsWith('lib/core/widgets/')) {
            fail('Core file $path must not import feature "$targetFeature" ($uri)');
          }

          if (path.startsWith('lib/features/')) {
            final ownerFeature = path.split('/')[2];
            expect(
              targetFeature,
              equals(ownerFeature),
              reason: 'Feature "$ownerFeature" ($path) must not import feature "$targetFeature" ($uri)',
            );
          }
        }
      }
    });

    test('backend base host is centralized in ApiConfig and lib/ contains no static JSON datasets', () {
      final allLibFiles = libDir.listSync(recursive: true).whereType<File>().toList();

      for (final file in allLibFiles) {
        final path = normalizedPath(file);
        expect(path.endsWith('.json'), isFalse, reason: 'Do not bundle static JSON datasets in lib/: $path');
        if (!path.endsWith('.dart')) continue;

        final content = file.readAsStringSync();
        if (path != 'lib/core/config/api_config.dart') {
          expect(
            content.contains('hudzaifah51-wearback.pws.cs.ui.ac.id'),
            isFalse,
            reason: 'Use ApiConfig instead of hardcoding the PWS backend host in $path',
          );
          expect(
            content.contains('/api/v1/listings'),
            isFalse,
            reason: 'Use ApiConfig.listingsEndpoint instead of hardcoding /api/v1/listings in $path',
          );
        }
      }
    });

    test('Semantics widgets wrapping ExcludeSemantics with a label set container: true', () {
      final semanticsPattern = RegExp(r'Semantics\s*\(([^)]*label\s*:[^)]*)\)', dotAll: true);

      for (final file in dartFilesUnder(libDir)) {
        final path = normalizedPath(file);
        final content = file.readAsStringSync();
        if (!content.contains('ExcludeSemantics')) continue;

        for (final match in semanticsPattern.allMatches(content)) {
          final args = match.group(1)!;
          if (args.contains('ExcludeSemantics')) {
            expect(
              args.contains('container: true'),
              isTrue,
              reason: 'Semantics wrapping ExcludeSemantics in $path must set container: true so labels do not merge',
            );
          }
        }
      }
    });
  });
}
