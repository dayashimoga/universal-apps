import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

@JS('URL.createObjectURL')
external JSString _createObjectUrl(JSAny blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(JSString url);

@JS('Blob')
extension type _JsBlob._(JSObject _) implements JSObject {
  external factory _JsBlob(JSArray<JSString> parts, JSObject options);
}

@JS('document.createElement')
external _JsElement _createElement(JSString tag);

extension type _JsElement(JSObject _) implements JSObject {
  external set href(JSString val);
  external set download(JSString val);
  external set type(JSString val);
  external set accept(JSString val);
  external JSAny? get files;
  external void click();
  external void addEventListener(JSString event, JSFunction listener);
}

extension type _JsFileList(JSObject _) implements JSObject {
  external int get length;
  external _JsFile? item(int index);
}

extension type _JsFile(JSObject _) implements JSObject {
  external JSString get name;
  external JSPromise<JSString> text();
}

class ChronoFileResult {
  const ChronoFileResult({required this.ok, required this.message, this.path, this.content});

  final bool ok;
  final String message;
  final String? path;
  final String? content;
}

class ChronoFileService {
  static Future<ChronoFileResult> exportTextFile({
    required String filename,
    required String content,
    String mimeType = 'text/plain',
    String? directoryOverride,
  }) async {
    try {
      final safeName = filename.replaceAll(RegExp(r'[^\w.\-]'), '_');
      final blob = _JsBlob([content.toJS].toJS, {'type': mimeType}.jsify()! as JSObject);
      final url = _createObjectUrl(blob);
      final anchor = _createElement('a'.toJS)
        ..href = url
        ..download = safeName.toJS;
      anchor.click();
      _revokeObjectUrl(url);
      return ChronoFileResult(
        ok: true,
        path: safeName,
        message: 'Triggered browser download for $safeName (${utf8.encode(content).length} bytes).',
      );
    } catch (e) {
      return ChronoFileResult(ok: false, message: 'Web export failed: $e');
    }
  }

  static Future<ChronoFileResult> importTextFile({
    String accept = '.ics,.json,.csv',
    String? filePath,
  }) async {
    try {
      final completer = Completer<ChronoFileResult>();
      final input = _createElement('input'.toJS)
        ..type = 'file'.toJS
        ..accept = accept.toJS;
      input.addEventListener(
        'change'.toJS,
        ((JSObject _) {
          final filesObj = input.files;
          if (filesObj == null) {
            if (!completer.isCompleted) {
              completer.complete(const ChronoFileResult(ok: false, message: 'No file selected.'));
            }
            return;
          }
          final fileList = filesObj as _JsFileList;
          final file = fileList.length > 0 ? fileList.item(0) : null;
          if (file == null) {
            if (!completer.isCompleted) {
              completer.complete(const ChronoFileResult(ok: false, message: 'No file selected.'));
            }
            return;
          }
          file.text().toDart.then((jsContent) {
            if (!completer.isCompleted) {
              completer.complete(ChronoFileResult(
                ok: true,
                path: file.name.toDart,
                content: jsContent.toDart,
                message: 'Loaded ${file.name.toDart}',
              ));
            }
          }).catchError((Object err) {
            if (!completer.isCompleted) {
              completer.complete(ChronoFileResult(ok: false, message: 'Read failed: $err'));
            }
          });
        }).toJS,
      );
      input.click();
      return completer.future.timeout(
        const Duration(seconds: 60),
        onTimeout: () => const ChronoFileResult(ok: false, message: 'File picker cancelled or timed out.'),
      );
    } catch (e) {
      return ChronoFileResult(ok: false, message: 'Web import failed: $e');
    }
  }
}
