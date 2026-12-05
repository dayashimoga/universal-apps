import '../core/chrono_ffi.dart';
import 'chrono_storage_contract.dart';

ChronoStorageBackend createDefaultChronoStorage({
  ChronoNativeBridge? bridge,
  String? dbPath,
}) =>
    InMemoryChronoStorage();
