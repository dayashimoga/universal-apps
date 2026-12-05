import 'dart:convert';
import 'chrono_repository.dart';

enum CalDavSyncStatus { idle, connecting, success, offline, error }

class CalDavConfig {
  const CalDavConfig({
    this.enabled = false,
    this.serverUrl = '',
    this.username = '',
  });

  final bool enabled;
  final String serverUrl;
  final String username;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'serverUrl': serverUrl,
        'username': username,
      };

  static CalDavConfig fromJsonStr(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const CalDavConfig();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CalDavConfig(
          enabled: decoded['enabled'] == true,
          serverUrl: decoded['serverUrl']?.toString() ?? '',
          username: decoded['username']?.toString() ?? '',
        );
      }
    } catch (_) {}
    return const CalDavConfig();
  }
}

class CalDavHttpResponse {
  const CalDavHttpResponse({
    required this.statusCode,
    this.body = '',
    this.isOffline = false,
    this.error,
  });

  final int statusCode;
  final String body;
  final bool isOffline;
  final String? error;
}

typedef CalDavTransport = Future<CalDavHttpResponse> Function(
  String method,
  Uri uri,
  Map<String, String> headers,
  String? body,
);

class CalDavSyncResult {
  const CalDavSyncResult({
    required this.status,
    required this.message,
    this.statusCode,
    this.importedCount = 0,
    this.exportedCount = 0,
  });

  final CalDavSyncStatus status;
  final String message;
  final int? statusCode;
  final int importedCount;
  final int exportedCount;
}

class CalDavSyncEngine {
  static Uri? validateEndpoint(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.trim().isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri;
  }

  static Future<CalDavSyncResult> sync({
    required CalDavConfig config,
    String password = '',
    required ChronoRepository repository,
    required CalDavTransport transport,
  }) async {
    if (!config.enabled) {
      return const CalDavSyncResult(
        status: CalDavSyncStatus.idle,
        message: 'CalDAV sync is opt-in and currently disabled.',
      );
    }

    final uri = validateEndpoint(config.serverUrl);
    if (uri == null) {
      return const CalDavSyncResult(
        status: CalDavSyncStatus.error,
        message: 'Enter a valid http:// or https:// CalDAV server URL.',
      );
    }

    final headers = <String, String>{
      'Depth': '0',
      'Accept': 'text/calendar, application/xml, text/xml',
      'Content-Type': 'application/xml; charset=utf-8',
    };
    if (config.username.isNotEmpty || password.isNotEmpty) {
      final token = base64Encode(utf8.encode('${config.username}:$password'));
      headers['Authorization'] = 'Basic $token';
    }

    const propfindBody =
        '<?xml version="1.0" encoding="utf-8"?>'
        '<D:propfind xmlns:D="DAV:"><D:prop><D:displayname/></D:prop></D:propfind>';

    final res = await transport('PROPFIND', uri, headers, propfindBody);
    if (res.isOffline) {
      return CalDavSyncResult(
        status: CalDavSyncStatus.offline,
        message: 'Offline or unreachable host (${uri.host}): ${res.error ?? 'connection failed'}',
      );
    }
    if (res.statusCode == 401 || res.statusCode == 403) {
      return CalDavSyncResult(
        status: CalDavSyncStatus.error,
        statusCode: res.statusCode,
        message: 'Authentication rejected (HTTP ${res.statusCode}). Verify username/app password.',
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return CalDavSyncResult(
        status: CalDavSyncStatus.error,
        statusCode: res.statusCode,
        message: 'CalDAV server error (HTTP ${res.statusCode}).',
      );
    }

    var imported = 0;
    if (res.body.contains('BEGIN:VCALENDAR')) {
      imported = repository.importFromIcs(res.body);
    }
    final exported = repository.allEntries.length;
    return CalDavSyncResult(
      status: CalDavSyncStatus.success,
      statusCode: res.statusCode,
      importedCount: imported,
      exportedCount: exported,
      message: 'Connected (HTTP ${res.statusCode}) · Imported $imported event(s), $exported local ready.',
    );
  }
}
