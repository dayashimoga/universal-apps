import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';

typedef _DispatchNative = ffi.Pointer<ffi.Int8> Function(ffi.Pointer<ffi.Int8>);
typedef _FreeNative = ffi.Void Function(ffi.Pointer<ffi.Int8>);
typedef _FreeDart = void Function(ffi.Pointer<ffi.Int8>);

class ChronoNativeBridge {
  ChronoNativeBridge({String? libraryPath}) {
    _tryLoad(explicitPath: libraryPath);
  }

  ffi.DynamicLibrary? _lib;
  _DispatchNative? _dispatch;
  _FreeDart? _free;
  String? _loadedPath;

  bool get isNativeLoaded => _dispatch != null && _free != null;
  String? get loadedPath => _loadedPath;

  void _tryLoad({String? explicitPath}) {
    if (Platform.isIOS) {
      try {
        _bind(ffi.DynamicLibrary.process(), 'process');
        return;
      } catch (_) {}
    }
    final candidates = explicitPath != null
        ? <String>[if (explicitPath.isNotEmpty) explicitPath]
        : <String>[
            if (Platform.isWindows) ...[
              'chrono_core.dll',
              'rust/target/release/chrono_core.dll',
              'apps/chrono/rust/target/release/chrono_core.dll',
              'rust/target/debug/chrono_core.dll',
            ],
            if (Platform.isLinux || Platform.isAndroid) ...[
              'libchrono_core.so',
              'rust/target/release/libchrono_core.so',
              'apps/chrono/rust/target/release/libchrono_core.so',
            ],
            if (Platform.isMacOS) ...[
              'libchrono_core.dylib',
              'rust/target/release/libchrono_core.dylib',
              'apps/chrono/rust/target/release/libchrono_core.dylib',
            ],
          ];
    for (final path in candidates) {
      try {
        _bind(ffi.DynamicLibrary.open(path), path);
        return;
      } catch (_) {
        // Fallback to pure Dart engine when native binary is not bundled.
      }
    }
  }

  void _bind(ffi.DynamicLibrary lib, String sourcePath) {
    _lib = lib;
    _dispatch = _lib!
        .lookup<ffi.NativeFunction<_DispatchNative>>('chrono_dispatch_json')
        .asFunction();
    _free = _lib!
        .lookup<ffi.NativeFunction<_FreeNative>>('chrono_free_string')
        .asFunction();
    _loadedPath = sourcePath;
  }

  String? evalJsonIfAvailable(String requestJson) {
    final fn = _dispatch;
    final freeFn = _free;
    if (fn == null || freeFn == null) return null;
    final reqPtr = requestJson.toNativeUtf8(allocator: calloc).cast<ffi.Int8>();
    ffi.Pointer<ffi.Int8>? resPtr;
    try {
      resPtr = fn(reqPtr);
      if (resPtr == ffi.nullptr) return null;
      return resPtr.cast<Utf8>().toDartString();
    } finally {
      calloc.free(reqPtr);
      if (resPtr != null && resPtr != ffi.nullptr) {
        freeFn(resPtr);
      }
    }
  }

  Map<String, dynamic>? dispatchOp(String op, [Map<String, dynamic> params = const {}]) {
    final raw = evalJsonIfAvailable(jsonEncode({'op': op, 'params': params}));
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return null;
    if (decoded['ok'] != true) return null;
    final result = decoded['result'];
    return result is Map<String, dynamic> ? result : null;
  }
}
