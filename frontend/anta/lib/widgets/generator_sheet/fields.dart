part of '../generator_sheet.dart';

/// The sheet's four text fields, in the order they are written.
enum _TextSlot {
  before,
  after,
  beforeSeries,
  afterSeries;

  /// Whether the text stands on every line, where a value's number and its
  /// copy's mean something, rather than once around the series.
  bool get onLine => this == before || this == after;
}

/// A text field's controller that shows what a plain field hides: a space at
/// either end is underlined — "- [ ] " and "- [ ]" insert differently and
/// read alike — and a token that will be replaced wears `primary`.
class _TokenTextController extends TextEditingController {
  _TokenTextController({super.text});

  /// The tokens an insert would replace in this field.
  Set<String> liveTokens = const {};

  static final RegExp _token = RegExp(r'\{(?:n|k|c\d+)\}');

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final text = value.text;
    final composing = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;
    final tokens = [
      for (final match in _token.allMatches(text))
        if (liveTokens.contains(match[0]))
          TextRange(start: match.start, end: match.end),
    ];
    var lead = 0;
    while (lead < text.length && text[lead] == ' ') {
      lead++;
    }
    var tail = text.length;
    while (tail > lead && text[tail - 1] == ' ') {
      tail--;
    }
    final cuts = {
      0,
      lead,
      tail,
      text.length,
      for (final range in [...tokens, if (composing.isValid) composing]) ...[
        range.start,
        range.end,
      ],
    }.toList()..sort();
    final primary = Theme.of(context).colorScheme.primary;
    bool within(TextRange range, int at) => range.start <= at && at < range.end;
    return TextSpan(
      style: style,
      children: [
        for (var i = 0; i + 1 < cuts.length; i++)
          if (cuts[i] < lead || cuts[i] >= tail)
            _edgeSpaces(cuts[i + 1] - cuts[i], primary)
          else
            TextSpan(
              text: text.substring(cuts[i], cuts[i + 1]),
              style: TextStyle(
                color: tokens.any((token) => within(token, cuts[i]))
                    ? primary
                    : null,
                decoration: composing.isValid && within(composing, cuts[i])
                    ? TextDecoration.underline
                    : null,
              ),
            ),
      ],
    );
  }

  /// No decoration is painted on an ordinary space that ends a line, so the
  /// edge is drawn as no-break spaces, one for one; the field's value and
  /// what a screen reader hears keep the ordinary ones.
  static TextSpan _edgeSpaces(int length, Color color) => TextSpan(
    text: '\u00A0' * length,
    semanticsLabel: ' ' * length,
    style: TextStyle(
      decoration: TextDecoration.underline,
      decorationColor: color,
      decorationThickness: 2,
    ),
  );
}

/// A number the sheet lets be typed as well as stepped.
///
/// While it has the focus its text is the user's: an empty field or a 0 is
/// half a number, and the row keeps its last valid one until the field is
/// left.
class _NumberField {
  _NumberField({required this.min});

  final int min;
  final TextEditingController controller = TextEditingController();
  final FocusNode focus = FocusNode();

  /// The row the keyboard must not cover while the number is typed.
  final GlobalKey row = GlobalKey();

  /// The number as typed, or null while it is none the row can take.
  int? get typed {
    final number = int.tryParse(controller.text);
    return number == null || number < min ? null : number;
  }

  /// Writes [number], unless the field is being typed in and says as much
  /// already or is not a number yet.
  void show(int number) {
    final text = '$number';
    if (controller.text == text) return;
    if (focus.hasFocus && (typed == null || typed == number)) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

/// The chips above the keyboard while a text field is typed in: what is slow
/// to type on a phone, one tap away.
///
/// A tap region of the text field's own, so a chip never costs it the focus.
class _TokenStrip extends StatelessWidget {
  final List<Widget> chips;

  const _TokenStrip({required this.chips});

  static const double height =
      RowMetrics.dividerThickness + FormMetrics.chipTapTarget;

  @override
  Widget build(BuildContext context) {
    return TextFieldTapRegion(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(
            height: RowMetrics.dividerThickness,
            thickness: RowMetrics.dividerThickness,
            color: Theme.of(context).colorScheme.rowDivider,
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: RowMetrics.groupInset,
            ),
            child: Row(spacing: FormMetrics.chipSpacing, children: chips),
          ),
        ],
      ),
    );
  }
}
