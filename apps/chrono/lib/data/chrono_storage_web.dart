import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import '../core/chrono_ffi.dart';
import 'chrono_storage_contract.dart';

@JS('window.indexedDB')
external _IdbFactory? get _indexedDb;

extension type _IdbFactory(JSObject _) implements JSObject {
  external _IdbOpenDbRequest open(JSString name, int version);
}

extension type _IdbRequest(JSObject _) implements JSObject {
  external JSAny? get result;
  external JSObject? get error;
  external set onsuccess(JSFunction? handler);
  external set onerror(JSFunction? handler);
}

extension type _IdbOpenDbRequest(JSObject _) implements _IdbRequest {
  external set onupgradeneeded(JSFunction? handler);
}

extension type _IdbDatabase(JSObject _) implements JSObject {
  external _IdbObjectStoreNames get objectStoreNames;
  external _IdbObjectStore createObjectStore(JSString name, _IdbStoreOptions options);
  external _IdbTransaction transaction(JSArray<JSString> storeNames, JSString mode);
}

extension type _IdbObjectStoreNames(JSObject _) implements JSObject {
  external bool contains(JSString name);
}

extension type _IdbStoreOptions._(JSObject _) implements JSObject {
  external factory _IdbStoreOptions({JSString keyPath});
}

extension type _IdbTransaction(JSObject _) implements JSObject {
  external _IdbObjectStore objectStore(JSString name);
  external set oncomplete(JSFunction? handler);
  external set onerror(JSFunction? handler);
}

extension type _IdbObjectStore(JSObject _) implements JSObject {
  external _IdbRequest put(JSAny value);
  external _IdbRequest delete(JSString key);
  external _IdbRequest clear();
  external _IdbRequest getAll();
  external _IdbRequest get(JSString key);
}

extension type _KvEntry._(JSObject _) implements JSObject {
  external factory _KvEntry({JSString key, JSString value});
}

ChronoStorageBackend createDefaultChronoStorage({
  ChronoNativeBridge? bridge,
  String? dbPath,
}) =>
    WebChronoStorage();

/// Asynchronous IndexedDB (`chrono_db` v1) backend replacing `window.localStorage`,
/// with object stores `events`, `preferences`, and `sync_meta` supporting >50 MB `.ics` imports.
class WebChronoStorage implements ChronoStorageBackend {
  static const String dbName = 'chrono_db';
  static const int dbVersion = 1;
  static const String eventsStore = 'events';
  static const String prefsStore = 'preferences';
  static const String syncMetaStore = 'sync_meta';

  final InMemoryChronoStorage _cache = InMemoryChronoStorage();
  _IdbDatabase? _db;
  Future<void>? _initFuture;

  WebChronoStorage() {
    unawaited(initAsync());
  }

  @override
  bool get isPersistent => _indexedDb != null;

  @override
  String get backendLabel => 'web-indexeddb';

  Future<void> initAsync() {
    return _initFuture ??= _openAndHydrate();
  }

  Future<_IdbDatabase?> _openDb() async {
    if (_db != null) return _db;
    final factory = _indexedDb;
    if (factory == null) return null;
    final completer = Completer<_IdbDatabase?>();
    final req = factory.open(dbName.toJS, dbVersion);

    req.onupgradeneeded = ((JSAny? evt) {
      final db = req.result as _IdbDatabase?;
      if (db == null) return;
      final names = db.objectStoreNames;
      if (!names.contains(eventsStore.toJS)) {
        db.createObjectStore(eventsStore.toJS, _IdbStoreOptions(keyPath: 'id'.toJS));
      }
      if (!names.contains(prefsStore.toJS)) {
        db.createObjectStore(prefsStore.toJS, _IdbStoreOptions(keyPath: 'key'.toJS));
      }
      if (!names.contains(syncMetaStore.toJS)) {
        db.createObjectStore(syncMetaStore.toJS, _IdbStoreOptions(keyPath: 'key'.toJS));
      }
    }).toJS;

    req.onsuccess = ((JSAny? evt) {
      _db = req.result as _IdbDatabase?;
      if (!completer.isCompleted) completer.complete(_db);
    }).toJS;

    req.onerror = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS;

    return completer.future;
  }

  Future<void> _openAndHydrate() async {
    final db = await _openDb();
    if (db == null) return;
    final records = await _readAllEvents(db);
    if (records.isNotEmpty) {
      _cache.replaceRecords(records);
    }
    final prefs = await _readAllKv(db, prefsStore);
    for (final entry in prefs.entries) {
      _cache.setPref(entry.key, entry.value);
    }
  }

  Future<List<Map<String, dynamic>>> _readAllEvents(_IdbDatabase db) {
    final completer = Completer<List<Map<String, dynamic>>>();
    final tx = db.transaction([eventsStore.toJS].toJS, 'readonly'.toJS);
    final req = tx.objectStore(eventsStore.toJS).getAll();
    req.onsuccess = ((JSAny? evt) {
      final out = <Map<String, dynamic>>[];
      final dartVal = req.result?.dartify();
      if (dartVal is List) {
        for (final item in dartVal) {
          if (item is Map) {
            final payload = item['payload'];
            if (payload is String && payload.isNotEmpty) {
              try {
                final decoded = jsonDecode(payload);
                if (decoded is Map<String, dynamic>) {
                  out.add(decoded);
                  continue;
                }
              } catch (_) {}
            }
            out.add(Map<String, dynamic>.from(item));
          }
        }
      }
      if (!completer.isCompleted) completer.complete(out);
    }).toJS;
    req.onerror = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete(const []);
    }).toJS;
    return completer.future;
  }

  Future<Map<String, String>> _readAllKv(_IdbDatabase db, String storeName) {
    final completer = Completer<Map<String, String>>();
    final tx = db.transaction([storeName.toJS].toJS, 'readonly'.toJS);
    final req = tx.objectStore(storeName.toJS).getAll();
    req.onsuccess = ((JSAny? evt) {
      final out = <String, String>{};
      final dartVal = req.result?.dartify();
      if (dartVal is List) {
        for (final item in dartVal) {
          if (item is Map && item['key'] != null && item['value'] != null) {
            out[item['key'].toString()] = item['value'].toString();
          }
        }
      }
      if (!completer.isCompleted) completer.complete(out);
    }).toJS;
    req.onerror = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete(const {});
    }).toJS;
    return completer.future;
  }

  Future<void> _putEventRecord(Map<String, dynamic> record) async {
    final db = await _openDb();
    if (db == null) return;
    final id = record['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final completer = Completer<void>();
    final tx = db.transaction([eventsStore.toJS].toJS, 'readwrite'.toJS);
    final entry = {'id': id, 'payload': jsonEncode(record)}.jsify();
    if (entry != null) {
      tx.objectStore(eventsStore.toJS).put(entry);
    }
    tx.oncomplete = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    tx.onerror = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    return completer.future;
  }

  Future<void> _deleteEventRecord(String id) async {
    final db = await _openDb();
    if (db == null) return;
    final completer = Completer<void>();
    final tx = db.transaction([eventsStore.toJS].toJS, 'readwrite'.toJS);
    tx.objectStore(eventsStore.toJS).delete(id.toJS);
    tx.oncomplete = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    tx.onerror = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    return completer.future;
  }

  Future<void> replaceRecordsAsync(
    List<Map<String, dynamic>> records, {
    int batchSize = 500,
  }) async {
    final copy = [for (final r in records) Map<String, dynamic>.from(r)];
    _cache.replaceRecords(copy);
    final db = await _openDb();
    if (db == null) return;

    final clearCompleter = Completer<void>();
    final clearTx = db.transaction([eventsStore.toJS].toJS, 'readwrite'.toJS);
    clearTx.objectStore(eventsStore.toJS).clear();
    clearTx.oncomplete = ((JSAny? evt) {
      if (!clearCompleter.isCompleted) clearCompleter.complete();
    }).toJS;
    clearTx.onerror = ((JSAny? evt) {
      if (!clearCompleter.isCompleted) clearCompleter.complete();
    }).toJS;
    await clearCompleter.future;

    // Chunked transactions keep >50 MB `.ics` imports responsive without hitting quota ceilings.
    for (var i = 0; i < copy.length; i += batchSize) {
      final end = (i + batchSize < copy.length) ? i + batchSize : copy.length;
      final batchCompleter = Completer<void>();
      final tx = db.transaction([eventsStore.toJS].toJS, 'readwrite'.toJS);
      final store = tx.objectStore(eventsStore.toJS);
      for (var j = i; j < end; j++) {
        final rec = copy[j];
        final id = rec['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final entry = {'id': id, 'payload': jsonEncode(rec)}.jsify();
        if (entry != null) {
          store.put(entry);
        }
      }
      tx.oncomplete = ((JSAny? evt) {
        if (!batchCompleter.isCompleted) batchCompleter.complete();
      }).toJS;
      tx.onerror = ((JSAny? evt) {
        if (!batchCompleter.isCompleted) batchCompleter.complete();
      }).toJS;
      await batchCompleter.future;
    }
    await setSyncMetaAsync('last_replace_count', copy.length.toString());
  }

  Future<void> _putKv(String storeName, String key, String value) async {
    final db = await _openDb();
    if (db == null) return;
    final completer = Completer<void>();
    final tx = db.transaction([storeName.toJS].toJS, 'readwrite'.toJS);
    tx.objectStore(storeName.toJS).put(_KvEntry(key: key.toJS, value: value.toJS));
    tx.oncomplete = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    tx.onerror = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    return completer.future;
  }

  Future<void> setSyncMetaAsync(String key, String value) =>
      _putKv(syncMetaStore, key, value);

  Future<String?> getSyncMetaAsync(String key) async {
    final db = await _openDb();
    if (db == null) return null;
    final completer = Completer<String?>();
    final tx = db.transaction([syncMetaStore.toJS].toJS, 'readonly'.toJS);
    final req = tx.objectStore(syncMetaStore.toJS).get(key.toJS);
    req.onsuccess = ((JSAny? evt) {
      final val = req.result?.dartify();
      if (val is Map && val['value'] != null) {
        completer.complete(val['value'].toString());
      } else {
        completer.complete(null);
      }
    }).toJS;
    req.onerror = ((JSAny? evt) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS;
    return completer.future;
  }

  @override
  List<Map<String, dynamic>> loadRecords() => _cache.loadRecords();

  @override
  void upsertRecord(Map<String, dynamic> record) {
    _cache.upsertRecord(record);
    unawaited(_putEventRecord(record));
  }

  @override
  void deleteRecord(String id) {
    _cache.deleteRecord(id);
    unawaited(_deleteEventRecord(id));
  }

  @override
  void replaceRecords(List<Map<String, dynamic>> records) {
    unawaited(replaceRecordsAsync(records));
  }

  @override
  Map<String, String> loadPrefs() => _cache.loadPrefs();

  @override
  void setPref(String key, String value) {
    _cache.setPref(key, value);
    unawaited(_putKv(prefsStore, key, value));
  }
}
