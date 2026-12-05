import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'caldav_adapter_contract.dart';

CalDavTransport createDefaultCalDavTransport() => _nativeCalDavTransport;

Future<CalDavHttpResponse> _nativeCalDavTransport(
  String method,
  Uri uri,
  Map<String, String> headers,
  String? body,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.openUrl(method, uri);
    headers.forEach(req.headers.set);
    if (body != null) {
      req.write(body);
    }
    final resp = await req.close().timeout(const Duration(seconds: 10));
    final text = await utf8.decodeStream(resp);
    return CalDavHttpResponse(statusCode: resp.statusCode, body: text);
  } on SocketException catch (e) {
    return CalDavHttpResponse(statusCode: 0, isOffline: true, error: e.message);
  } on TimeoutException {
    return const CalDavHttpResponse(statusCode: 0, isOffline: true, error: 'Connection timed out');
  } catch (e) {
    return CalDavHttpResponse(statusCode: 0, isOffline: true, error: e.toString());
  } finally {
    client.close(force: true);
  }
}
