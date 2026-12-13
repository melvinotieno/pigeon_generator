import 'dart:io';

import 'package:pigeon_generator/src/config/swift_config.dart';
import 'package:test/test.dart';

void main() {
  group('SwiftConfig', () {
    late Directory tempDir;
    late String originalDir;

    setUpAll(() async {
      originalDir = Directory.current.path;
      tempDir = await Directory.systemTemp.createTemp('swift_config_test_');
      Directory.current = tempDir;
    });

    tearDownAll(() async {
      Directory.current = originalDir;

      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    group('fromMap', () {
      test('should return null values when disabled', () {
        // Tests for null value
        SwiftConfig config = SwiftConfig.fromMap(null);

        expect(config.out, isNull);
        expect(config.getOptions('test_file'), isNull);

        // Tests for false value
        config = SwiftConfig.fromMap(false);

        expect(config.out, isNull);
        expect(config.getOptions('test_file'), isNull);
      });

      test('should return config with provided values', () {
        final map = {'out': 'path/to/output'};

        // Tests without base folder path
        SwiftConfig config = SwiftConfig.fromMap(map);

        expect(config.out?.first.path, equals('path/to/output'));
        expect(config.out?.first.extension, equals('swift'));
        expect(config.out?.first.pascalCase, isTrue);
        expect(config.out?.first.append, isNull);

        // Tests with base folder path
        config = SwiftConfig.fromMap(map, 'my_project');

        expect(config.out?.first.path, equals('path/to/output'));
        expect(config.out?.first.extension, equals('swift'));
        expect(config.out?.first.pascalCase, isTrue);
        expect(config.out?.first.append, isNull);

        // Tests with multiple output paths
        final multiMap = {
          'out': ['ios/Runner', 'macos/Runner'],
        };
        config = SwiftConfig.fromMap(multiMap);

        expect(
          config.out?.map((e) => e.path),
          equals(['ios/Runner', 'macos/Runner']),
        );
      });

      test('should return default values for any other type', () async {
        // Tests for true value
        SwiftConfig config = SwiftConfig.fromMap(true);

        expect(config.out?.first.path, equals('ios/Runner'));
        expect(config.out?.first.extension, equals('swift'));
        expect(config.out?.first.pascalCase, isTrue);
        expect(config.out?.first.append, isNull);

        // For null to return default values, there needs to exist an ios
        // directory in the root of the project.
        await Directory('ios').create();

        config = SwiftConfig.fromMap(null, 'project/folder');

        expect(config.out?.first.path, equals('ios/Runner/Project/Folder'));
        expect(config.out?.first.extension, equals('swift'));
        expect(config.out?.first.pascalCase, isTrue);
        expect(config.out?.first.append, isNull);
      });
    });

    group('getOptions', () {
      test('should return options with provided values', () {
        final map = {
          'options': {
            'include_error_class': false,
            'copyright_header': ['Copyright 2024'],
          },
        };

        final config = SwiftConfig.fromMap(map);
        final options = config.getOptions('custom');

        expect(options?.includeErrorClass, isFalse);
        expect(options?.errorClassName, 'CustomError');
        expect(options?.copyrightHeader, ['Copyright 2024']);
      });

      test('should return FFI and Pigeon 30 options when provided', () {
        final map = {
          'out': 'darwin/Classes',
          'options': {
            'include_error_class': true,
            'use_ffi': true,
            'ffi_module_name': 'file_flow',
            'app_directory': 'example',
            'config_directory': 'example',
            'apple_sdk_path': '/path/to/iPhoneOS.sdk',
            'apple_sdk_triple': 'arm64-apple-ios',
            'copyright_header': <dynamic>['Copyright 2026'],
          },
        };

        final config = SwiftConfig.fromMap(map);
        final options = config.getOptions('custom');

        expect(config.useFfi, isTrue);
        expect(config.includeErrorClass, isTrue);
        expect(config.appDirectory, equals('example'));
        expect(config.configDirectory, equals('example'));

        expect(options?.errorClassName, equals('CustomError'));
        expect(options?.includeErrorClass, isTrue);
        expect(options?.useFfi, isTrue);
        expect(options?.ffiModuleName, equals('file_flow'));
        expect(options?.appDirectory, equals('example'));
        expect(options?.configDirectory, equals('example'));
        expect(options?.appleSdkPath, equals('/path/to/iPhoneOS.sdk'));
        expect(options?.appleSdkTriple, equals('arm64-apple-ios'));
        expect(options?.copyrightHeader, equals(['Copyright 2026']));
      });
    });
  });
}
