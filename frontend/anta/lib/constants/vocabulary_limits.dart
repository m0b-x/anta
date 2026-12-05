/// The longest name a word list may be given, in characters — the cap the
/// list editor's name field has always had, so no stored name outgrows it.
const int kVocabularyNameMaxLength = 40;

/// The name length from which the list editor shows its counter: a counter
/// from the first letter is noise for a name that rarely nears the cap.
const int kVocabularyNameCounterFrom = 30;

/// The longest term the term sheet lets a person type, in characters. It only
/// stops further typing: a longer term already stored is shown and saved
/// whole.
const int kVocabularyTermMaxLength = 120;

/// The term length from which the term sheet shows its counter.
const int kVocabularyTermCounterFrom = 100;
