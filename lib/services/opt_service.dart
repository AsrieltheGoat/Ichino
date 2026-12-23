import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'opt_unpacker.dart';

typedef OptProgressCallback = void Function(
  String phase,
  int current,
  int? total,
);

class OptOperationResult {
  const OptOperationResult({
    required this.savedFile,
    required this.outputPath,
    required this.header,
    required this.fileCount,
    required this.directoryCount,
    required this.totalBytes,
    required this.downloadedBytes,
  });

  final File savedFile;
  final String outputPath;
  final OptHeader header;
  final int fileCount;
  final int directoryCount;
  final int totalBytes;
  final int downloadedBytes;
}

class OptService {
  OptService({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;

  static String _cleanBaseName(String raw) {
    var name = raw.trim();
    if (name.isEmpty) return 'download';
    final index = name.lastIndexOf('.');
    if (index > 0) name = name.substring(0, index);
    name = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_').trim();
    if (name.isEmpty) name = 'download';
    return name;
  }

  Future<Directory> workspaceDir() async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(
      '${documents.path}${Platform.pathSeparator}ichino_opt',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<OptOperationResult> downloadAndUnpack(
    String url, {
    OptProgressCallback? onProgress,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const OptFormatException('Enter a valid HTTP or HTTPS download URL for the OPT file');
    }
    final workspace = await workspaceDir();
    final rawSegment = uri.pathSegments.isNotEmpty
        ? uri.pathSegments.last
        : 'download.opt';
    final rawName = rawSegment.isEmpty ? 'download.opt' : rawSegment;
    final fileName = rawName.toLowerCase().endsWith('.opt')
        ? rawName
        : '$rawName.opt';
    final savedFile = File(
      '${workspace.path}${Platform.pathSeparator}$fileName',
    );
    final request = http.Request('GET', uri);
    request.headers['Accept'] = '*/*';
    late final http.StreamedResponse response;
    try {
      response = await _http.send(request).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const OptFormatException('OPT download connection timed out');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OptFormatException('OPT download: HTTP ${response.statusCode}');
    }
    final total = response.contentLength;
    final sink = savedFile.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 120),
      )) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call('Downloading OPT', received, total);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
    final outputDir = Directory(
      '${workspace.path}${Platform.pathSeparator}${_cleanBaseName(fileName)}',
    );
    final unpacked = await OptUnpacker.unpack(
      savedFile,
      outputDir,
      onProgress: (bytes) {
        onProgress?.call('Extracting OPT', bytes, null);
      },
    );
    return OptOperationResult(
      savedFile: savedFile,
      outputPath: unpacked.outputPath,
      header: unpacked.header,
      fileCount: unpacked.fileCount,
      directoryCount: unpacked.directoryCount,
      totalBytes: unpacked.totalBytes,
      downloadedBytes: received,
    );
  }

  Future<OptOperationResult> unpackLocal(
    File input, {
    OptProgressCallback? onProgress,
  }) async {
    if (!await input.exists()) {
      throw const OptFormatException('The selected OPT file does not exist');
    }
    final parent = input.parent;
    final baseName = _cleanBaseName(input.uri.pathSegments.last);
    final outputDir = Directory(
      '${parent.path}${Platform.pathSeparator}$baseName',
    );
    final unpacked = await OptUnpacker.unpack(
      input,
      outputDir,
      onProgress: (bytes) => onProgress?.call('Extracting OPT', bytes, null),
    );
    final length = await input.length();
    return OptOperationResult(
      savedFile: input,
      outputPath: unpacked.outputPath,
      header: unpacked.header,
      fileCount: unpacked.fileCount,
      directoryCount: unpacked.directoryCount,
      totalBytes: unpacked.totalBytes,
      downloadedBytes: length,
    );
  }
}
