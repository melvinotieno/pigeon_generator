import 'dart:io';

import 'package:pigeon_generator/src/pigeon_config.dart';
import 'package:test/test.dart';

void main() {
  group('PigeonConfig', () {
    late Directory tempDir;
    late String originalDir;

    setUpAll(() async {
      originalDir = Directory.current.path;
      tempDir = await Directory.systemTemp.createTemp('pigeon_config_test_');
      Directory.current = tempDir;
    });

    tearDownAll(() async {
      Directory.current = originalDir;

      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    group('fromMap', () {
      test('should create config with minimal map using defaults', () async {
        await Directory('pigeons').create();
        await File('pigeons/copyright.txt').writeAsString('Copyright © 2024');

        final config = PigeonConfig.fromMap({});

        expect(config.inputs, equals('pigeons'));
        expect(config.outTemplate, equals('name.g.extension'));
        expect(config.copyrightHeader, equals('pigeons/copyright.txt'));
        expect(config.debugGenerators, isNull);
        expect(config.basePath, isNull);
        expect(config.skipOutputs, isNull);
        expect(config.outFolder, isNull);
        expect(config.outTemplate, equals('name.g.extension'));
        expect(config.appDirectory, isNull);
        expect(config.configDirectory, isNull);
      });

      test('should create config from map configuration', () {
        final map = {
          'inputs': 'files',
          'copyright_header': 'files/copyright.txt',
          'debug_generators': true,
          'base_path': '/base',
          'ignore_lints': false,
          'out_folder': 'generated',
          'out_template': 'name.generated.extension',
          'app_directory': 'example',
          'config_directory': 'example',
        };

        final config = PigeonConfig.fromMap(map);

        expect(config.inputs, equals('files'));
        expect(config.copyrightHeader, equals('files/copyright.txt'));
        expect(config.debugGenerators, isTrue);
        expect(config.basePath, equals('/base'));
        expect(config.ignoreLints, isFalse);
        expect(config.outFolder, equals('generated'));
        expect(config.outTemplate, equals('name.generated.extension'));
        expect(config.appDirectory, equals('example'));
        expect(config.configDirectory, equals('example'));
      });
    });

    group('getPigeonOptions', () {
      test('should return proper output paths', () async {
        final content = '''
          import 'package:pigeon/pigeon.dart';

          @HostApi()
          abstract class ApiFile {
            @async
            void sendMessage(String message);
          }
        ''';

        await Directory('pigeons').create(recursive: true);
        await File('pigeons/api_file.dart').writeAsString(content);
        await File('pigeons/copyright.txt').writeAsString('Copyright © 2024');

        final config = PigeonConfig.fromMap({'swift': true});
        final options = config.getPigeonOptions('pigeons/api_file.dart');

        expect(options.dartOut, equals('lib/api_file.g.dart'));
        expect(options.swiftOut, equals(['ios/Runner/ApiFile.g.swift']));
        expect(options.copyrightHeader, equals('pigeons/copyright.txt'));
      });

      test('should pass native interop options into PigeonOptions', () async {
        final content = '''
          import 'package:pigeon/pigeon.dart';

          @HostApi()
          abstract class InteropApi {
            String ping();
          }
        ''';

        await Directory('pigeons').create(recursive: true);
        await File('pigeons/interop_api.dart').writeAsString(content);

        final config = PigeonConfig.fromMap({
          'app_directory': 'example',
          'config_directory': 'example',
          'kotlin': {
            'out': 'android/src/main/kotlin/com/example',
            'options': {
              'package': 'com.example',
              'use_jni': true,
              'jni_class_paths': ['build/classes'],
            },
          },
          'swift': {
            'out': 'ios/Classes',
            'options': {'use_ffi': true, 'ffi_module_name': 'example_plugin'},
          },
        });

        final options = config.getPigeonOptions('pigeons/interop_api.dart');

        expect(options.appDirectory, equals('example'));
        expect(options.configDirectory, equals('example'));
        expect(options.kotlinOptions?.useJni, isTrue);
        expect(options.kotlinOptions?.jniClassPaths, equals(['build/classes']));
        expect(options.swiftOptions?.useFfi, isTrue);
        expect(options.swiftOptions?.ffiModuleName, equals('example_plugin'));
      });
    });
  });
}
