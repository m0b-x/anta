import '../models/vocabulary.dart';
import '../models/vocabulary_learning.dart';
import '../models/vocabulary_usage.dart';
import '../services/folder_search_service.dart';
import '../utils/vocabulary_matcher.dart';

/// Synchronous, `await`-free view over the user's vocabularies, published by
/// `VocabularyService` and read by the editor on every keystroke.
///
/// The `CalendarCategories` pattern: the service owns the database, this owns
/// the shape the render/typing path needs. [candidates] is flattened and folded
/// once per publish so matching never allocates per keystroke.
///
/// `VocabularyService.reset()` clears this, so a database switch cannot leak
/// terms from a closed database into the suggestion bar.
class Vocabularies {
  Vocabularies._();

  static List<Vocabulary> _all = const [];
  static List<VocabularyCandidate> _candidates = const [];
  static Map<String, Vocabulary> _byId = const {};

  /// The **enabled** lists with their names folded, folded once per publish
  /// because both resolvers run on the typing path: as written, and [_bare]
  /// — empty when the name is all decoration.
  static List<({Vocabulary vocabulary, String name, String bare})>
  _enabledNames = const [];

  static List<VocabularySection> _sections = const [];

  /// How many times [updateCache] has run. A section's key holds for one
  /// publish, so a holder of a resolved scope compares this to know that
  /// its keys may name other sections now, without comparing the lists.
  static int get publishes => _publishes;
  static int _publishes = 0;

  /// Every section of every enabled list that is not switched off, in the
  /// published order; a section's key is its index here. A section is a
  /// scope (D11), so a switched-off one is left out: it resolves to nothing.
  /// A section under a heading with no label is published — its lines
  /// belong to it, and it can be switched off — but no scope can name it.
  static List<VocabularySection> get sections => _sections;

  /// The section a candidate's [VocabularyCandidate.sectionKey] names, or
  /// null for one this publish does not hold.
  static VocabularySection? sectionByKey(int key) =>
      key >= 0 && key < _sections.length ? _sections[key] : null;

  /// Ordered, including disabled ones — the management page shows everything.
  static List<Vocabulary> get all => _all;

  /// Every term of every **enabled** vocabulary, ordered by vocabulary and then
  /// by the user's own list order. This is the matcher's input.
  static List<VocabularyCandidate> get candidates => _candidates;

  /// Whether the editor has anything to suggest at all. Checked before any
  /// trigger parsing so an install without vocabularies pays nothing.
  static bool get hasCandidates => _candidates.isNotEmpty;

  static Vocabulary? byId(String id) => _byId[id];

  /// The bare folded name of the enabled list [id] — the form both
  /// resolvers also read, folded at publish time ([_bare]) — so a list
  /// "🏋 Legs" and a section "Legs", one scope to `@legs:`, are told to be
  /// one name; [VocabularySection.bareLabel] is a section's. Null for a
  /// list this publish does not offer.
  static String? bareNameOf(String id) {
    for (final entry in _enabledNames) {
      if (entry.vocabulary.id == id) return entry.bare;
    }
    return null;
  }

  /// What was learned of the person's picks, laid out over [candidates] for
  /// the matcher; null while nothing is learned or nothing is published.
  /// Rebuilt by [updateUsage] and by every [updateCache], so a republish
  /// realigns it and no keystroke ever builds it.
  static VocabularyUsage? get usage => _usage;
  static VocabularyUsage? _usage;
  static VocabularyLearning? _learning;

  /// Publishes [learning], the vocabulary service's own: it records each
  /// pick into it and publishes it again.
  static void updateUsage(VocabularyLearning learning) {
    _learning = learning;
    _alignUsage();
  }

  static void _alignUsage() {
    final learning = _learning;
    _usage = learning == null || learning.isEmpty || _candidates.isEmpty
        ? null
        : VocabularyUsage.of([
            for (final candidate in _candidates) candidate.foldedTerm,
          ], learning);
  }

  /// Resolves a ghost placeholder's inner text to a vocabulary, so
  /// `{{exercise}}` scopes its suggestions to the "Exercises" list.
  ///
  /// Folded comparison, with singular/plural tolerance in both directions — a
  /// placeholder is written the way it reads in the sentence, not the way the
  /// list is titled. Disabled vocabularies never resolve. Every list's name
  /// as written is tried before any list's bare name, so a list named
  /// exactly what was typed wins over one that only decorates it.
  static Vocabulary? byName(String name) {
    final folded = normalizeForSearch(name.trim());
    if (folded.isEmpty) return null;

    for (final entry in _enabledNames) {
      if (_namesMatch(folded, entry.name)) return entry.vocabulary;
    }
    for (final entry in _enabledNames) {
      if (_namesMatch(folded, entry.bare)) return entry.vocabulary;
    }
    return null;
  }

  /// Resolves the scope segment of a `@list:query` trigger to the lists and
  /// sections it names; an empty scope when it names none.
  ///
  /// Deliberately looser than [byName]: a token matches on folded **prefix**
  /// (so `@exer:` reaches "Exercises" and `@push:` reaches "Push Day") as well
  /// as the placeholder rule's plural tolerance (so `@exercises:` still reaches
  /// a list titled "Exercise"). A section's label is matched by the same two
  /// rules, so `@legs:` reaches the heading "Legs" in any list; `list/section`
  /// (`@exercises/legs:`) resolves the list part first and looks for the
  /// section only inside those lists. One token matching several lists or
  /// sections is the point — the union is the scope. Disabled lists and
  /// switched-off sections never resolve.
  ///
  /// A token is read whole first, and split at its first `/` only when it
  /// names nothing whole: a name may hold a slash itself ("Legs/Quads",
  /// `;; Push/Pull`) and must stay reachable in full.
  static VocabularyScope scopeForTokens(List<String> tokens) {
    if (tokens.isEmpty || _enabledNames.isEmpty) return const VocabularyScope();

    final ids = <String>{};
    final keys = <int>{};
    for (final token in tokens) {
      final folded = normalizeForSearch(token.trim());
      if (folded.isEmpty) continue;
      // Both run: a list and a section can share the name.
      final namesList = _addLists(folded, ids);
      final namesSection = _addSections(folded, null, keys);
      if (namesList || namesSection) continue;

      final slash = token.indexOf('/');
      if (slash < 0) continue;

      // An empty side names nothing on that side: `exercises/` is the list,
      // `/legs` the section in any list.
      final list = normalizeForSearch(token.substring(0, slash).trim());
      final section = normalizeForSearch(token.substring(slash + 1).trim());
      if (section.isEmpty) {
        if (list.isNotEmpty) _addLists(list, ids);
        continue;
      }
      if (list.isEmpty) {
        _addSections(section, null, keys);
        continue;
      }
      final within = <String>{};
      _addLists(list, within);
      if (within.isNotEmpty) _addSections(section, within, keys);
    }
    if (ids.isEmpty && keys.isEmpty) return const VocabularyScope();
    return VocabularyScope(listIds: ids, sectionKeys: keys);
  }

  /// Resolves a ghost placeholder's inner text to a scope: the list [byName]
  /// finds, else every section whose label it names by the same
  /// exact-or-plural rule — never a prefix, since a placeholder is written
  /// out whole. Null when it names neither, so its text becomes the query.
  ///
  /// `list/section` (`{{exercises/legs}}`) names one section of one list, as
  /// a trigger's token does, each side by this same rule. The text is read
  /// whole first and split at its first `/` only when it names nothing
  /// whole — a name may hold a slash ("Legs/Quads"); an empty side names
  /// nothing, so `{{exercises/}}` and `{{/legs}}` stay queries.
  static VocabularyScope? scopeForPlaceholder(String name) {
    final list = byName(name);
    if (list != null) return VocabularyScope(listIds: {list.id});

    final folded = normalizeForSearch(name.trim());
    if (folded.isEmpty) return null;
    final whole = _placeholderSections(folded, null);
    if (whole != null) return whole;

    final slash = name.indexOf('/');
    if (slash < 0) return null;
    final within = byName(name.substring(0, slash));
    final section = normalizeForSearch(name.substring(slash + 1).trim());
    if (within == null || section.isEmpty) return null;
    return _placeholderSections(section, within.id);
  }

  /// The sections [folded] names by the placeholder's rule, only those of
  /// [listId] when given; null when it names none.
  static VocabularyScope? _placeholderSections(String folded, String? listId) {
    final keys = <int>{
      for (final section in _sections)
        if ((listId == null || section.vocabularyId == listId) &&
            (_namesMatch(folded, section.foldedLabel) ||
                _namesMatch(folded, section.bareLabel)))
          section.key,
    };
    return keys.isEmpty ? null : VocabularyScope(sectionKeys: keys);
  }

  /// Adds the lists [folded] names; whether it named any.
  static bool _addLists(String folded, Set<String> into) {
    var named = false;
    for (final entry in _enabledNames) {
      if (_tokenNames(folded, entry.name) || _tokenNames(folded, entry.bare)) {
        into.add(entry.vocabulary.id);
        named = true;
      }
    }
    return named;
  }

  /// Adds the sections [folded] names, only those of [lists] when given;
  /// whether it named any.
  static bool _addSections(String folded, Set<String>? lists, Set<int> into) {
    var named = false;
    for (final section in _sections) {
      if (lists != null && !lists.contains(section.vocabularyId)) continue;
      if (_tokenNames(folded, section.foldedLabel) ||
          _tokenNames(folded, section.bareLabel)) {
        into.add(section.key);
        named = true;
      }
    }
    return named;
  }

  /// A trigger token's rule: a folded prefix, or the placeholder's.
  static bool _tokenNames(String token, String name) =>
      name.startsWith(token) || _namesMatch(token, name);

  /// Everything before a name's first letter or digit and after its last:
  /// `;; === Back ===` is reached by `@back:`, "🏋️ Exercises" by `@exer:`.
  /// Built once; it runs at publish time only, never on the typing path.
  static final RegExp _decoration = RegExp(
    r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$',
    unicode: true,
  );

  /// A folded name without its [_decoration]; empty when it is nothing else.
  static String _bare(String folded) => folded.replaceAll(_decoration, '');

  static void updateCache(List<Vocabulary> vocabularies) {
    _all = List.unmodifiable(vocabularies);
    _enabledNames = List.unmodifiable([
      for (final vocabulary in vocabularies)
        if (vocabulary.isEnabled)
          if (normalizeForSearch(vocabulary.name.trim()) case final name)
            (vocabulary: vocabulary, name: name, bare: _bare(name)),
    ]);
    _byId = Map.unmodifiable({
      for (final vocabulary in vocabularies) vocabulary.id: vocabulary,
    });

    final candidates = <VocabularyCandidate>[];
    final sections = <VocabularySection>[];
    for (final vocabulary in vocabularies) {
      if (!vocabulary.isEnabled) continue;
      // One folded term is one suggestion. Two rows can hold the same term —
      // a merge adds the term another device added beside the one this device
      // already had (phase record §8) — and the bar would then offer it twice
      // until the list is next saved (A1b review R35). The first row offered
      // wins, so the user's own list order still decides; a row in a
      // switched-off section claims nothing, so a later copy in a live
      // section is the one offered.
      final folded = <String>{};
      // [Vocabulary.suggestibleItems]' rule, walked here because each term
      // carries the section it stands in: headings are never offered, and a
      // switched-off section's lines are not candidates at all.
      VocabularySection? section;
      var off = false;
      for (final item in vocabulary.items) {
        if (item.isComment) {
          off = item.isOff;
          if (off) continue;
          final label = item.text;
          final foldedLabel = normalizeForSearch(label);
          section = VocabularySection(
            key: sections.length,
            vocabularyId: vocabulary.id,
            label: label,
            foldedLabel: foldedLabel,
            bareLabel: _bare(foldedLabel),
          );
          sections.add(section);
          continue;
        }
        if (off) continue;
        final candidate = VocabularyCandidate.of(
          term: item.text,
          keywords: item.keywords,
          vocabularyId: vocabulary.id,
          vocabularyName: vocabulary.name,
          vocabularySortOrder: vocabulary.sortOrder,
          itemSortOrder: item.sortOrder,
          sectionKey: section?.key ?? VocabularyCandidate.noSection,
          sectionLabel: section?.label ?? '',
          byNameOnly: vocabulary.byNameOnly,
        );
        if (!folded.add(candidate.foldedTerm)) continue;
        candidates.add(candidate);
      }
    }
    _candidates = List.unmodifiable(candidates);
    _sections = List.unmodifiable(sections);
    _alignUsage();
    _publishes++;
  }

  /// Everything goes, the learning with the lists: a switched-to database's
  /// bar must not order its terms by another database's picks.
  static void resetCache() {
    _learning = null;
    updateCache(const []);
  }

  /// An empty name matches nothing — a heading with no label, a name that
  /// is all decoration: with `s` and `es` the plural of an empty name, `@s:`
  /// would reach every one of them and bring a by-name-only list out.
  static bool _namesMatch(String a, String b) {
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    return _isPluralOf(a, b) || _isPluralOf(b, a);
  }

  static bool _isPluralOf(String plural, String singular) {
    return plural == '${singular}s' || plural == '${singular}es';
  }
}

/// A heading of an enabled list as a scope can name it, its label folded once
/// per publish. [key] holds for one publish only: it is what a
/// [VocabularyCandidate.sectionKey] points to, renumbered by the next. A
/// heading with no label is a section too — its lines belong to it — but no
/// scope can name it.
class VocabularySection {
  final int key;
  final String vocabularyId;

  /// The label as typed: what is drawn, decoration and all.
  final String label;
  final String foldedLabel;

  /// [foldedLabel] without what stands before its first letter or digit and
  /// after its last, so `;; === Back ===` is named by `back`; empty when the
  /// label is all decoration.
  final String bareLabel;

  const VocabularySection({
    required this.key,
    required this.vocabularyId,
    required this.label,
    required this.foldedLabel,
    required this.bareLabel,
  });
}
