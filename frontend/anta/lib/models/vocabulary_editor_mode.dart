/// The view the vocabulary list editor shows a list in: its sections and
/// terms as rows, or the same lines as text.
///
/// Both are views of one draft — switching carries it across — and the one
/// last used is remembered (`SettingsKeys.vocabularyEditorMode`), since a
/// person who writes their lists as text should not be handed rows on every
/// visit, nor the other way round.
enum VocabularyEditorMode { list, text }
