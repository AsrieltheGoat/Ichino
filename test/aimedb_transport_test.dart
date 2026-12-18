import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/services/aimedb_transport.dart';

void main() {
  test('embedded GlobalSign intermediate certificate is valid PEM', () {
    final context = SecurityContext(withTrustedRoots: true);
    expect(
      () => context.setTrustedCertificatesBytes(
        utf8.encode(AimedbTransport.globalSignIntermediatePem),
      ),
      returnsNormally,
    );
  });
}
