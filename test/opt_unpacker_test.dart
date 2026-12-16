import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/services/ichino_cipher.dart';
import 'package:ichino/services/opt_unpacker.dart';

void put16(Uint8List data, int offset, int value) {
  data[offset] = value & 0xff;
  data[offset + 1] = (value >> 8) & 0xff;
}

void put32(Uint8List data, int offset, int value) {
  data[offset] = value & 0xff;
  data[offset + 1] = (value >> 8) & 0xff;
  data[offset + 2] = (value >> 16) & 0xff;
  data[offset + 3] = (value >> 24) & 0xff;
}

void put64(Uint8List data, int offset, int value) {
  for (var i = 0; i < 8; i++) {
    data[offset + i] = (value >> (8 * i)) & 0xff;
  }
}

void putName(Uint8List data, int offset, String name) {
  data[offset] = 0xc1;
  for (var i = 0; i < name.length; i++) {
    final unit = name.codeUnitAt(i);
    data[offset + 2 + i * 2] = unit & 0xff;
    data[offset + 2 + i * 2 + 1] = (unit >> 8) & 0xff;
  }
}

void putEntrySet(
  Uint8List image,
  int offset, {
  required String name,
  required bool directory,
  required int firstCluster,
  required int dataLength,
}) {
  image[offset] = 0x85;
  image[offset + 1] = 2; // stream extension + one file-name entry
  final attributes = directory ? 0x10 : 0x20;
  put16(image, offset + 4, attributes);
  final stream = offset + 32;
  image[stream] = 0xc0;
  image[stream + 1] = 0x03; // AllocationPossible | NoFatChain
  image[stream + 3] = name.length;
  put32(image, stream + 20, firstCluster);
  put64(image, stream + 24, dataLength);
  putName(image, offset + 64, name);
}

Uint8List buildSyntheticExfat() {
  const bytesPerSector = 512;
  const clusterSize = 512;
  const fatSector = 24;
  const heapSector = 128;
  const clusterCount = 8;
  final image = Uint8List(
    bytesPerSector * heapSector + clusterCount * clusterSize,
  );
  image.setRange(0, 3, <int>[0xeb, 0x76, 0x90]);
  image.setRange(3, 11, 'EXFAT   '.codeUnits);
  put16(image, 0x1fe, 0xaa55);
  put32(image, 0x50, fatSector);
  put32(image, 0x54, 1);
  put32(image, 0x58, heapSector);
  put32(image, 0x5c, clusterCount);
  put32(image, 0x60, 2);
  image[0x6c] = 9;
  image[0x6d] = 0;
  image[0x6e] = 1;

  final fatOffset = fatSector * bytesPerSector;
  put32(image, fatOffset + 0 * 4, 0xfffffff8);
  put32(image, fatOffset + 1 * 4, 0xffffffff);
  put32(image, fatOffset + 2 * 4, 0xffffffff);
  for (var cluster = 3; cluster <= 8; cluster++) {
    put32(image, fatOffset + cluster * 4, 0xffffffff);
  }

  final heapOffset = heapSector * bytesPerSector;
  int clusterOffset(int cluster) => heapOffset + (cluster - 2) * clusterSize;

  putEntrySet(
    image,
    clusterOffset(2),
    name: 'hello.txt',
    directory: false,
    firstCluster: 3,
    dataLength: 5,
  );
  putEntrySet(
    image,
    clusterOffset(2) + 96,
    name: 'sub',
    directory: true,
    firstCluster: 4,
    dataLength: 512,
  );
  image[clusterOffset(2) + 192] = 0x00;
  image.setRange(clusterOffset(3), clusterOffset(3) + 5, 'hello'.codeUnits);

  putEntrySet(
    image,
    clusterOffset(4),
    name: 'world.txt',
    directory: false,
    firstCluster: 5,
    dataLength: 6,
  );
  image[clusterOffset(4) + 96] = 0x00;
  image.setRange(clusterOffset(5), clusterOffset(5) + 6, 'world!'.codeUnits);
  return image;
}

Uint8List buildBootId({
  required int blockCount,
  required int blockSize,
  required int headerCount,
  required bool customIv,
}) {
  final boot = Uint8List(96);
  boot[13] = 2; // OPTION
  boot[14] = 1; // sequence number
  boot[15] = customIv ? 1 : 0;
  boot.setRange(16, 20, 'SDGB'.codeUnits);
  put16(boot, 20, 2026);
  boot[22] = 12;
  boot[23] = 16;
  boot[24] = 3;
  boot[25] = 4;
  boot[26] = 5;
  boot.setRange(28, 32, 'A061'.codeUnits);
  put64(boot, 32, blockCount);
  put64(boot, 40, blockSize);
  put64(boot, 48, headerCount);
  return boot;
}

Uint8List buildOptContainer(
  Uint8List exfatImage, {
  required bool customIv,
  Uint8List? customFileIv,
}) {
  const pageSize = 4096;
  const blockSize = 4096;
  const headerCount = 1;
  final pages = exfatImage.length ~/ pageSize;
  final boot = buildBootId(
    blockCount: headerCount + pages,
    blockSize: blockSize,
    headerCount: headerCount,
    customIv: customIv,
  );
  final encryptedBoot = IchinoCipher.aesCbcNoPadding128(
    Uint8List.fromList(OptSecrets.bootIdKey),
    Uint8List.fromList(OptSecrets.bootIdIv),
    boot,
    encrypt: true,
  );
  final out = Uint8List(headerCount * blockSize + exfatImage.length);
  out.setRange(0, encryptedBoot.length, encryptedBoot);
  final fileIv = customIv
      ? customFileIv!
      : Uint8List.fromList(OptSecrets.optionIv);
  final key = Uint8List.fromList(OptSecrets.optionKey);
  for (var page = 0; page < pages; page++) {
    final pageOffset = page * pageSize;
    final iv = Uint8List(16);
    for (var i = 0; i < 16; i++) {
      iv[i] = fileIv[i] ^ ((pageOffset >> (8 * (i % 8))) & 0xff);
    }
    final plain = Uint8List.sublistView(
      exfatImage,
      pageOffset,
      pageOffset + pageSize,
    );
    final enc = IchinoCipher.aesCbcNoPadding128(key, iv, plain, encrypt: true);
    out.setRange(
      headerCount * blockSize + pageOffset,
      headerCount * blockSize + pageOffset + pageSize,
      enc,
    );
  }
  return out;
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('ichino_opt_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test(
    'synthetic OPT container decrypts and extracts nested exFAT files',
    () async {
      final image = buildSyntheticExfat();
      final container = buildOptContainer(image, customIv: false);
      final optFile = File('${tempDir.path}/SDGB_A061_20261216030405_1.opt');
      await optFile.writeAsBytes(container, flush: true);
      final header = await OptUnpacker.readHeader(optFile);
      expect(header.containerType, 2);
      expect(header.gameId, 'SDGB');
      expect(header.optionCode, 'A061');
      expect(header.sequenceNumber, 1);
      expect(header.plaintextSize, image.length);
      final outDir = Directory('${tempDir.path}/out');
      final result = await OptUnpacker.unpack(optFile, outDir);
      expect(result.fileCount, 2);
      expect(result.directoryCount, 1);
      expect(result.totalBytes, 11);
      expect(result.outputPath, outDir.path);
      expect(await File('${outDir.path}/hello.txt').readAsString(), 'hello');
      expect(
        await File('${outDir.path}/sub/world.txt').readAsString(),
        'world!',
      );
    },
  );

  test('custom fscrypt IV derivation path also extracts', () async {
    final image = buildSyntheticExfat();
    final customIv = Uint8List.fromList(
      List<int>.generate(16, (i) => 0x40 + i),
    );
    final container = buildOptContainer(
      image,
      customIv: true,
      customFileIv: customIv,
    );
    final optFile = File('${tempDir.path}/custom_iv.opt');
    await optFile.writeAsBytes(container, flush: true);
    final outDir = Directory('${tempDir.path}/custom_out');
    final result = await OptUnpacker.unpack(optFile, outDir);
    expect(result.header.useCustomIv, isTrue);
    expect(await File('${outDir.path}/hello.txt').readAsString(), 'hello');
    expect(await File('${outDir.path}/sub/world.txt').readAsString(), 'world!');
  });

  test('non-OPTION bootid is rejected', () async {
    final image = buildSyntheticExfat();
    final container = buildOptContainer(image, customIv: false);
    // Flip the container type inside the encrypted bootid by rebuilding it.
    final boot = buildBootId(
      blockCount: 1 + image.length ~/ 4096,
      blockSize: 4096,
      headerCount: 1,
      customIv: false,
    );
    boot[13] = 1;
    final encrypted = IchinoCipher.aesCbcNoPadding128(
      Uint8List.fromList(OptSecrets.bootIdKey),
      Uint8List.fromList(OptSecrets.bootIdIv),
      boot,
      encrypt: true,
    );
    container.setRange(0, encrypted.length, encrypted);
    final optFile = File('${tempDir.path}/bad.opt');
    await optFile.writeAsBytes(container, flush: true);
    expect(
      () => OptUnpacker.readHeader(optFile),
      throwsA(isA<OptFormatException>()),
    );
  });
}
