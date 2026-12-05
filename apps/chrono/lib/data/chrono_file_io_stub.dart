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
    return const ChronoFileResult(ok: false, message: 'File export unsupported on this target.');
  }

  static Future<ChronoFileResult> importTextFile({
    String accept = '.ics,.json,.csv',
    String? filePath,
  }) async {
    return const ChronoFileResult(ok: false, message: 'File import unsupported on this target.');
  }
}
