import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/note_search_metrics.dart';
import '../focus_ring.dart';

/// The ground of a field of the Mac's find, in the bar and over the list of
/// matches, with the line that says it has the keys.
class MacPill extends StatelessWidget {
  const MacPill({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(NoteSearchMetrics.fieldRadius);
    return FocusRing(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: radius,
        ),
        child: SizedBox(height: NoteSearchMetrics.fieldHeight, child: child),
      ),
    );
  }
}

/// What is typed into a [MacPill], as tall as the pill, its line in the middle
/// at every zoom up to the one the pill stops at.
class MacPillInput extends StatelessWidget {
  const MacPillInput({
    super.key,
    required this.controller,
    required this.hint,
    required this.action,
    required this.onChanged,
    this.focusNode,
    this.groupId = EditableText,
    this.spokenHint,
    this.identifier,
    this.autofocus = false,
    this.sideInset = 0,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final Object groupId;

  /// Its name to a screen reader too, whatever stands in the field: Material
  /// says a hint only while that is empty.
  final String hint;
  final String? spokenHint;
  final String? identifier;
  final TextInputAction action;
  final bool autofocus;

  /// The room its words leave at either end, where nothing else in the pill
  /// does.
  final double sideInset;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: NoteSearchMetrics.maxTextScaleForFixedExtent,
    // One node of its own: a field without one lends its name to all that
    // stands around it, and VoiceOver draws its frame around that.
    child: MergeSemantics(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, field) => Semantics(
          identifier: identifier,
          label: controller.text.isEmpty ? null : hint,
          hint: spokenHint,
          child: field,
        ),
        child: Builder(builder: _buildField),
      ),
    ),
  );

  Widget _buildField(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: NoteSearchMetrics.queryFontSize,
      height: NoteSearchMetrics.macFieldLineHeight,
      color: colors.onSurface,
    );
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return TextField(
      controller: controller,
      focusNode: focusNode,
      groupId: groupId,
      autofocus: autofocus,
      // A menu or a panel gives the keys back to the field, where the next
      // letter has to go on with what stands there and not replace it. The
      // roads that do select it say so themselves.
      selectAllOnFocus: false,
      style: style,
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: 1,
        hintStyle: style.copyWith(color: colors.onSurfaceVariant),
        border: InputBorder.none,
        isCollapsed: true,
        // The decorator puts a line that is shorter than its box at the top.
        contentPadding: EdgeInsets.symmetric(
          horizontal: sideInset,
          vertical: math.max(0, (NoteSearchMetrics.fieldHeight - line) / 2),
        ),
        visualDensity: VisualDensity.standard,
      ),
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      // Material's own answer to Return gives up the keys.
      onEditingComplete: () {},
      textInputAction: action,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: keyboardType,
      textCapitalization: TextCapitalization.none,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
    );
  }
}
