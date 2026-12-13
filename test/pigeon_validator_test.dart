import 'dart:io';

import 'package:pigeon_generator/src/pigeon_config.dart';
import 'package:pigeon_generator/src/pigeon_validator.dart';
import 'package:pigeon_generator/src/utilities/android.dart';
import 'package:test/test.dart';

void main() {
  group('PigeonValidator', () {
    late Directory tempDir;
    late String originalDir;

    setUp(() async {
      originalDir = Directory.current.path;
      tempDir = await Directory.systemTemp.createTemp('pigeon_validator_test_');
      Directory.current = tempDir;
    });

    tearDown(() async {
      Directory.current = originalDir;
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
      Android.reset();
    });

    Matcher throwsValidatorException(String field) => throwsA(
      isA<ValidatorException>().having((e) => e.field, 'field', equals(field)),
    );

    test('validates minimal default config', () {
      final config = PigeonConfig.fromMap({});
      expect(() => PigeonValidator.validate(config), returnsNormally);
    });

    test('rejects invalid inputs folder', () {
      final config = PigeonConfig.fromMap({'inputs': 'pigeons/api.dart'});
      expect(
        () => PigeonValidator.validate(config),
        throwsValidatorException('inputs'),
      );
    });

    test('validates copyright_header file existence', () async {
      final missingConfig = PigeonConfig.fromMap({
        'copyright_header': 'pigeons/missing.txt',
      });
      expect(
        () => PigeonValidator.validate(missingConfig),
        throwsValidatorException('copyright_header'),
      );

      final folderConfig = PigeonConfig.fromMap({
        'copyright_header': 'pigeons',
      });
      expect(
        () => PigeonValidator.validate(folderConfig),
        throwsValidatorException('copyright_header'),
      );

      await Directory('pigeons').create(recursive: true);
      await File('pigeons/copyright.txt').writeAsString('Copyright');
      final validConfig = PigeonConfig.fromMap({
        'copyright_header': 'pigeons/copyright.txt',
      });
      expect(() => PigeonValidator.validate(validConfig), returnsNormally);
    });

    group('top-level native interop options', () {
      test('accepts valid app_directory and config_directory values', () {
        for (final dir in ['example', './', '.', 'example/nested']) {
          final config = PigeonConfig.fromMap({
            'app_directory': dir,
            'config_directory': dir,
          });
          expect(() => PigeonValidator.validate(config), returnsNormally);
        }
      });

      test('rejects invalid app_directory and config_directory values', () {
        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({'app_directory': ''}),
          ),
          throwsValidatorException('app_directory'),
        );
        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({'app_directory': 'example/app.dart'}),
          ),
          throwsValidatorException('app_directory'),
        );
        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({'config_directory': 'config.yaml'}),
          ),
          throwsValidatorException('config_directory'),
        );
      });
    });

    group('kotlin native interop options', () {
      test('accepts valid kotlin JNI options including jar classpaths', () {
        final config = PigeonConfig.fromMap({
          'kotlin': {
            'out': 'android/src/main/kotlin/com/example',
            'options': {
              'package': 'com.example',
              'use_jni': true,
              'app_directory': 'example',
              'config_directory': './',
              'jni_class_paths': [
                'example/build/app/tmp/kotlin-classes/release',
                'libs/dependency.jar',
              ],
            },
          },
        });
        expect(() => PigeonValidator.validate(config), returnsNormally);
      });

      test('rejects invalid kotlin app_directory and config_directory', () {
        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({
              'kotlin': {
                'out': 'android/src/main/kotlin/com/example',
                'options': {'app_directory': 'app.gradle'},
              },
            }),
          ),
          throwsValidatorException('kotlin.options.app_directory'),
        );

        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({
              'kotlin': {
                'out': 'android/src/main/kotlin/com/example',
                'options': {'config_directory': ''},
              },
            }),
          ),
          throwsValidatorException('kotlin.options.config_directory'),
        );
      });

      test('rejects empty or non-string jni_class_paths entries', () {
        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({
              'kotlin': {
                'out': 'android/src/main/kotlin/com/example',
                'options': {
                  'jni_class_paths': ['valid/path', '   '],
                },
              },
            }),
          ),
          throwsValidatorException('kotlin.options.jni_class_paths'),
        );

        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({
              'kotlin': {
                'out': 'android/src/main/kotlin/com/example',
                'options': {
                  'jni_class_paths': [123],
                },
              },
            }),
          ),
          throwsValidatorException('kotlin.options.jni_class_paths'),
        );
      });
    });

    group('swift native interop options', () {
      test('accepts valid swift FFI options', () {
        final config = PigeonConfig.fromMap({
          'swift': {
            'out': 'ios/Runner',
            'options': {
              'use_ffi': true,
              'ffi_module_name': 'Runner',
              'include_error_class': true,
              'app_directory': 'example',
              'config_directory': 'example',
            },
          },
        });
        expect(() => PigeonValidator.validate(config), returnsNormally);
      });

      test('rejects use_ffi with include_error_class false', () {
        final config = PigeonConfig.fromMap({
          'swift': {
            'out': 'ios/Runner',
            'options': {'use_ffi': true, 'include_error_class': false},
          },
        });
        expect(
          () => PigeonValidator.validate(config),
          throwsValidatorException('swift.options.include_error_class'),
        );
      });

      test('allows include_error_class false when use_ffi is false', () {
        final config = PigeonConfig.fromMap({
          'swift': {
            'out': 'ios/Runner',
            'options': {'use_ffi': false, 'include_error_class': false},
          },
        });
        expect(() => PigeonValidator.validate(config), returnsNormally);
      });

      test('rejects invalid swift app_directory and config_directory', () {
        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({
              'swift': {
                'out': 'ios/Runner',
                'options': {'app_directory': 'ios/Runner.xcodeproj'},
              },
            }),
          ),
          throwsValidatorException('swift.options.app_directory'),
        );

        expect(
          () => PigeonValidator.validate(
            PigeonConfig.fromMap({
              'swift': {
                'out': 'ios/Runner',
                'options': {'config_directory': 'foo.dart'},
              },
            }),
          ),
          throwsValidatorException('swift.options.config_directory'),
        );
      });
    });
  });
}
