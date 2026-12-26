import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// What [TolerantGoldenComparator.diff] found between a master and a test
/// image.
class GoldenDiff {
  const GoldenDiff._({
    required this.sizeMatches,
    required this.changedPixels,
    required this.totalPixels,
    required this.limits,
    this.isWide = false,
    this.diffPng,
  });

  /// False when the two images are not the same size; nothing else is
  /// compared then.
  final bool sizeMatches;

  final int changedPixels;
  final int totalPixels;

  /// Whether the images are wider than high: a window, for every phone cell
  /// stands upright. It has a limit in pixels beside the share.
  final bool isWide;

  /// What the two images were compared under.
  final GoldenLimits limits;

  /// The master in grey with every changed pixel in red, or null when
  /// nothing changed or the sizes differ.
  final Uint8List? diffPng;

  double get changedFraction =>
      totalPixels == 0 ? 0 : changedPixels / totalPixels;

  bool get passes =>
      sizeMatches &&
      changedFraction <= limits.maxChangedFraction &&
      (!isWide || changedPixels <= limits.maxWidePixels);
}

/// How far one channel may move before its pixel counts as changed, the share
/// of changed pixels a golden still passes with, and how many of them a wide
/// one does at most.
typedef GoldenLimits = ({
  int channelTolerance,
  double maxChangedFraction,
  int maxWidePixels,
});

/// The file a golden named [golden] is kept in on a host that [isMacOS] or
/// not: `images_macos/` beside `images/` on a Mac, the name as the test gave
/// it on every other host.
Uri hostGoldenUri(Uri golden, {required bool isMacOS}) {
  const shared = 'images/';
  final path = golden.path;
  if (!isMacOS || !path.startsWith(shared)) return golden;
  return golden.replace(path: 'images_macos/${path.substring(shared.length)}');
}

/// The limits a golden is compared under on a host that [isMacOS] or not: no
/// difference at all on a Mac, the comparator's tolerances on every other
/// host.
GoldenLimits hostGoldenLimits({required bool isMacOS}) => isMacOS
    ? (channelTolerance: 0, maxChangedFraction: 0, maxWidePixels: 0)
    : TolerantGoldenComparator.tolerantLimits;

/// A [LocalFileComparator] that keeps one set of masters per host, and
/// forgives anti-aliasing noise where a host's own noise is unmeasured.
///
/// The Mac rasterizes the same Roboto bolder than Windows does: with the same
/// Flutter version and the same fonts, every one of the 119 Windows masters
/// failed on the Mac on 2026-12-25, by 0.43 % to 5.90 % of their pixels. A
/// limit loose enough to pass that would pass a layout regression too, so the
/// Mac compares against its own masters ([hostGoldenUri]).
///
/// The Mac's compare is exact ([hostGoldenLimits]): its masters are its own
/// and a redraw is byte-identical, so a tolerance would only hide things — an
/// icon of 246 px came and went under the 0.1 %. Windows keeps its limits
/// until a redraw is measured there too.
///
/// A visual change redraws, with `--update-goldens`, the set of the host it
/// is made on; the other set is then stale and is redrawn on its own host
/// from the same commit.
class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile);

  /// The matcher asks this for the file it then compares against or, with
  /// `--update-goldens`, writes, so the two can never disagree.
  ///
  /// The host decides, on purpose, not `defaultTargetPlatform`: that is
  /// Android under `flutter test` on every machine, while the glyph edges
  /// come from the machine that draws them.
  @override
  Uri getTestUri(Uri key, int? version) => hostGoldenUri(
    super.getTestUri(key, version),
    isMacOS: Platform.isMacOS,
  );

  /// A pixel counts as changed only when one of its channels moved by more
  /// than this, out of 255.
  static const int channelTolerance = 16;

  /// A golden fails only when more than this share of its pixels changed:
  /// 0.1 % is 281 px of a 360 × 780 cell; the 0.5 % first chosen (1,404 px)
  /// could let an ellipsized word through.
  static const double maxChangedFraction = 0.001;

  /// The most pixels a wide golden may change by, whatever its share: 0.1 % of
  /// a 1280 × 800 window is 1,024 px, four times the 246 px icon that got
  /// through on a phone cell. Under that icon, so that here it would not.
  static const int maxWidePixels = 200;

  static const GoldenLimits tolerantLimits = (
    channelTolerance: channelTolerance,
    maxChangedFraction: maxChangedFraction,
    maxWidePixels: maxWidePixels,
  );

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final master = Uint8List.fromList(await getGoldenBytes(golden));
    final limits = hostGoldenLimits(isMacOS: Platform.isMacOS);
    final result = diff(master, imageBytes, limits: limits);
    if (result.passes) return true;

    final name = golden.pathSegments.last.replaceAll('.png', '');
    final failures = Directory.fromUri(basedir.resolve('failures/'));
    await failures.create(recursive: true);
    await File('${failures.path}/${name}_master.png').writeAsBytes(master);
    await File('${failures.path}/${name}_test.png').writeAsBytes(imageBytes);
    final diffPng = result.diffPng;
    if (diffPng != null) {
      await File('${failures.path}/${name}_diff.png').writeAsBytes(diffPng);
    }
    final what = result.sizeMatches
        ? '${(result.changedFraction * 100).toStringAsFixed(2)} % of pixels '
              'changed (${result.changedPixels} of ${result.totalPixels}; '
              'the limit is '
              '${(limits.maxChangedFraction * 100).toStringAsFixed(2)} %'
              '${result.isWide ? ' and ${limits.maxWidePixels} px' : ''})'
        : 'the image size changed';
    throw FlutterError(
      'Golden "$golden": $what. The master, the test image and the diff '
      '(changed pixels in red) are in ${failures.path}.',
    );
  }

  /// Compares two PNGs pixel by pixel under [limits].
  static GoldenDiff diff(
    Uint8List masterPng,
    Uint8List testPng, {
    GoldenLimits limits = tolerantLimits,
  }) {
    final channelTolerance = limits.channelTolerance;
    final master = _decode(masterPng);
    final test = _decode(testPng);
    if (master.width != test.width || master.height != test.height) {
      return GoldenDiff._(
        sizeMatches: false,
        changedPixels: 0,
        totalPixels: 0,
        limits: limits,
      );
    }
    final a = _rgba(master);
    final b = _rgba(test);
    final out = Uint8List(a.length);
    var changed = 0;
    for (var i = 0; i < a.length; i += 4) {
      final moved =
          (a[i] - b[i]).abs() > channelTolerance ||
          (a[i + 1] - b[i + 1]).abs() > channelTolerance ||
          (a[i + 2] - b[i + 2]).abs() > channelTolerance ||
          (a[i + 3] - b[i + 3]).abs() > channelTolerance;
      if (moved) {
        changed++;
        out[i] = 255;
        out[i + 1] = 0;
        out[i + 2] = 0;
      } else {
        // The master faded to a light grey, so the red reads against it
        // while the layout around a change stays recognisable.
        final grey = 160 + (a[i] + a[i + 1] + a[i + 2]) ~/ 12;
        out[i] = grey;
        out[i + 1] = grey;
        out[i + 2] = grey;
      }
      out[i + 3] = 255;
    }
    return GoldenDiff._(
      sizeMatches: true,
      changedPixels: changed,
      totalPixels: master.width * master.height,
      isWide: master.width > master.height,
      limits: limits,
      diffPng: changed == 0
          ? null
          : img.encodePng(
              img.Image.fromBytes(
                width: master.width,
                height: master.height,
                bytes: out.buffer,
                numChannels: 4,
              ),
            ),
    );
  }

  static img.Image _decode(Uint8List png) {
    final image = img.decodePng(png);
    if (image == null) {
      throw FlutterError('Not a PNG a golden can be read from');
    }
    return image;
  }

  static Uint8List _rgba(img.Image image) => image
      .convert(format: img.Format.uint8, numChannels: 4, alpha: 255)
      .getBytes(order: img.ChannelOrder.rgba);
}
