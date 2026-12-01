/// The words of a title that say nothing about its category — articles,
/// prepositions, conjunctions and pronouns of the three languages the app
/// speaks, as `normalizeForSearch` folds them (lowercase, no diacritics).
///
/// A learned model needs them named: with a handful of events, "cu" seen
/// twice under one category looks as decisive as "dentist". Deliberately
/// short of words that are also names of things in another of the three
/// languages — "ai", "it", "mai" (the month) and "pe" stay content.
const Set<String> kTitleStopWords = {
  // English
  'an', 'the', 'and', 'or', 'of', 'to', 'in', 'on', 'at', 'for', 'with',
  'by', 'from', 'is', 'be', 'as', 'my', 'me', 'we', 'our', 'your', 'his',
  'her', 'their', 'this', 'that', 'are', 'was', 'not', 'no', 'up', 'vs',
  // German
  'der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem',
  'einer', 'und', 'oder', 'mit', 'von', 'vom', 'zu', 'zum', 'zur', 'im',
  'am', 'auf', 'aus', 'bei', 'beim', 'fur', 'nach', 'uber', 'um', 'bis',
  'ist', 'es', 'ich', 'wir', 'mein', 'meine', 'nicht',
  // Romanian
  'si', 'sau', 'de', 'la', 'cu', 'din', 'pentru', 'un', 'una', 'unei',
  'unui', 'al', 'ale', 'lui', 'ei', 'lor', 'meu', 'mea', 'mei', 'mele',
  'cel', 'cea', 'cei', 'cele', 'ca', 'sa', 'se', 'nu', 'este', 'ii', 'il',
  'ne', 'va', 'prin', 'spre', 'despre', 'pana', 'dupa', 'fara', 'intre',
  'sub', 'peste',
};
