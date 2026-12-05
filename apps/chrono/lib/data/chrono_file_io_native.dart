import 'dart:io';

class ChronoFileResult {
  const ChronoFileResult({required this.ok, required this.message, this.path, this.content});

  final bool ok;
  final String message;
  final String? path;
  final String? content;
}

class ChronoFileService {
  static String defaultExportDirectory() {
    final sep = Platform.pathSeparator;
    final env = Platform.environment;
    if (Platform.isWindows) {
      final base = env['USERPROFILE'] ?? Directory.systemTemp.path;
      return '$base${sep}Documents${sep}ChronoExports';
    }
    final home = env['HOME'] ?? Directory.systemTemp.path;
    return '$home${sep}ChronoExports';
  }

  static Future<ChronoFileResult> exportTextFile({
    required String filename,
    required String content,
    String mimeType = 'text/plain',
    String? directoryOverride,
  }) async {
    try {
      final dir = Directory(directoryOverride ?? defaultExportDirectory());
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final safeName = filename.replaceAll(RegExp(r'[^\w.\-]'), '_');
      final file = File('${dir.path}${Platform.pathSeparator}$safeName');
      await file.writeAsString(content);
      return ChronoFileResult(
        ok: true,
        path: file.path,
        message: 'Saved $safeName to ${file.path}',
      );
    } catch (e) {
      return ChronoFileResult(ok: false, message: 'Export failed: $e');
    }
  }

  static Future<ChronoFileResult> importTextFile({
    String accept = '.ics,.json,.csv',
    String? filePath,
  }) async {
    final target = filePath?.trim() ?? '';
    if (target.isEmpty) {
      return const ChronoFileResult(ok: false, message: 'Provide a file path to import.');
    }
    try {
      final f = File(target);
      if (!f.existsSync()) {
        return ChronoFileResult(ok: false, message: 'File not found: $target');
      }
      final content = await f.readAsString();
      return ChronoFileResult(
        ok: true,
        path: f.path,
        content: content,
        message: 'Loaded ${content.length} bytes from ${f.path}',
      );
    } catch (e) {
      return ChronoFileResult(ok: false, message: 'Import failed: $e');
    }
  }
}
