abstract interface class ChronoStorageBackend {
  bool get isPersistent;
  String get backendLabel;
  List<Map<String, dynamic>> loadRecords();
  void upsertRecord(Map<String, dynamic> record);
  void deleteRecord(String id);
  void replaceRecords(List<Map<String, dynamic>> records);
  Map<String, String> loadPrefs();
  void setPref(String key, String value);
}

class InMemoryChronoStorage implements ChronoStorageBackend {
  final Map<String, Map<String, dynamic>> _records = {};
  final Map<String, String> _prefs = {};

  @override
  bool get isPersistent => false;

  @override
  String get backendLabel => 'memory';

  @override
  List<Map<String, dynamic>> loadRecords() =>
      _records.values.map((e) => Map<String, dynamic>.from(e)).toList();

  @override
  void upsertRecord(Map<String, dynamic> record) {
    final id = record['id']?.toString() ?? '';
    if (id.isNotEmpty) {
      _records[id] = Map<String, dynamic>.from(record);
    }
  }

  @override
  void deleteRecord(String id) => _records.remove(id);

  @override
  void replaceRecords(List<Map<String, dynamic>> records) {
    _records.clear();
    for (final rec in records) {
      upsertRecord(rec);
    }
  }

  @override
  Map<String, String> loadPrefs() => Map<String, String>.from(_prefs);

  @override
  void setPref(String key, String value) => _prefs[key] = value;
}
