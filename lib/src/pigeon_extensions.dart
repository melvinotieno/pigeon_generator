import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:pigeon/pigeon.dart';

/// Normalizes a file path using the separators expected by build_runner.
String normalizeOutputPath(String path) {
  return p.posix.normalize(path.replaceAll(r'\', '/'));
}

/// Whether [out] is a file path.
bool hasFileOutput(String? out) {
  return out != null && out.isNotEmpty && out != 'stdout';
}

/// Gets the native interop file path for the given Dart output.
///
/// Example:
/// ```dart
/// final path = nativeInteropDartPath('lib/api.g.dart');
/// // lib/api.native_interop.g.dart
/// ```
String nativeInteropDartPath(String dartOutPath) {
  final path = normalizeOutputPath(dartOutPath);

  // Preserve the file extension specified in the output template.
  for (final extension in ['.g.dart', '.gen.dart', '.dart']) {
    if (path.endsWith(extension)) {
      final name = path.substring(0, path.length - extension.length);
      return '$name.native_interop$extension';
    }
  }

  return '$path.native_interop.dart';
}

extension PigeonOptionsExtension on PigeonOptions {
  /// Whether to generate JNI bindings for Kotlin.
  bool get usesJni =>
      hasFileOutput(dartOut) &&
      hasFileOutput(kotlinOut) &&
      (kotlinOptions?.useJni ?? false);

  /// Whether to generate FFI bindings for Swift.
  bool get usesFfi =>
      hasFileOutput(dartOut) &&
      hasFileOutput(swiftOutPaths?.firstOrNull) &&
      (swiftOptions?.useFfi ?? false);

  /// Whether to generate the Dart native interop file.
  bool get usesNativeInterop =>
      hasFileOutput(dartOut) &&
      ((kotlinOptions?.useJni ?? false) || (swiftOptions?.useFfi ?? false));

  /// Path to the Dart native interop file.
  String? get nativeInteropOut =>
      usesNativeInterop ? nativeInteropDartPath(dartOut!) : null;

  /// Path to the JNIgen configuration file.
  String? get jnigenConfigOut {
    if (!usesJni) return null;

    return _getConfigPath('jnigen', kotlinOptions?.configDirectory);
  }

  /// Path to the generated JNI bindings.
  String? get jniDartOut {
    if (!usesJni) return null;

    final path = normalizeOutputPath(dartOut!);

    return '${p.posix.withoutExtension(path)}.jni.dart';
  }

  /// Path to the FFIgen configuration file.
  String? get ffigenConfigOut {
    if (!usesFfi) return null;

    return _getConfigPath('ffigen', swiftOptions?.configDirectory);
  }

  /// Path to the generated FFI bindings.
  String? get ffiDartOut {
    if (!usesFfi) return null;

    final path = normalizeOutputPath(dartOut!);

    return '${p.posix.withoutExtension(path)}.ffi.dart';
  }

  /// The directory for the Objective-C files generated for Swift FFI.
  String? get swiftObjcGenDir {
    if (!usesFfi) return null;

    final swiftOut = normalizeOutputPath(swiftOutPaths!.first);
    final swiftDir = p.posix.dirname(swiftOut);
    final folder = '${p.posix.basename(swiftDir)}_objc_gen';

    return normalizeOutputPath(p.posix.join(p.posix.dirname(swiftDir), folder));
  }

  /// Path to the Objective-C header shared by all files in the Swift module.
  String? get swiftObjcHeaderOut {
    final directory = swiftObjcGenDir;

    if (directory == null) return null;

    final moduleName = swiftOptions?.ffiModuleName;
    final name = moduleName?.isNotEmpty == true ? moduleName : 'Runner';

    return normalizeOutputPath(p.posix.join(directory, '$name.h'));
  }

  /// Path to the Objective-C source file for the first Swift output.
  String? get swiftObjcSourceOut {
    final directory = swiftObjcGenDir;
    if (directory == null) return null;

    final swiftOut = normalizeOutputPath(swiftOutPaths!.first);
    final fileName = p.posix.basenameWithoutExtension(swiftOut);

    return normalizeOutputPath(p.posix.join(directory, '$fileName.m'));
  }

  /// Gets the directory for the JNIgen or FFIgen configuration file.
  ///
  /// If provided, [languageConfigDir] overrides [configDirectory]. Both paths
  /// are relative to [basePath] unless they already include it.
  String resolveInteropConfigDir(String? languageConfigDir) {
    final base = basePath ?? '';
    String? directory = languageConfigDir?.isNotEmpty == true
        ? languageConfigDir
        : configDirectory;

    if (directory == null || directory.isEmpty) {
      directory = base;
    } else if (base.isNotEmpty) {
      final parent = base.replaceAll(r'\', '/');
      final child = directory.replaceAll(r'\', '/');

      if (!p.posix.equals(parent, child) && !p.posix.isWithin(parent, child)) {
        return normalizeOutputPath(p.posix.join(base, directory));
      }
    }

    if (directory.isEmpty) return '';

    final path = normalizeOutputPath(directory);

    return path == '.' ? '' : path;
  }

  /// Gets the path to the configuration file for the given input.
  String _getConfigPath(String generator, String? configDirectory) {
    final directory = resolveInteropConfigDir(configDirectory);
    String fileName = '${generator}_config.dart';

    if (input?.isNotEmpty == true) {
      final name = p.posix.basenameWithoutExtension(
        input!.replaceAll(r'\', '/'),
      );

      fileName = '${name}_$fileName';
    }

    return normalizeOutputPath(
      p.posix.join(directory, 'tool', 'pigeon', fileName),
    );
  }

  /// Merges input options from a Pigeon file into the current [PigeonOptions].
  ///
  /// Parameters:
  /// - [input]: The path to the Pigeon input file to parse for options
  ///
  /// Returns:
  /// - A new [PigeonOptions] instance with merged options from input file
  /// - Current [PigeonOptions] if no options were found in the input file
  ///
  /// Throws:
  /// - [Exception]: If there are parsing errors in the input file
  ///
  /// Example:
  /// ```dart
  /// final options = PigeonOptions(dartOut: 'lib/api.dart');
  /// final mergedOptions = options.mergeInputOptions('pigeon/messages.dart');
  /// ```
  PigeonOptions mergeInputOptions(String input) {
    final pigeon = Pigeon.setup();
    final results = pigeon.parseFile(input);

    if (results.errors.isNotEmpty) {
      throw Exception('Errors found in input: ${results.errors}');
    }

    return results.pigeonOptions != null
        ? merge(PigeonOptions.fromMap(results.pigeonOptions!))
        : this;
  }

  /// Gets the list of output file paths based on the current [PigeonOptions].
  ///
  /// The following output types are checked:
  /// - Dart output ([dartOut])
  /// - Dart native interop output ([nativeInteropOut])
  /// - Kotlin JNI configuration and bindings ([jnigenConfigOut], [jniDartOut])
  /// - Swift FFI configuration ([ffigenConfigOut])
  /// - Swift FFI bindings and Objective-C files on macOS only ([ffiDartOut],
  ///   [swiftObjcHeaderOut], [swiftObjcSourceOut])
  /// - C++ header and source ([cppHeaderOut], [cppSourceOut])
  /// - GObject header and source ([gobjectHeaderOut], [gobjectSourceOut])
  /// - Kotlin output ([kotlinOut])
  /// - Java output ([javaOut])
  /// - Swift output ([swiftOut])
  /// - Objective-C header and source ([objcHeaderOut], [objcSourceOut])
  /// - AST output ([astOut])
  ///
  /// Returns:
  /// - A [List<String>] containing all non-null output file paths
  ///
  /// Example:
  /// ```dart
  /// final options = PigeonOptions(
  ///   dartOut: 'lib/api.dart',
  /// );
  /// final outputs = options.getOutputs(); // ['lib/api.dart']
  /// ```
  List<String> getOutputs({bool? isMacOS}) {
    final outputs = [
      dartOut,
      nativeInteropOut,
      jnigenConfigOut,
      jniDartOut,
      ffigenConfigOut,
      if (isMacOS ?? Platform.isMacOS) ...[
        ffiDartOut,
        swiftObjcHeaderOut,
        swiftObjcSourceOut,
      ],
      cppHeaderOut,
      cppSourceOut,
      gobjectHeaderOut,
      gobjectSourceOut,
      kotlinOut,
      javaOut,
      ...?swiftOutPaths,
      objcHeaderOut,
      objcSourceOut,
      astOut,
    ];

    return outputs.whereType<String>().toList();
  }

  /// Skips the specified output platforms to prevent code generation for them.
  ///
  /// Parameters:
  /// - [platforms]: A list of platform names to skip. Valid platform names are:
  ///   - `'dart'`: Removes Dart output and options
  ///   - `'java'`: Removes Java output and options
  ///   - `'kotlin'`: Removes Kotlin output and options
  ///   - `'swift'`: Removes Swift output and options
  ///   - `'objc'`: Removes Objective-C header/source output and options
  ///   - `'cpp'`: Removes C++ header/source output and options
  ///   - `'gobject'`: Removes GObject header/source output and options
  ///   - `'ast'`: Removes AST output
  ///
  /// Returns:
  /// - A new [PigeonOptions] instance with the specified platforms removed.
  ///
  /// Example:
  /// ```dart
  /// final options = PigeonOptions(
  ///   dartOut: 'lib/api.dart',
  ///   javaOut: 'android/Api.java',
  /// );
  ///
  /// // Skip Java generation, keeping only Dart
  /// final dartOnlyOptions = options.skipOutputs(['java']);
  /// ```
  PigeonOptions skipOutputs(List<String> platforms) {
    final optionsMap = toMap();

    for (final platform in platforms) {
      switch (platform) {
        case 'dart':
          optionsMap.remove('dartOut');
          optionsMap.remove('dartOptions');
          break;
        case 'java':
          optionsMap.remove('javaOut');
          optionsMap.remove('javaOptions');
          break;
        case 'kotlin':
          optionsMap.remove('kotlinOut');
          optionsMap.remove('kotlinOptions');
          break;
        case 'swift':
          optionsMap.remove('swiftOut');
          optionsMap.remove('swiftOptions');
          break;
        case 'objc':
          optionsMap.remove('objcHeaderOut');
          optionsMap.remove('objcSourceOut');
          optionsMap.remove('objcOptions');
          break;
        case 'cpp':
          optionsMap.remove('cppHeaderOut');
          optionsMap.remove('cppSourceOut');
          optionsMap.remove('cppOptions');
          break;
        case 'gobject':
          optionsMap.remove('gobjectHeaderOut');
          optionsMap.remove('gobjectSourceOut');
          optionsMap.remove('gobjectOptions');
          break;
        case 'ast':
          optionsMap.remove('astOut');
          break;
      }
    }

    return PigeonOptions.fromMap(optionsMap);
  }
}
