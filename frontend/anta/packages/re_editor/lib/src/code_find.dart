part of re_editor;

typedef CodeFindBuilder = PreferredSizeWidget Function(
    BuildContext context, CodeFindController controller, bool readonly);

class CodeFindValue {
  final CodeFindOption option;
  final bool replaceMode;
  final CodeFindResult? result;
  final bool searching;

  const CodeFindValue({
    required this.option,
    required this.replaceMode,
    this.result,
    this.searching = false,
  });

  const CodeFindValue.empty()
      : this(
          option: const CodeFindOption(
            pattern: '',
            caseSensitive: false,
            regex: false,
          ),
          replaceMode: false,
        );

  CodeFindValue copyWith({
    CodeFindOption? option,
    bool? replaceMode,
    required CodeFindResult? result,
    bool? searching,
  }) {
    return CodeFindValue(
      option: option ?? this.option,
      replaceMode: replaceMode ?? this.replaceMode,
      result: result,
      searching: searching ?? this.searching,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is CodeFindValue &&
        other.option == option &&
        other.replaceMode == replaceMode &&
        other.result == result &&
        other.searching == searching;
  }

  @override
  int get hashCode => Object.hash(option, replaceMode, result, searching);

  @override
  String toString() {
    return '{option: $option replaceMode: $replaceMode result: $result searching:$searching}';
  }
}

class CodeFindOption {
  final String pattern;
  final bool caseSensitive;
  final bool regex;

  /// Whether what is found may neither begin nor end inside a word, what a
  /// [regex] matched too. A word is a run of [_kWordUnits], so a match that
  /// ends in a space or a sign ends no word there.
  final bool wholeWord;

  const CodeFindOption({
    required this.pattern,
    required this.caseSensitive,
    required this.regex,
    this.wholeWord = false,
  });

  /// The Latin letters with every accent they are written with, the marks that
  /// follow a letter where one is written apart, the digits and the
  /// underscore. `\b` knows the letters of ASCII alone, and `\p{L}` would read
  /// the user's own pattern in the Unicode mode, which refuses more of them.
  static const String _kWordUnits = r'0-9A-Za-z_\u00AA\u00B5\u00BA'
      r'\u00C0-\u00D6\u00D8-\u00F6\u00F8-\u02AF\u0300-\u036F\u1E00-\u1EFF';

  /// A place with a unit of a word on both sides.
  static const String _kInsideWord = '(?<=[$_kWordUnits])[$_kWordUnits]';

  CodeFindOption copyWith({
    String? pattern,
    bool? caseSensitive,
    bool? regex,
    bool? wholeWord,
  }) {
    return CodeFindOption(
      pattern: pattern ?? this.pattern,
      caseSensitive: caseSensitive ?? this.caseSensitive,
      regex: regex ?? this.regex,
      wholeWord: wholeWord ?? this.wholeWord,
    );
  }

  RegExp? get regExp {
    final String source = regex ? pattern : RegExp.escape(pattern);
    try {
      final RegExp alone = RegExp(source, caseSensitive: caseSensitive);
      if (!wholeWord) {
        return alone;
      }
      // Built after the pattern alone, for one with a bracket too many could
      // close the group around it and be taken for a valid one.
      return RegExp('(?!$_kInsideWord)(?:$source)(?!$_kInsideWord)',
          caseSensitive: caseSensitive);
    } on FormatException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is CodeFindOption &&
        other.pattern == pattern &&
        other.caseSensitive == caseSensitive &&
        other.regex == regex &&
        other.wholeWord == wholeWord;
  }

  @override
  int get hashCode => Object.hash(pattern, caseSensitive, regex, wholeWord);

  @override
  String toString() {
    return '{pattern: $pattern caseSensitive: $caseSensitive regex: $regex '
        'wholeWord: $wholeWord}';
  }
}

class CodeFindResult {
  final int index;
  final List<CodeLineSelection> matches;
  final CodeFindOption option;
  final CodeLines codeLines;
  final bool dirty;

  const CodeFindResult({
    required this.index,
    required this.matches,
    required this.option,
    required this.codeLines,
    required this.dirty,
  });

  CodeFindResult get previous =>
      copyWith(index: index == 0 ? matches.length - 1 : index - 1);

  CodeFindResult get next =>
      copyWith(index: index == matches.length - 1 ? 0 : index + 1);

  CodeLineSelection? get currentMatch => index == -1 ? null : matches[index];

  CodeFindResult copyWith({
    int? index,
    List<CodeLineSelection>? matches,
    CodeFindOption? option,
    CodeLines? codeLines,
    bool? dirty,
  }) {
    return CodeFindResult(
      index: index ?? this.index,
      matches: matches ?? this.matches,
      option: option ?? this.option,
      codeLines: codeLines ?? this.codeLines,
      dirty: dirty ?? this.dirty,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is CodeFindResult &&
        other.index == index &&
        listEquals(other.matches, matches) &&
        other.option == option &&
        other.codeLines.equals(codeLines) &&
        other.dirty == dirty;
  }

  @override
  int get hashCode => Object.hash(index, matches, option, codeLines, dirty);
}

abstract class CodeFindController extends ValueNotifier<CodeFindValue?> {
  factory CodeFindController(CodeLineEditingController controller,
          [CodeFindValue? value]) =>
      _CodeFindControllerImpl(controller, value);

  TextEditingController get findInputController;

  TextEditingController get replaceInputController;

  FocusNode get findInputFocusNode;

  FocusNode get replaceInputFocusNode;

  List<CodeLineSelection>? get allMatchSelections;

  /// Whether what was found is what the text holds now. It is not while the
  /// search after a change is out, and nothing is replaced then.
  bool get isUpToDate;

  CodeLineSelection? get currentMatchSelection;

  /// The selection find has put into the text to show a match, null once it
  /// let go of it. The text's own selection may be another by now; as long as
  /// it is this one, nobody but find has selected it.
  CodeLineSelection? shownMatch;

  /// Looks for [option], in a new session or in the one that runs, with one
  /// search for the pattern and its switches together.
  ///
  /// Unlike [findMode] it neither reads the selection nor moves the keys: a
  /// host with a bar of its own says both.
  void find(CodeFindOption option);

  /// Goes to the next match, or to the one before, round the end of the text,
  /// selects it there and brings it into view, also while the text has the
  /// keys, where [nextMatch] and [previousMatch] leave the selection alone.
  ///
  /// It counts from the match find stands at or, with [fromSelection], from
  /// the caret or the selection of the text. While a search is out the step
  /// waits for what it finds, and [value] says so. One that asks for something
  /// else drops it, and so does another change of the text. [onShown] says
  /// whether it went round the end.
  void step({
    required bool forward,
    bool fromSelection = false,
    ValueChanged<bool>? onShown,
  });

  /// As [step], for the match at [index] or, without one, for the match find
  /// stands at.
  void showMatch({int? index, VoidCallback? onShown});

  /// Has [value] say that a search is out, where one is. After a change of the
  /// text it does not by itself, or a bar would turn with every letter: a host
  /// says it where it has to refuse something until the search is back.
  void showSearching();

  void findMode();

  void replaceMode();

  void focusOnFindInput();

  void focusOnReplaceInput();

  void toggleMode();

  void close();

  void toggleRegex();

  void toggleCaseSensitive();

  void toggleWholeWord();

  void previousMatch();

  void nextMatch();

  void goToMatch(int index);

  void replaceMatch();

  void replaceAllMatches();

  CodeLineSelection? convertMatchToSelection(CodeLineSelection match);
}
