import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:pigeon/pigeon.dart';
import 'package:pigeon_generator/src/pigeon_extensions.dart';
import 'package:test/test.dart';

void main() {
  group('PigeonOptionsExtension', () {
    late Directory tempDir;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('pigeon_test_');
    });

    tearDownAll(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    group('mergeInputOptions', () {
      test('should return original options when no options found', () async {
        final content = '''
          import 'package:pigeon/pigeon.dart';

          @HostApi()
          abstract class DefaultsApi {
            @async
            void sendMessage(String message);
          }
        ''';

        final file = File(p.join(tempDir.path, 'defaults.dart'));
        await file.writeAsString(content);

        final options = PigeonOptions(dartOut: 'lib/api.dart');
        final mergedOptions = options.mergeInputOptions(file.path);

        expect(identical(options, mergedOptions), isTrue);
      });

      test('should merge options when found in input file', () async {
        final content = '''
          import 'package:pigeon/pigeon.dart';

          @ConfigurePigeon(
            PigeonOptions(
              dartOut: 'lib/overridden_api.dart',
              javaOut: 'android/Api.java',
            )
          )
          @HostApi()
          abstract class OverridesApi {
            @async
            void sendMessage(String message);
          }
        ''';

        final file = File(p.join(tempDir.path, 'overrides.dart'));
        await file.writeAsString(content);

        final options = PigeonOptions(dartOut: 'lib/api.dart');
        final mergedOptions = options.mergeInputOptions(file.path);

        expect(mergedOptions.dartOut, equals('lib/overridden_api.dart'));
        expect(mergedOptions.javaOut, equals('android/Api.java'));
      });
    });

    group('nativeInteropDartPath', () {
      test('should preserve the Dart file extension', () {
        expect(
          nativeInteropDartPath('lib/api.g.dart'),
          equals('lib/api.native_interop.g.dart'),
        );
        expect(
          nativeInteropDartPath('lib/api.gen.dart'),
          equals('lib/api.native_interop.gen.dart'),
        );
        expect(
          nativeInteropDartPath('lib/api.dart'),
          equals('lib/api.native_interop.dart'),
        );
        expect(
          nativeInteropDartPath('lib/api'),
          equals('lib/api.native_interop.dart'),
        );
      });
    });

    group('getOutputs', () {
      test('should return empty list when no outputs are set', () {
        final options = PigeonOptions();
        final outputs = options.getOutputs();

        expect(outputs, isEmpty);
      });

      test('should return all set outputs', () {
        final options = PigeonOptions(
          dartOut: 'lib/api.dart',
          cppHeaderOut: 'cpp/api.h',
          cppSourceOut: 'cpp/api.cpp',
          gobjectHeaderOut: 'gobject/api.h',
          gobjectSourceOut: 'gobject/api.c',
          kotlinOut: 'android/Api.kt',
          javaOut: 'android/Api.java',
          swiftOut: 'ios/Api.swift',
          objcHeaderOut: 'ios/Api.h',
          objcSourceOut: 'ios/Api.m',
          astOut: 'ast/api.ast',
        );

        final outputs = options.getOutputs();

        final expected = [
          'lib/api.dart',
          'cpp/api.h',
          'cpp/api.cpp',
          'gobject/api.h',
          'gobject/api.c',
          'android/Api.kt',
          'android/Api.java',
          'ios/Api.swift',
          'ios/Api.h',
          'ios/Api.m',
          'ast/api.ast',
        ];

        expect(outputs, containsAll(expected));
      });

      test('should include Kotlin JNI outputs when useJni is true', () {
        final options = PigeonOptions(
          input: 'pigeons/flow.dart',
          dartOut: 'lib/src/pigeons/flow.g.dart',
          kotlinOut: 'android/src/main/kotlin/com/example/Flow.g.kt',
          kotlinOptions: const KotlinOptions(
            package: 'com.example',
            useJni: true,
          ),
        );

        final outputs = options.getOutputs(isMacOS: false);

        final expected = [
          'lib/src/pigeons/flow.g.dart',
          'lib/src/pigeons/flow.native_interop.g.dart',
          'tool/pigeon/flow_jnigen_config.dart',
          'lib/src/pigeons/flow.g.jni.dart',
          'android/src/main/kotlin/com/example/Flow.g.kt',
        ];

        expect(outputs, containsAll(expected));
      });

      test('should use the configured JNIgen directory', () {
        final topLevel = PigeonOptions(
          input: 'pigeons/flow.dart',
          dartOut: 'lib/flow.g.dart',
          kotlinOut: 'android/Flow.g.kt',
          configDirectory: 'example',
          kotlinOptions: const KotlinOptions(useJni: true),
        );

        expect(
          topLevel.jnigenConfigOut,
          equals('example/tool/pigeon/flow_jnigen_config.dart'),
        );

        final kotlinOverride = PigeonOptions(
          input: 'pigeons/flow.dart',
          dartOut: 'lib/flow.g.dart',
          kotlinOut: 'android/Flow.g.kt',
          configDirectory: 'top',
          kotlinOptions: const KotlinOptions(
            useJni: true,
            configDirectory: 'kotlin_cfg',
          ),
        );

        expect(
          kotlinOverride.jnigenConfigOut,
          equals('kotlin_cfg/tool/pigeon/flow_jnigen_config.dart'),
        );
      });

      test('should only include Swift FFI bindings on macOS', () {
        final options = PigeonOptions(
          input: 'pigeons/flow.dart',
          dartOut: 'lib/src/pigeons/flow.g.dart',
          swiftOut: [
            'darwin/Classes/Flow.g.swift',
            'macos/Classes/Flow.g.swift',
          ],
          swiftOptions: const SwiftOptions(
            useFfi: true,
            ffiModuleName: 'file_flow',
          ),
        );

        final expected = [
          'lib/src/pigeons/flow.g.dart',
          'lib/src/pigeons/flow.native_interop.g.dart',
          'tool/pigeon/flow_ffigen_config.dart',
          'darwin/Classes/Flow.g.swift',
          'macos/Classes/Flow.g.swift',
        ];

        final macOSOutputs = [
          'lib/src/pigeons/flow.g.ffi.dart',
          'darwin/Classes_objc_gen/file_flow.h',
          'darwin/Classes_objc_gen/Flow.g.m',
        ];

        final outputs = options.getOutputs(isMacOS: false);

        expect(outputs, containsAll(expected));
        for (final output in macOSOutputs) {
          expect(outputs, isNot(contains(output)));
        }

        expect(
          options.getOutputs(isMacOS: true),
          containsAll([...expected, ...macOSOutputs]),
        );
      });

      test('should default Swift FFI module header name to Runner.h', () {
        final options = PigeonOptions(
          input: 'pigeons/api.dart',
          dartOut: 'lib/api.g.dart',
          swiftOut: 'ios/Runner/Api.g.swift',
          swiftOptions: const SwiftOptions(useFfi: true),
        );

        expect(
          options.swiftObjcHeaderOut,
          equals('ios/Runner_objc_gen/Runner.h'),
        );
        expect(
          options.swiftObjcSourceOut,
          equals('ios/Runner_objc_gen/Api.g.m'),
        );
      });
    });

    group('skipOutputs', () {
      test('skips outputs correctly', () {
        final options = PigeonOptions(
          dartOut: 'lib/api.dart',
          cppHeaderOut: 'cpp/api.h',
          cppSourceOut: 'cpp/api.cpp',
          gobjectHeaderOut: 'gobject/api.h',
          gobjectSourceOut: 'gobject/api.c',
          kotlinOut: 'android/Api.kt',
          javaOut: 'android/Api.java',
          swiftOut: 'ios/Api.swift',
          objcHeaderOut: 'ios/Api.h',
          objcSourceOut: 'ios/Api.m',
          astOut: 'ast/api.ast',
        );

        final skipOutputs = [
          'dart',
          'java',
          'kotlin',
          'swift',
          'objc',
          'cpp',
          'gobject',
          'ast',
        ];

        final result = options.skipOutputs(skipOutputs);

        expect(result.dartOut, isNull);
        expect(result.dartOptions, isNull);
        expect(result.javaOut, isNull);
        expect(result.javaOptions, isNull);
        expect(result.kotlinOut, isNull);
        expect(result.kotlinOptions, isNull);
        expect(result.swiftOut, isNull);
        expect(result.swiftOptions, isNull);
        expect(result.objcHeaderOut, isNull);
        expect(result.objcSourceOut, isNull);
        expect(result.objcOptions, isNull);
        expect(result.cppHeaderOut, isNull);
        expect(result.cppSourceOut, isNull);
        expect(result.cppOptions, isNull);
        expect(result.gobjectHeaderOut, isNull);
        expect(result.gobjectSourceOut, isNull);
        expect(result.gobjectOptions, isNull);
        expect(result.astOut, isNull);
      });

      test('should remove native interop outputs for skipped platforms', () {
        final options = PigeonOptions(
          input: 'pigeons/flow.dart',
          dartOut: 'lib/flow.g.dart',
          kotlinOut: 'android/Flow.g.kt',
          kotlinOptions: const KotlinOptions(useJni: true),
          swiftOut: 'ios/Runner/Flow.g.swift',
          swiftOptions: const SwiftOptions(useFfi: true),
        );

        final noKotlin = options.skipOutputs(['kotlin']);

        expect(noKotlin.usesJni, isFalse);
        expect(noKotlin.usesFfi, isTrue);
        expect(noKotlin.jnigenConfigOut, isNull);
        expect(noKotlin.jniDartOut, isNull);
        expect(
          noKotlin.nativeInteropOut,
          equals('lib/flow.native_interop.g.dart'),
        );

        final noSwift = options.skipOutputs(['swift']);

        expect(noSwift.usesFfi, isFalse);
        expect(noSwift.usesJni, isTrue);
        expect(noSwift.ffigenConfigOut, isNull);
        expect(noSwift.ffiDartOut, isNull);
        expect(noSwift.swiftObjcHeaderOut, isNull);

        final noDart = options.skipOutputs(['dart']);

        expect(noDart.usesJni, isFalse);
        expect(noDart.usesFfi, isFalse);
        expect(noDart.usesNativeInterop, isFalse);
        expect(noDart.nativeInteropOut, isNull);
      });
    });
  });
}
