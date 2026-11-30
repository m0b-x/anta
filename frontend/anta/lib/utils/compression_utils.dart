import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

class CompressionUtils {
  static Uint8List compress(String data) {
    final compressed = gzip.encode(utf8.encode(data));
    return compressed is Uint8List
        ? compressed
        : Uint8List.fromList(compressed);
  }

  static String decompress(Uint8List compressedData) {
    final decompressed = gzip.decode(compressedData);
    return utf8.decode(decompressed);
  }

  /// How much gzip [decompressBounded] hands the inflater at a time. The
  /// decoder already passes its output on in pieces, so the bound is checked
  /// as it inflates; the slice keeps that from resting on the decoder's own
  /// buffer: deflate expands at most about 1,032 to 1, so whatever the
  /// decoder does, one slice can never produce more than about half a
  /// megabyte before the bound is checked.
  static const int _boundedSliceBytes = 512;

  /// [compressedData] inflated, as a [FormatException] once it passes
  /// [maxBytes]. For gzip another account wrote: 64 KiB of it can inflate to
  /// tens of megabytes, so the bound has to hold while it inflates, not
  /// after. [decompress] stays for this device's own rows.
  static Uint8List decompressBounded(
    Uint8List compressedData, {
    required int maxBytes,
  }) {
    final sink = _BoundedBytesSink(maxBytes);
    final input = gzip.decoder.startChunkedConversion(sink);
    for (var i = 0; i < compressedData.length; i += _boundedSliceBytes) {
      final end = math.min(i + _boundedSliceBytes, compressedData.length);
      input.add(Uint8List.sublistView(compressedData, i, end));
    }
    input.close();
    return sink.bytes.takeBytes();
  }

  static String compressToBase64(String data) {
    return base64Encode(gzip.encode(utf8.encode(data)));
  }

  static String decompressFromBase64(String base64Data) {
    return utf8.decode(gzip.decode(base64Decode(base64Data)));
  }

  static double getCompressionRatio(String original, Uint8List compressed) {
    final originalSize = utf8.encode(original).length;
    final compressedSize = compressed.length;
    return compressedSize / originalSize;
  }

  /// Whether [data] is over [threshold] bytes in UTF-8. A code unit is one
  /// to three bytes, so only a length in between needs the encoding.
  static bool shouldCompress(String data, {int threshold = 1024}) {
    if (data.length * 3 <= threshold) return false;
    if (data.length > threshold) return true;
    return utf8.encode(data).length > threshold;
  }
}

/// Collects inflated bytes and throws the moment they pass [maxBytes].
final class _BoundedBytesSink implements Sink<List<int>> {
  _BoundedBytesSink(this.maxBytes);

  final int maxBytes;
  final BytesBuilder bytes = BytesBuilder();

  @override
  void add(List<int> data) {
    if (bytes.length + data.length > maxBytes) {
      throw FormatException('inflates past $maxBytes bytes');
    }
    bytes.add(data);
  }

  @override
  void close() {}
}
