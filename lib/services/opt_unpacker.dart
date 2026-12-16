import 'dart:io';
import 'dart:typed_data';

import 'ichino_cipher.dart';

class OptFormatException implements Exception {
  const OptFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OptHeader {
  const OptHeader({
    required this.containerType,
    required this.sequenceNumber,
    required this.useCustomIv,
    required this.gameId,
    required this.optionCode,
    required this.blockCount,
    required this.blockSize,
    required this.headerBlockCount,
    required this.dataStart,
    required this.plaintextSize,
    required this.builtAt,
  });

  final int containerType;
  final int sequenceNumber;
  final bool useCustomIv;
  final String gameId;
  final String optionCode;
  final int blockCount;
  final int blockSize;
  final int headerBlockCount;
  final int dataStart;
  final int plaintextSize;
  final String builtAt;

  String get outputLabel => optionCode.isEmpty ? gameId : optionCode;

  @override
  String toString() =>
      'OptHeader(game=$gameId, option=$optionCode, seq=$sequenceNumber, pages=${plaintextSize ~/ 4096})';
}

class OptUnpackResult {
  const OptUnpackResult({
    required this.header,
    required this.outputPath,
    required this.fileCount,
    required this.directoryCount,
    required this.totalBytes,
  });

  final OptHeader header;
  final String outputPath;
  final int fileCount;
  final int directoryCount;
  final int totalBytes;
}

class OptSecrets {
  static const List<int> bootIdKey = <int>[
    0x09,
    0xca,
    0x5e,
    0xfd,
    0x30,
    0xc9,
    0xaa,
    0xef,
    0x38,
    0x04,
    0xd0,
    0xa7,
    0xe3,
    0xfa,
    0x71,
    0x20,
  ];

  static const List<int> bootIdIv = <int>[
    0xb1,
    0x55,
    0xc2,
    0x2c,
    0x2e,
    0x7f,
    0x04,
    0x91,
    0xfa,
    0x7f,
    0x0f,
    0xdc,
    0x21,
    0x7a,
    0xff,
    0x90,
  ];

  static const List<int> optionKey = <int>[
    0x5c,
    0x84,
    0xa9,
    0xe7,
    0x26,
    0xea,
    0xa5,
    0xdd,
    0x35,
    0x1f,
    0x2b,
    0x07,
    0x50,
    0xc2,
    0x36,
    0x97,
  ];

  static const List<int> optionIv = <int>[
    0xc0,
    0x63,
    0xbf,
    0x6f,
    0x56,
    0x2d,
    0x08,
    0x4d,
    0x79,
    0x63,
    0xc9,
    0x87,
    0xf5,
    0x28,
    0x17,
    0x61,
  ];

  static const List<int> exfatHeader = <int>[
    0xeb,
    0x76,
    0x90,
    0x45,
    0x58,
    0x46,
    0x41,
    0x54,
    0x20,
    0x20,
    0x20,
    0x20,
    0x00,
    0x00,
    0x00,
    0x00,
  ];
}

int _le16(Uint8List data, int offset) => data[offset] | (data[offset + 1] << 8);

int _le32(Uint8List data, int offset) =>
    data[offset] |
    (data[offset + 1] << 8) |
    (data[offset + 2] << 16) |
    (data[offset + 3] << 24);

int _le64(Uint8List data, int offset) {
  var value = 0;
  for (var index = 7; index >= 0; index--) {
    value = (value << 8) | data[offset + index];
  }
  return value;
}

String _ascii(Uint8List bytes) {
  final builder = StringBuffer();
  for (final byte in bytes) {
    if (byte >= 0x20 && byte <= 0x7e) {
      builder.writeCharCode(byte);
    }
  }
  return builder.toString().trim();
}

Uint8List _pageIv(List<int> fileIv, int pageOffset) {
  final iv = Uint8List(16);
  for (var index = 0; index < 16; index++) {
    iv[index] =
        (fileIv[index] ^ ((pageOffset >> (8 * (index % 8))) & 0xff)) & 0xff;
  }
  return iv;
}

String _safeName(String input) {
  var name = input.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_').trim();
  while (name.endsWith('.') || name.endsWith(' ')) {
    name = name.substring(0, name.length - 1);
  }
  if (name.isEmpty || name == '.' || name == '..') name = 'unnamed';
  if (RegExp(
    r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$',
    caseSensitive: false,
  ).hasMatch(name)) {
    name = '_$name';
  }
  if (name.length > 180) name = name.substring(0, 180);
  return name;
}

class _FscryptReader {
  _FscryptReader._(this._raf, this.header, this._fileIv, this._cipherEnd);

  static const int pageSize = 4096;

  final RandomAccessFile _raf;
  final OptHeader header;
  final Uint8List _fileIv;
  final int _cipherEnd;
  final Map<int, Uint8List> _cache = <int, Uint8List>{};

  static Future<_FscryptReader> open(
    RandomAccessFile raf,
    OptHeader header,
    int fileLength,
  ) async {
    final cipherStart = header.dataStart;
    if (cipherStart >= fileLength) {
      throw const OptFormatException('fscrypt data start is past EOF');
    }
    List<int> fileIv;
    if (header.useCustomIv) {
      await raf.setPosition(cipherStart);
      final first = await raf.read(16);
      if (first.length < 16) {
        throw const OptFormatException('fscrypt custom IV block is missing');
      }
      fileIv = IchinoCipher.aesCbcNoPadding128(
        Uint8List.fromList(OptSecrets.optionKey),
        Uint8List.fromList(OptSecrets.exfatHeader),
        first,
      );
    } else {
      fileIv = OptSecrets.optionIv;
    }
    return _FscryptReader._(
      raf,
      header,
      Uint8List.fromList(fileIv),
      fileLength,
    );
  }

  Future<Uint8List> readAt(int offset, int length) async {
    if (offset < 0 || length <= 0 || offset >= header.plaintextSize) {
      return Uint8List(0);
    }
    var wanted = length;
    final remaining = header.plaintextSize - offset;
    if (wanted > remaining) wanted = remaining;
    final out = Uint8List(wanted);
    var done = 0;
    while (done < wanted) {
      final absolute = offset + done;
      final pageIndex = absolute >> 12;
      final inPage = absolute & 0xfff;
      final page = await _page(pageIndex);
      if (inPage >= page.length) break;
      var take = page.length - inPage;
      if (take > wanted - done) take = wanted - done;
      out.setRange(done, done + take, page, inPage);
      done += take;
    }
    return done == out.length ? out : Uint8List.sublistView(out, 0, done);
  }

  Future<Uint8List> _page(int index) async {
    final cached = _cache[index];
    if (cached != null) return cached;
    final pageOffset = index * pageSize;
    final filePosition = header.dataStart + pageOffset;
    final remaining = _cipherEnd - filePosition;
    if (remaining <= 0) return Uint8List(0);
    var readLength = remaining > pageSize ? pageSize : remaining;
    final aligned = (readLength + 15) & ~15;
    final cipher = Uint8List(aligned);
    await _raf.setPosition(filePosition);
    final bytes = await _raf.read(readLength);
    cipher.setRange(0, bytes.length, bytes);
    final plain = IchinoCipher.aesCbcNoPadding128(
      Uint8List.fromList(OptSecrets.optionKey),
      _pageIv(_fileIv, pageOffset),
      cipher,
    );
    if (_cache.length >= 8) {
      _cache.remove(_cache.keys.first);
    }
    _cache[index] = plain;
    return plain;
  }
}

class _ExfatEntry {
  const _ExfatEntry({
    required this.name,
    required this.isDirectory,
    required this.firstCluster,
    required this.dataLength,
    required this.noFatChain,
  });

  final String name;
  final bool isDirectory;
  final int firstCluster;
  final int dataLength;
  final bool noFatChain;
}

class _ExfatVolume {
  _ExfatVolume._(this.reader);

  final _FscryptReader reader;
  late int bytesPerSector;
  late int clusterSize;
  late int fatOffset;
  late int fatLength;
  late int clusterHeapOffset;
  late int clusterCount;
  late int rootCluster;

  static Future<_ExfatVolume> open(_FscryptReader reader) async {
    final boot = await reader.readAt(0, 512);
    if (boot.length < 120) {
      throw const OptFormatException('exFAT boot region is too small');
    }
    if (boot[3] != 0x45 ||
        boot[4] != 0x58 ||
        boot[5] != 0x46 ||
        boot[6] != 0x41 ||
        boot[7] != 0x54) {
      throw const OptFormatException('exFAT volume signature mismatch');
    }
    if (boot[510] != 0x55 || boot[511] != 0xaa) {
      throw const OptFormatException('exFAT boot signature mismatch');
    }
    final volume = _ExfatVolume._(reader);
    final sectorShift = boot[0x6c];
    if (sectorShift < 9 || sectorShift > 12) {
      throw const OptFormatException('exFAT sector shift is invalid');
    }
    volume.bytesPerSector = 1 << sectorShift;
    final clusterShift = boot[0x6d];
    if (clusterShift > 25 - sectorShift) {
      throw const OptFormatException('exFAT cluster shift is invalid');
    }
    volume.clusterSize = volume.bytesPerSector << clusterShift;
    volume.fatOffset = _le32(boot, 0x50) * volume.bytesPerSector;
    volume.fatLength = _le32(boot, 0x54) * volume.bytesPerSector;
    volume.clusterHeapOffset = _le32(boot, 0x58) * volume.bytesPerSector;
    volume.clusterCount = _le32(boot, 0x5c);
    volume.rootCluster = _le32(boot, 0x60);
    if (volume.clusterCount == 0 || volume.rootCluster < 2) {
      throw const OptFormatException('exFAT cluster heap is invalid');
    }
    return volume;
  }

  Future<int> _fatEntry(int cluster) async {
    final offset = fatOffset + cluster * 4;
    if (cluster < 2 || offset + 4 > fatOffset + fatLength) return 0xffffffff;
    final bytes = await reader.readAt(offset, 4);
    if (bytes.length < 4) return 0xffffffff;
    return _le32(bytes, 0);
  }

  Future<List<int>> _clusterChain(
    int first, {
    required bool noFatChain,
    required int dataLength,
    bool root = false,
  }) async {
    if (first < 2) return <int>[];
    final maxClusters = clusterCount - 1;
    if (noFatChain && !root) {
      var count = 1;
      if (dataLength > 0) {
        count = (dataLength + clusterSize - 1) ~/ clusterSize;
      }
      if (count > maxClusters) count = maxClusters;
      return List<int>.generate(count, (index) => first + index);
    }
    final chain = <int>[];
    final seen = <int>{};
    var current = first;
    while (current >= 2 &&
        current < clusterCount + 2 &&
        chain.length < maxClusters &&
        seen.add(current)) {
      chain.add(current);
      final next = await _fatEntry(current);
      if (next >= 0xfffffff8 || next == 0xfffffff7) break;
      if (next < 2 || next >= clusterCount + 2) break;
      current = next;
    }
    return chain;
  }

  Future<Uint8List> _readDirectoryBytes(
    int cluster,
    bool noFatChain,
    int dataLength,
    bool root,
  ) async {
    final chain = await _clusterChain(
      cluster,
      noFatChain: noFatChain,
      dataLength: dataLength,
      root: root,
    );
    final builder = BytesBuilder(copy: false);
    for (final item in chain) {
      final offset = clusterHeapOffset + (item - 2) * clusterSize;
      final bytes = await reader.readAt(offset, clusterSize);
      if (bytes.isEmpty) break;
      builder.add(bytes);
      if (builder.length > 64 * 1024 * 1024) break;
    }
    return builder.takeBytes();
  }

  Future<List<_ExfatEntry>> readRootEntries() async {
    final bytes = await _readDirectoryBytes(rootCluster, false, 0, true);
    return _parseDirectory(bytes);
  }

  Future<List<_ExfatEntry>> readChildEntries(_ExfatEntry entry) async {
    final bytes = await _readDirectoryBytes(
      entry.firstCluster,
      entry.noFatChain,
      entry.dataLength,
      false,
    );
    return _parseDirectory(bytes);
  }

  List<_ExfatEntry> _parseDirectory(Uint8List data) {
    final entries = <_ExfatEntry>[];
    var offset = 0;
    while (offset + 32 <= data.length) {
      final type = data[offset];
      if (type == 0x00) break;
      if (type == 0x85) {
        final secondary = data[offset + 1];
        final attributes = _le16(data, offset + 4);
        final end = offset + (1 + secondary) * 32;
        if (end > data.length) break;
        var streamOffset = -1;
        final units = <int>[];
        for (var index = 1; index <= secondary; index++) {
          final pos = offset + index * 32;
          final entryType = data[pos];
          if (entryType == 0xc0) {
            streamOffset = pos;
          } else if (entryType == 0xc1) {
            for (var k = 0; k < 15; k++) {
              units.add(data[pos + 2 + k * 2] | (data[pos + 3 + k * 2] << 8));
            }
          }
        }
        if (streamOffset >= 0) {
          final flags = data[streamOffset + 1];
          final nameLength = data[streamOffset + 3];
          final firstCluster = _le32(data, streamOffset + 20);
          final dataLength = _le64(data, streamOffset + 24);
          final selected = units.length >= nameLength
              ? units.sublist(0, nameLength)
              : units;
          final name = String.fromCharCodes(selected)
              .replaceAll('\u0000', '')
              .trim();
          if (name.isNotEmpty && name != '.' && name != '..') {
            entries.add(
              _ExfatEntry(
                name: name,
                isDirectory: (attributes & 0x10) != 0,
                firstCluster: firstCluster,
                dataLength: dataLength,
                noFatChain: (flags & 0x02) != 0,
              ),
            );
          }
        }
        offset = end;
        continue;
      }
      offset += 32;
    }
    return entries;
  }

  Future<int> writeFile(
    _ExfatEntry entry,
    File destination,
    void Function(int bytes) onBytes,
  ) async {
    final sink = destination.openWrite();
    var remaining = entry.dataLength;
    var written = 0;
    if (remaining > 0) {
      final chain = await _clusterChain(
        entry.firstCluster,
        noFatChain: entry.noFatChain,
        dataLength: entry.dataLength,
      );
      for (final cluster in chain) {
        if (remaining <= 0) break;
        final want = remaining < clusterSize ? remaining : clusterSize;
        final offset = clusterHeapOffset + (cluster - 2) * clusterSize;
        final bytes = await reader.readAt(offset, want);
        if (bytes.isEmpty) break;
        sink.add(bytes);
        remaining -= bytes.length;
        written += bytes.length;
        onBytes(bytes.length);
        if (bytes.length < want) break;
      }
    }
    await sink.flush();
    await sink.close();
    return written;
  }
}

class OptUnpacker {
  static OptHeader parseBootId(Uint8List decrypted) {
    if (decrypted.length < 96) {
      throw const OptFormatException('fscrypt bootid is too short');
    }
    final containerType = decrypted[13];
    if (containerType != 2) {
      throw OptFormatException('container type $containerType is not OPTION');
    }
    final gameId = _ascii(Uint8List.sublistView(decrypted, 16, 20));
    final year = _le16(decrypted, 20);
    final month = decrypted[22];
    final day = decrypted[23];
    final hour = decrypted[24];
    final minute = decrypted[25];
    final second = decrypted[26];
    final optionCode = _ascii(Uint8List.sublistView(decrypted, 28, 32));
    final blockCount = _le64(decrypted, 32);
    final blockSize = _le64(decrypted, 40);
    final headerBlockCount = _le64(decrypted, 48);
    if (blockSize == 0 ||
        headerBlockCount == 0 ||
        blockCount <= headerBlockCount) {
      throw const OptFormatException('fscrypt sizes are invalid');
    }
    final dataStart = headerBlockCount * blockSize;
    final plaintextSize = blockSize * (blockCount - headerBlockCount);
    String two(int value) => value.toString().padLeft(2, '0');
    return OptHeader(
      containerType: containerType,
      sequenceNumber: decrypted[14],
      useCustomIv: decrypted[15] != 0,
      gameId: gameId,
      optionCode: optionCode,
      blockCount: blockCount,
      blockSize: blockSize,
      headerBlockCount: headerBlockCount,
      dataStart: dataStart,
      plaintextSize: plaintextSize,
      builtAt:
          '$year-${two(month)}-${two(day)} ${two(hour)}:${two(minute)}:${two(second)}',
    );
  }

  static Future<OptHeader> readHeader(File file) async {
    final raf = await file.open();
    try {
      if (await raf.length() < 96) {
        throw const OptFormatException('file is too small to be fscrypt');
      }
      await raf.setPosition(0);
      final encrypted = await raf.read(96);
      final plain = IchinoCipher.aesCbcNoPadding128(
        Uint8List.fromList(OptSecrets.bootIdKey),
        Uint8List.fromList(OptSecrets.bootIdIv),
        encrypted,
      );
      return parseBootId(plain);
    } finally {
      await raf.close();
    }
  }

  static Future<OptUnpackResult> unpack(
    File input,
    Directory outputDir, {
    void Function(int bytes)? onProgress,
  }) async {
    final raf = await input.open();
    try {
      final fileLength = await raf.length();
      if (fileLength < 96) {
        throw const OptFormatException('file is too small to be fscrypt');
      }
      await raf.setPosition(0);
      final encrypted = await raf.read(96);
      final bootPlain = IchinoCipher.aesCbcNoPadding128(
        Uint8List.fromList(OptSecrets.bootIdKey),
        Uint8List.fromList(OptSecrets.bootIdIv),
        encrypted,
      );
      final header = parseBootId(bootPlain);
      if (header.dataStart >= fileLength) {
        throw const OptFormatException('fscrypt data start is past EOF');
      }
      final reader = await _FscryptReader.open(raf, header, fileLength);
      final volume = await _ExfatVolume.open(reader);
      if (await outputDir.exists()) {
        await outputDir.delete(recursive: true);
      }
      await outputDir.create(recursive: true);
      final stats = _ExtractStats();
      stats.visitedDirs.add(volume.rootCluster);
      final rootEntries = await volume.readRootEntries();
      await _extractEntries(volume, rootEntries, outputDir, stats, onProgress);
      return OptUnpackResult(
        header: header,
        outputPath: outputDir.path,
        fileCount: stats.fileCount,
        directoryCount: stats.directoryCount,
        totalBytes: stats.totalBytes,
      );
    } finally {
      await raf.close();
    }
  }
}

class _ExtractStats {
  int fileCount = 0;
  int directoryCount = 0;
  int totalBytes = 0;
  final Set<int> visitedDirs = <int>{};
}

Future<void> _extractEntries(
  _ExfatVolume volume,
  List<_ExfatEntry> entries,
  Directory outputDir,
  _ExtractStats stats,
  void Function(int bytes)? onProgress,
) async {
  for (final entry in entries) {
    final safeName = _safeName(entry.name);
    final path = '${outputDir.path}${Platform.pathSeparator}$safeName';
    if (entry.isDirectory) {
      if (!stats.visitedDirs.add(entry.firstCluster)) continue;
      final directory = Directory(path);
      await directory.create(recursive: true);
      stats.directoryCount++;
      final children = await volume.readChildEntries(entry);
      await _extractEntries(volume, children, directory, stats, onProgress);
    } else {
      final destination = File(path);
      await destination.parent.create(recursive: true);
      await volume.writeFile(entry, destination, (bytes) {
        stats.totalBytes += bytes;
        onProgress?.call(stats.totalBytes);
      });
      stats.fileCount++;
    }
  }
}
