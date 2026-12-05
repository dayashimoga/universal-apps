import 'dart:convert';
import 'dart:js_interop';
import '../core/chrono_ffi.dart';
import 'chrono_storage_contract.dart';

@JS('window.localStorage')
external _WebStorage? get _localStorage;

extension type _WebStorage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
}

ChronoStorageBackend createDefaultChronoStorage({
  ChronoNativeBridge? bridge,
  String? dbPath,
}) =>
    WebChronoStorage();

class WebChronoStorage implements ChronoStorageBackend {
  static const String _recordsKey = 'chrono.v2.records';
  static const String _prefsKey = 'chrono.v2.prefs';
  final InMemoryChronoStorage _cache = InMemoryChronoStorage();

  @override
  bool get isPersistent => true;

  @override
  String get backendLabel => 'web-localstorage';

  String? _readRaw(String key) {
    try {
      return _localStorage?.getItem(key.toJS)?.toDart;
    } catch (_) {
      return null;
    }
  }

  void _writeRaw(String key, String value) {
    try {
      _localStorage?.setItem(key.toJS, value.toJS);
    } catch (_) {}
  }

  @override
  List<Map<String, dynamic>> loadRecords() {
    final raw = _readRaw(_recordsKey);
    if (raw == null || raw.isEmpty) return _cache.loadRecords();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final list = [
          for (final item in decoded)
            if (item is Map<String, dynamic>) Map<String, dynamic>.from(item),
        ];
        _cache.replaceRecords(list);
        return list;
      }
    } catch (_) {}
    return _cache.loadRecords();
  }

  @override
  void upsertRecord(Map<String, dynamic> record) {
    final list = loadRecords();
    final id = record['id']?.toString() ?? '';
    list.removeWhere((r) => r['id']?.toString() == id);
    list.add(Map<String, dynamic>.from(record));
    _cache.replaceRecords(list);
    _writeRaw(_recordsKey, jsonEncode(list));
  }

  @override
  void deleteRecord(String id) {
    final list = loadRecords()..removeWhere((r) => r['id']?.toString() == id);
    _cache.replaceRecords(list);
    _writeRaw(_recordsKey, jsonEncode(list));
  }

  @override
  void replaceRecords(List<Map<String, dynamic>> records) {
    final copy = [for (final r in records) Map<String, dynamic>.from(r)];
    _cache.replaceRecords(copy);
    _writeRaw(_recordsKey, jsonEncode(copy));
  }

  @override
  Map<String, String> loadPrefs() {
    final raw = _readRaw(_prefsKey);
    if (raw == null || raw.isEmpty) return _cache.loadPrefs();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final out = {for (final e in decoded.entries) e.key: e.value.toString()};
        for (final e in out.entries) {
          _cache.setPref(e.key, e.value);
        }
        return out;
      }
    } catch (_) {}
    return _cache.loadPrefs();
  }

  @override
  void setPref(String key, String value) {
    final prefs = loadPrefs();
    prefs[key] = value;
    _cache.setPref(key, value);
    _writeRaw(_prefsKey, jsonEncode(prefs));
  }
}
