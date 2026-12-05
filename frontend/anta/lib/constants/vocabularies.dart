import '../models/vocabulary.dart';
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
  /// because both resolvers run on the typing path.
  static List<({Vocabulary vocabulary, String name})> _enabledNames = const [];

  static List<VocabularySection> _sections = const [];

  /// How many times [updateCache] has run. A section's key holds for one
  /// publish, so a holder of a resolved scope compares this to know that
  /// its keys may name other sections now, without comparing the lists.
  static int get publishes => _publishes;
  static int _publishes = 0;

  /// Every section of every enabled list that is not switched off, in the
  /// published order; a section's key is its index here. A section is a
  /// scope (D11), so a switched-off one is left out: it resolves to nothing.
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

  /// Resolves a ghost placeholder's inner text to a vocabulary, so
  /// `{{exercise}}` scopes its suggestions to the "Exercises" list.
  ///
  /// Folded comparison, with singular/plural tolerance in both directions — a
  /// placeholder is written the way it reads in the sentence, not the way the
  /// list is titled. Disabled vocabularies never resolve.
  static Vocabulary? byName(String name) {
    final folded = normalizeForSearch(name.trim());
    if (folded.isEmpty) return null;

    for (final entry in _enabledNames) {
      if (_namesMatch(folded, entry.name)) return entry.vocabulary;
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
  static VocabularyScope scopeForTokens(List<String> tokens) {
    if (tokens.isEmpty || _enabledNames.isEmpty) return const VocabularyScope();

    final ids = <String>{};
    final keys = <int>{};
    for (final token in tokens) {
      final slash = token.indexOf('/');
      if (slash < 0) {
        final folded = normalizeForSearch(token.trim());
        if (folded.isEmpty) continue;
        _addLists(folded, ids);
        _addSections(folded, null, keys);
        continue;
      }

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
  static VocabularyScope? scopeForPlaceholder(String name) {
    final list = byName(name);
    if (list != null) return VocabularyScope(listIds: {list.id});

    final folded = normalizeForSearch(name.trim());
    if (folded.isEmpty) return null;
    final keys = <int>{
      for (final section in _sections)
        if (_namesMatch(folded, section.foldedLabel)) section.key,
    };
    return keys.isEmpty ? null : VocabularyScope(sectionKeys: keys);
  }

  static void _addLists(String folded, Set<String> into) {
    for (final entry in _enabledNames) {
      final name = entry.name;
      if (name.startsWith(folded) || _namesMatch(folded, name)) {
        into.add(entry.vocabulary.id);
      }
    }
  }

  /// Adds the sections [folded] names, only those of [lists] when given.
  static void _addSections(String folded, Set<String>? lists, Set<int> into) {
    for (final section in _sections) {
      if (lists != null && !lists.contains(section.vocabularyId)) continue;
      final label = section.foldedLabel;
      if (label.startsWith(folded) || _namesMatch(folded, label)) {
        into.add(section.key);
      }
    }
  }

  static void updateCache(List<Vocabulary> vocabularies) {
    _all = List.unmodifiable(vocabularies);
    _enabledNames = List.unmodifiable([
      for (final vocabulary in vocabularies)
        if (vocabulary.isEnabled)
          (
            vocabulary: vocabulary,
            name: normalizeForSearch(vocabulary.name.trim()),
          ),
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
      // until the list is next saved (A1b review R35). The first row wins, so
      // the user's own list order still decides.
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
          section = VocabularySection(
            key: sections.length,
            vocabularyId: vocabulary.id,
            label: label,
            foldedLabel: normalizeForSearch(label),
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
    _publishes++;
  }

  static void resetCache() => updateCache(const []);

  static bool _namesMatch(String a, String b) {
    if (a == b) return true;
    return _isPluralOf(a, b) || _isPluralOf(b, a);
  }

  static bool _isPluralOf(String plural, String singular) {
    return plural == '${singular}s' || plural == '${singular}es';
  }
}

/// A heading of an enabled list as a scope can name it, its label folded once
/// per publish. [key] holds for one publish only: it is what a
/// [VocabularyCandidate.sectionKey] points to, renumbered by the next.
class VocabularySection {
  final int key;
  final String vocabularyId;
  final String label;
  final String foldedLabel;

  const VocabularySection({
    required this.key,
    required this.vocabularyId,
    required this.label,
    required this.foldedLabel,
  });
}
