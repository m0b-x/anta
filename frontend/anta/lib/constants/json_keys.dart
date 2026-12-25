class JsonKeys {
  JsonKeys._();

  static const String id = 'id';
  static const String folderId = 'folderId';
  static const String parentId = 'parentId';
  static const String name = 'name';
  static const String title = 'title';
  static const String content = 'content';
  static const String preview = 'preview';
  static const String contentLength = 'contentLength';
  static const String chunkCount = 'chunkCount';
  static const String isCompressed = 'isCompressed';
  static const String createdAt = 'createdAt';
  static const String updatedAt = 'updatedAt';
  static const String exportedAt = 'exportedAt';
  static const String noteSortOrder = 'noteSortOrder';
  static const String subfolderSortOrder = 'subfolderSortOrder';

  static const String label = 'label';

  /// The account a row is stored under, where an export or the wire's data
  /// names it; an import ignores it ([ownerIdOf]).
  static const String ownerId = 'ownerId';

  /// The owner an imported row is stored under: none, whatever [map] says
  /// under [ownerId] (`docs/cloud-sharing-foundations.md` §8, replacing
  /// readiness D16 A). A backup holds what was its exporter's own, so an
  /// imported row is the importer's own — `owner_id` NULL — and the next
  /// bind gives it the account that binds. Before, the archived uid was
  /// kept, which meant nothing while the database was unbound and, once
  /// rows of another account can be held, could have read as "another
  /// person's": a row never stored by the reader of shared rows must never
  /// look like one.
  static String? ownerIdOf(Map<String, dynamic> map) => null;

  static const String iconCodePoint = 'iconCodePoint';
  static const String iconFontFamily = 'iconFontFamily';
  static const String beforeText = 'beforeText';
  static const String afterText = 'afterText';
  static const String isDefault = 'isDefault';
  static const String isVisible = 'isVisible';
  static const String insertType = 'insertType';
  static const String dateFormat = 'dateFormat';
  static const String category = 'category';

  // Date offset keys
  static const String dateOffset = 'dateOffset';
  static const String days = 'days';
  static const String months = 'months';
  static const String years = 'years';

  // Repeat config keys
  static const String repeatConfig = 'repeatConfig';
  static const String repeatCount = 'repeatCount';
  static const String incrementDate = 'incrementDate';
  static const String dateIncrementDays = 'dateIncrementDays';
  static const String dateIncrementMonths = 'dateIncrementMonths';
  static const String dateIncrementYears = 'dateIncrementYears';
  static const String repeatSeparator = 'repeatSeparator';
  static const String beforeRepeatText = 'beforeRepeatText';
  static const String afterRepeatText = 'afterRepeatText';

  static const String counterId = 'counterId';
  static const String counterStartValue = 'counterStartValue';
  static const String counterStep = 'counterStep';
  static const String counterScope = 'counterScope';
  static const String counterIsPinned = 'isPinned';

  // Counter bindings (per-shortcut multi-counter support)
  static const String counters = 'counters';
  static const String counterOp = 'op';

  // Generator config keys, beside the shortcut's own that it shares
  static const String generatorMiddle = 'middle';
  static const String generatorCount = 'count';
  static const String generatorRepeatEach = 'repeatEach';
  static const String generatorStep = 'step';
  static const String generatorUnit = 'unit';
  static const String generatorBackwards = 'backwards';
  static const String generatorWeekdays = 'weekdays';
  static const String generatorNumberStart = 'numberStart';
  static const String generatorSeparator = 'separator';
  static const String generatorBeforeSeriesText = 'beforeSeriesText';
  static const String generatorAfterSeriesText = 'afterSeriesText';

  static const String wordToNoteIds = 'wordToNoteIds';
  static const String termFrequency = 'termFrequency';

  static const String query = 'query';
  static const String notes = 'notes';
  static const String original = 'original';
  static const String modified = 'modified';
  static const String error = 'error';
  static const String success = 'success';
  static const String data = 'data';
  static const String hasChanges = 'hasChanges';
  static const String type = 'type';
  static const String line = 'line';
}
