class ChronoNativeBridge {
  ChronoNativeBridge({String? libraryPath});

  bool get isNativeLoaded => false;
  String? get loadedPath => null;

  String? evalJsonIfAvailable(String requestJson) => null;

  Map<String, dynamic>? dispatchOp(String op, [Map<String, dynamic> params = const {}]) => null;
}
