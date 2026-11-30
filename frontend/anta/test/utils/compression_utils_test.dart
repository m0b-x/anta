import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/utils/compression_utils.dart';

void main() {
  group('decompressBounded', () {
    test('inflates what fits, up to the bound exactly', () {
      final text = '€' * 1000;
      final gz = CompressionUtils.compress(text);

      expect(
        utf8.decode(CompressionUtils.decompressBounded(gz, maxBytes: 3000)),
        text,
      );
    });

    test('refuses a byte past the bound', () {
      final gz = CompressionUtils.compress('€' * 1000);

      expect(
        () => CompressionUtils.decompressBounded(gz, maxBytes: 2999),
        throwsFormatException,
      );
    });

    test('refuses a small gzip that inflates to a mebibyte', () {
      final gz = CompressionUtils.compress('a' * (1024 * 1024));
      expect(gz.length, lessThan(4096));

      expect(
        () => CompressionUtils.decompressBounded(gz, maxBytes: 49152),
        throwsFormatException,
      );
    });

    test('stops at the bound instead of reading on: a stream broken after '
        'the bound fails as over it, not as bad data', () {
      final gz = CompressionUtils.compress('a' * (1024 * 1024));
      // The last eight bytes are the checksum and the length: wrecked, the
      // stream is only known to be bad once all of it has been inflated.
      final broken = Uint8List.fromList(gz)
        ..fillRange(gz.length - 8, gz.length, 0xFF);

      expect(
        () => CompressionUtils.decompress(broken),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            isNot(contains('inflates past')),
          ),
        ),
        reason: 'the control: read to its end, the stream is bad data',
      );
      expect(
        () => CompressionUtils.decompressBounded(broken, maxBytes: 49152),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('inflates past'),
          ),
        ),
      );
    });

    test('refuses what is not gzip', () {
      expect(
        () => CompressionUtils.decompressBounded(
          Uint8List.fromList(utf8.encode('plain text')),
          maxBytes: 49152,
        ),
        throwsFormatException,
      );
    });
  });
}
