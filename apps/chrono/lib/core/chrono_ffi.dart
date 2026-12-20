export 'chrono_ffi_stub.dart'
    if (dart.library.js_interop) 'chrono_ffi_web.dart'
    if (dart.library.ffi) 'chrono_ffi_native.dart';
