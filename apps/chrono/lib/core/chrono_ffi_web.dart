import 'dart:convert';
import 'dart:js_interop';

@JS('window.chronoWasm')
external _ChronoWasmBridge? get _chronoWasm;

extension type _ChronoWasmBridge(JSObject _) implements JSObject {
  @JS('chrono_dispatch_json_wasm')
  external JSString chronoDispatchJsonWasm(JSString req);
}

/// Flutter Web bridge delegating Chrono calculations to the compiled `chrono-core` WASM module.
class ChronoNativeBridge {
  ChronoNativeBridge({String? libraryPath}) : _libraryPath = libraryPath;

  final String? _libraryPath;

  bool get isNativeLoaded => _chronoWasm != null;

  String? get loadedPath =>
      _chronoWasm != null ? (_libraryPath ?? 'wasm://chrono_core_bg.wasm') : null;

  String? evalJsonIfAvailable(String requestJson) {
    final wasm = _chronoWasm;
    if (wasm == null) return null;
    try {
      return wasm.chronoDispatchJsonWasm(requestJson.toJS).toDart;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? dispatchOp(
    String op, [
    Map<String, dynamic> params = const {},
  ]) {
    final raw = evalJsonIfAvailable(jsonEncode({'op': op, 'params': params}));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['ok'] != true) return null;
      final result = decoded['result'];
      return result is Map<String, dynamic> ? result : null;
    } catch (_) {
      return null;
    }
  }
}
