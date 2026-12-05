import 'dart:convert';
import 'dart:io';
import '../core/chrono_ffi.dart';
import '../core/date_math.dart';
import 'chrono_storage_contract.dart';

ChronoStorageBackend createDefaultChronoStorage({
  ChronoNativeBridge? bridge,
  String? dbPath,
}) {
  if (dbPath == null && Platform.environment.containsKey('FLUTTER_TEST')) {
    return InMemoryChronoStorage();
  }
  final resolved = dbPath ?? _defaultDbPath();
  return IoChronoStorage(dbPath: resolved, bridge: bridge ?? ChronoNativeBridge());
}

String _defaultDbPath() {
  final sep = Platform.pathSeparator;
  final env = Platform.environment;
  if (Platform.isWindows) {
    final base = env['LOCALAPPDATA'] ?? env['APPDATA'] ?? Directory.systemTemp.path;
    return '$base${sep}Chrono${sep}chrono_store.db';
  }
  if (Platform.isMacOS) {
    final home = env['HOME'] ?? Directory.systemTemp.path;
    return '$home${sep}Library${sep}Application Support${sep}Chrono${sep}chrono_store.db';
  }
  final xdg = env['XDG_DATA_HOME'];
  final home = env['HOME'] ?? Directory.systemTemp.path;
  final base = (xdg != null && xdg.isNotEmpty) ? xdg : '$home$sep.local${sep}share';
  return '$base${sep}chrono${sep}chrono_store.db';
}

class IoChronoStorage implements ChronoStorageBackend {
  IoChronoStorage({required this.dbPath, ChronoNativeBridge? bridge})
      : bridge = bridge ?? ChronoNativeBridge();

  final String dbPath;
  final ChronoNativeBridge bridge;

  File get _fallbackFile => File('$dbPath.json');

  @override
  bool get isPersistent => true;

  @override
  String get backendLabel => bridge.isNativeLoaded ? 'sqlite-ffi' : 'json-file';

  Map<String, dynamic> _readFallbackDoc() {
    if (!_fallbackFile.existsSync()) {
      return {'records': <dynamic>[], 'prefs': <String, dynamic>{}};
    }
    try {
      final decoded = jsonDecode(_fallbackFile.readAsStringSync());
      if (decoded is Map<String, dynamic>) {
        return {
          'records': (decoded['records'] is List) ? decoded['records'] : <dynamic>[],
          'prefs': (decoded['prefs'] is Map<String, dynamic>)
              ? decoded['prefs']
              : <String, dynamic>{},
        };
      }
    } catch (_) {}
    return {'records': <dynamic>[], 'prefs': <String, dynamic>{}};
  }

  void _writeFallbackDoc(Map<String, dynamic> doc) {
    final parent = _fallbackFile.parent;
    if (!parent.existsSync()) {
      parent.createSync(recursive: true);
    }
    final tmp = File('${_fallbackFile.path}.tmp');
    tmp.writeAsStringSync(jsonEncode(doc));
    if (_fallbackFile.existsSync()) {
      _fallbackFile.deleteSync();
    }
    tmp.renameSync(_fallbackFile.path);
  }

  static Map<String, int>? _isoToCivilObj(String? iso) {
    if (iso == null) return null;
    final parsed = CivilDate.tryParseIso(iso);
    if (parsed == null) return null;
    return {'year': parsed.year, 'month': parsed.month, 'day': parsed.day};
  }

  static String? _civilObjToIso(dynamic raw) {
    if (raw is String) return CivilDate.tryParseIso(raw)?.toIso();
    if (raw is Map<String, dynamic>) {
      final y = (raw['year'] as num?)?.toInt();
      final m = (raw['month'] as num?)?.toInt();
      final d = (raw['day'] as num?)?.toInt();
      if (y != null && m != null && d != null) {
        return CivilDate(y, m, d).toIso();
      }
    }
    return null;
  }

  static Map<String, dynamic> _entryToRustRecord(Map<String, dynamic> entry) {
    final exList = <Map<String, int>>[];
    if (entry['exdates'] is List) {
      for (final d in entry['exdates'] as List) {
        final obj = _isoToCivilObj(d?.toString());
        if (obj != null) exList.add(obj);
      }
    }
    final rList = <Map<String, int>>[];
    if (entry['rdates'] is List) {
      for (final d in entry['rdates'] as List) {
        final obj = _isoToCivilObj(d?.toString());
        if (obj != null) rList.add(obj);
      }
    }
    return {
      'id': entry['id']?.toString() ?? 'entry',
      'title': entry['title']?.toString() ?? 'Untitled',
      'kind': entry['kind']?.toString() ?? 'event',
      'start_date': _isoToCivilObj(entry['date']?.toString()) ?? {'year': 2026, 'month': 12, 'day': 4},
      'end_date': _isoToCivilObj(entry['endDate']?.toString()),
      'tzid': null,
      'hour': (entry['hour'] as num?)?.toInt() ?? 9,
      'rrule': entry['rrule'],
      'exdates': exList,
      'rdates': rList,
      'completed': entry['completed'] == true,
      'notes': entry['notes']?.toString() ?? '',
      'meta': {
        'minute': (entry['minute'] as num?)?.toInt() ?? 0,
        'endHour': (entry['endHour'] as num?)?.toInt() ?? 10,
        'endMinute': (entry['endMinute'] as num?)?.toInt() ?? 0,
        'allDay': entry['allDay'] == true,
        'category': entry['category']?.toString() ?? 'work',
        'location': entry['location']?.toString() ?? '',
        'reminderMinutes': entry['reminderMinutes'],
      },
    };
  }

  static Map<String, dynamic> _rustRecordToEntry(Map<String, dynamic> rec) {
    final exdates = <String>[];
    if (rec['exdates'] is List) {
      for (final item in rec['exdates'] as List) {
        final iso = _civilObjToIso(item);
        if (iso != null) exdates.add(iso);
      }
    }
    final rdates = <String>[];
    if (rec['rdates'] is List) {
      for (final item in rec['rdates'] as List) {
        final iso = _civilObjToIso(item);
        if (iso != null) rdates.add(iso);
      }
    }
    final meta = rec['meta'] is Map<String, dynamic>
        ? rec['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return {
      'id': rec['id']?.toString() ?? 'entry',
      'title': rec['title']?.toString() ?? 'Untitled',
      'date': _civilObjToIso(rec['start_date']) ?? '2026-12-04',
      'endDate': _civilObjToIso(rec['end_date']),
      'kind': rec['kind']?.toString() ?? 'event',
      'hour': (rec['hour'] as num?)?.toInt() ?? 9,
      'minute': (meta['minute'] as num?)?.toInt() ?? 0,
      'endHour': (meta['endHour'] as num?)?.toInt() ?? 10,
      'endMinute': (meta['endMinute'] as num?)?.toInt() ?? 0,
      'allDay': meta['allDay'] == true,
      'category': meta['category']?.toString() ?? 'work',
      'location': meta['location']?.toString() ?? '',
      'reminderMinutes': meta['reminderMinutes'],
      'rrule': rec['rrule']?.toString(),
      'exdates': exdates,
      'rdates': rdates,
      'completed': rec['completed'] == true,
      'notes': rec['notes']?.toString() ?? '',
    };
  }

  @override
  List<Map<String, dynamic>> loadRecords() {
    if (bridge.isNativeLoaded) {
      final res = bridge.dispatchOp('store_list', {'db_path': dbPath});
      final recs = res?['records'];
      if (recs is List) {
        return [
          for (final item in recs)
            if (item is Map<String, dynamic>) _rustRecordToEntry(item),
        ];
      }
    }
    final doc = _readFallbackDoc();
    final raw = doc['records'] as List;
    return [
      for (final item in raw)
        if (item is Map<String, dynamic>) Map<String, dynamic>.from(item),
    ];
  }

  @override
  void upsertRecord(Map<String, dynamic> record) {
    if (bridge.isNativeLoaded) {
      final res = bridge.dispatchOp('store_upsert', {
        'db_path': dbPath,
        'record': _entryToRustRecord(record),
      });
      if (res != null) return;
    }
    final doc = _readFallbackDoc();
    final list = (doc['records'] as List).whereType<Map<String, dynamic>>().toList();
    final id = record['id']?.toString() ?? '';
    list.removeWhere((r) => r['id']?.toString() == id);
    list.add(Map<String, dynamic>.from(record));
    doc['records'] = list;
    _writeFallbackDoc(doc);
  }

  @override
  void deleteRecord(String id) {
    if (bridge.isNativeLoaded) {
      final res = bridge.dispatchOp('store_delete', {'db_path': dbPath, 'id': id});
      if (res != null) return;
    }
    final doc = _readFallbackDoc();
    final list = (doc['records'] as List).whereType<Map<String, dynamic>>().toList();
    list.removeWhere((r) => r['id']?.toString() == id);
    doc['records'] = list;
    _writeFallbackDoc(doc);
  }

  @override
  void replaceRecords(List<Map<String, dynamic>> records) {
    if (bridge.isNativeLoaded) {
      final res = bridge.dispatchOp('store_replace', {
        'db_path': dbPath,
        'records': [for (final r in records) _entryToRustRecord(r)],
      });
      if (res != null) return;
    }
    final doc = _readFallbackDoc();
    doc['records'] = [for (final r in records) Map<String, dynamic>.from(r)];
    _writeFallbackDoc(doc);
  }

  @override
  Map<String, String> loadPrefs() {
    if (bridge.isNativeLoaded) {
      final res = bridge.dispatchOp('pref_list', {'db_path': dbPath});
      final raw = res?['prefs'];
      if (raw is Map<String, dynamic>) {
        return {for (final e in raw.entries) e.key: e.value.toString()};
      }
    }
    final doc = _readFallbackDoc();
    final raw = doc['prefs'] as Map<String, dynamic>;
    return {for (final e in raw.entries) e.key: e.value.toString()};
  }

  @override
  void setPref(String key, String value) {
    if (bridge.isNativeLoaded) {
      final res = bridge.dispatchOp('pref_set', {
        'db_path': dbPath,
        'key': key,
        'value': value,
      });
      if (res != null) return;
    }
    final doc = _readFallbackDoc();
    final prefs = Map<String, dynamic>.from(doc['prefs'] as Map<String, dynamic>);
    prefs[key] = value;
    doc['prefs'] = prefs;
    _writeFallbackDoc(doc);
  }
}
