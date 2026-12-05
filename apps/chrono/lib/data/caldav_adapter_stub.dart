import 'caldav_adapter_contract.dart';

CalDavTransport createDefaultCalDavTransport() => (
      String method,
      Uri uri,
      Map<String, String> headers,
      String? body,
    ) async =>
        const CalDavHttpResponse(
          statusCode: 0,
          isOffline: true,
          error: 'Network transport unavailable on this target.',
        );
