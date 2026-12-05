import 'dart:js_interop';
import 'caldav_adapter_contract.dart';

@JS('fetch')
external JSPromise<_JsResponse> _jsFetch(JSString url, JSObject init);

extension type _JsResponse(JSObject _) implements JSObject {
  external int get status;
  external JSPromise<JSString> text();
}

CalDavTransport createDefaultCalDavTransport() => _webCalDavTransport;

Future<CalDavHttpResponse> _webCalDavTransport(
  String method,
  Uri uri,
  Map<String, String> headers,
  String? body,
) async {
  try {
    final initMap = <String, Object?>{
      'method': method,
      'headers': headers,
      'body': ?body,
    };
    final resp = await _jsFetch(uri.toString().toJS, initMap.jsify()! as JSObject).toDart;
    final text = (await resp.text().toDart).toDart;
    return CalDavHttpResponse(statusCode: resp.status, body: text);
  } catch (e) {
    return CalDavHttpResponse(statusCode: 0, isOffline: true, error: e.toString());
  }
}
