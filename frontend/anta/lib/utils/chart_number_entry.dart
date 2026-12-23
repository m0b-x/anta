import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../constants/chart_limits.dart';
import 'note_chart_numbers.dart';

/// A number typed in a chart's sheets — a value's goal, a reference line's
/// place — read as a value in a note is (U, DZ), so the two sheets cannot
/// come to read the same text differently.
///
/// One per field and opening: it holds the number the field opened on and
/// the text it showed for it.
final class ChartNumberEntry {
  /// The number the field opened on, null for an empty one.
  final num? stored;

  /// [stored] as the field first shows it: while the text reads the same,
  /// [read] hands back [stored] exactly, never a rounded copy of it.
  final String shownAtOpen;

  ChartNumberEntry(this.stored, String locale)
    : shownAtOpen = _shown(stored, locale);

  /// The keyboard a number is typed on; its minus is what `signed` asks for.
  static const TextInputType keyboardType = TextInputType.numberWithOptions(
    signed: true,
    decimal: true,
  );

  /// Keeps the text to digits, the two marks a number is written with and
  /// the minus that may lead it (DZ): a change that would leave anything
  /// else is refused whole. The length is capped here and not by the row,
  /// whose cap would count the minus and the separators the field opens
  /// with, and cut a long number at its first edit; the cap is
  /// [ChartLimits.goalMaxLength] digits.
  static final TextInputFormatter formatter = TextInputFormatter.withFunction((
    oldValue,
    newValue,
  ) {
    final text = newValue.text;
    if (!_shape.hasMatch(text)) return oldValue;
    final digits = _digit.allMatches(text);
    if (digits.length <= ChartLimits.goalMaxLength) return newValue;
    final before = _digit.allMatches(oldValue.text).length;
    // A stored number may be longer than one can be typed: it still shrinks
    // a digit at a time.
    if (digits.length <= before) return newValue;
    if (before >= ChartLimits.goalMaxLength && oldValue.selection.isCollapsed) {
      return oldValue;
    }
    final end = digits.elementAt(ChartLimits.goalMaxLength - 1).end;
    return TextEditingValue(
      text: text.substring(0, end),
      selection: newValue.selection.copyWith(
        baseOffset: math.min(newValue.selection.baseOffset, end),
        extentOffset: math.min(newValue.selection.extentOffset, end),
      ),
    );
  });

  static final RegExp _shape = RegExp(r'^[\-\u2212]?[\d.,]*$');
  static final RegExp _digit = RegExp(r'\d');

  /// [text] as a number: `10,000` is ten thousand, `92,5` and `92.5` are
  /// 92.5, `-5` is below zero. Null for an empty field, and for text that
  /// reads as no finite number — which holds Done rather than being dropped
  /// while its digits show.
  num? read(String text) {
    final typed = text.trim();
    if (typed == shownAtOpen) return stored;
    final value = NoteChartNumbers.parse(typed);
    if (value == null || !value.isFinite) return null;
    if (value is int) {
      return value.abs() < ChartLimits.goalWholeLimit
          ? value
          : value.toDouble();
    }
    return value == value.truncateToDouble() &&
            value.abs() < ChartLimits.goalWholeLimit
        ? value.toInt()
        : value;
  }

  /// The app's number format in the sheet's locale — its decimal mark, at
  /// most two decimals, never an exponent — which the field reads back as
  /// the same number (U). Rounded first, as the charts' own words are, so a
  /// number that shows as nothing opens as `0` and never as `-0`.
  static String _shown(num? value, String locale) {
    if (value == null || !value.isFinite) return '';
    final rounded = double.parse(
      value.toStringAsFixed(ChartLimits.valueDecimals),
    );
    return (NumberFormat.decimalPattern(locale)
          ..maximumFractionDigits = ChartLimits.valueDecimals)
        .format(rounded == 0 ? 0 : rounded);
  }
}
