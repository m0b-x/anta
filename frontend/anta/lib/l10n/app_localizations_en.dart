// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ANTA';

  @override
  String get calendar => 'Calendar';

  @override
  String get calendarDesc => 'Plan gym sessions and events';

  @override
  String get calendarNoEventsForDay => 'No events for this day';

  @override
  String get addEvent => 'Add event';

  @override
  String get eventTitle => 'Title';

  @override
  String get eventAllDay => 'All day';

  @override
  String get eventStartTime => 'Start time';

  @override
  String get eventEndTime => 'End time';

  @override
  String get eventEndTimeNone => 'No end time';

  @override
  String get eventCrossesMidnight => 'Ends next day';

  @override
  String get calendarFormatMonth => 'Month';

  @override
  String get calendarFormatTwoWeeks => '2 weeks';

  @override
  String get calendarFormatWeek => 'Week';

  @override
  String get calendarFiltersTitle => 'Filters';

  @override
  String get calendarFilterSavedFilter => 'Saved filter';

  @override
  String get calendarFilterSavedNone => 'None';

  @override
  String get calendarFilterSectionEvents => 'Events';

  @override
  String get calendarFilterCategoriesAll => 'All';

  @override
  String get calendarFilterOnlyShowAny => 'Everything';

  @override
  String get calendarFilterSectionAlsoShow => 'Also show';

  @override
  String get calendarFilterReset => 'Reset filters';

  @override
  String get filterPresetNone => 'No filter';

  @override
  String get calendarFilterRepeat => 'Repeat';

  @override
  String get calendarFilterTiming => 'Time of day';

  @override
  String get calendarFilterTimed => 'Timed';

  @override
  String get calendarFilterOnlyShow => 'Only show';

  @override
  String get calendarFilterTracked => 'Tracked';

  @override
  String get calendarFilterHideEnded => 'Not ended';

  @override
  String get calendarFilterWithDescription => 'With description';

  @override
  String get calendarFilterWithMoney => 'With money';

  @override
  String get calendarFilterCounted => 'Counted';

  @override
  String get calendarFilterMoneyLayer => 'Money';

  @override
  String calendarFilterLayerHidden(String layer) {
    return 'Without $layer';
  }

  @override
  String get calendarFilterPanelShowsAll => 'All events in the day panel';

  @override
  String get calendarFilterShowsEverything => 'Shows everything';

  @override
  String get calendarFilterNoCategories => 'No categories';

  @override
  String get filterPresetsTitle => 'Saved filters';

  @override
  String get filterPresetSearchHint => 'Search saved filters';

  @override
  String get filterPresetNoMatches => 'No saved filter matches your search';

  @override
  String get filterPresetSave => 'Save filter';

  @override
  String filterPresetSaved(String name) {
    return 'Saved as \"$name\"';
  }

  @override
  String get filterPresetSaveCurrent => 'Save the current filter';

  @override
  String get filterPresetName => 'Name';

  @override
  String get filterPresetRename => 'Rename';

  @override
  String get filterPresetUpdate => 'Update to current filter';

  @override
  String filterPresetUpdateNamed(String name) {
    return 'Update \"$name\"';
  }

  @override
  String get filterPresetUpdateSaved => 'Update saved filter';

  @override
  String filterPresetUpdated(String name) {
    return 'Updated \"$name\"';
  }

  @override
  String get filterPresetSaveAsNew => 'Save as new filter';

  @override
  String get filterPresetDelete => 'Delete saved filter';

  @override
  String filterPresetDeleteConfirm(String name) {
    return 'Delete \"$name\"? The events it hides are untouched.';
  }

  @override
  String get filterPresetActions => 'Saved filter options';

  @override
  String filterPresetLimitReached(int count) {
    return 'You can save up to $count filters';
  }

  @override
  String get filterPresetReorder => 'Drag to reorder';

  @override
  String get filterCalendar => 'Filter calendar';

  @override
  String get filterOverview => 'Filter overview';

  @override
  String get goToToday => 'Go to today';

  @override
  String get apply => 'Apply';

  @override
  String get dayBarWeekend => 'Weekend';

  @override
  String get dayBarPublicHoliday => 'Public holiday';

  @override
  String calendarRailMarkMissedLabel(String title) {
    return '$title, missed';
  }

  @override
  String get publicHolidayNewYear => 'New Year\'s Day';

  @override
  String get publicHolidayLabourDay => 'Labour Day';

  @override
  String get publicHolidayChristmasDay => 'Christmas Day';

  @override
  String get publicHolidaySecondChristmasDay => 'Second Day of Christmas';

  @override
  String get publicHolidayEpiphany => 'Epiphany';

  @override
  String get publicHolidayGoodFriday => 'Good Friday';

  @override
  String get publicHolidayEasterSunday => 'Easter Sunday';

  @override
  String get publicHolidayEasterMonday => 'Easter Monday';

  @override
  String get publicHolidayAscension => 'Ascension Day';

  @override
  String get publicHolidayPentecost => 'Pentecost';

  @override
  String get publicHolidayWhitMonday => 'Whit Monday';

  @override
  String get publicHolidayAssumption => 'Assumption of Mary';

  @override
  String get publicHolidayAllSaints => 'All Saints\' Day';

  @override
  String get publicHolidayChristmasEve => 'Christmas Eve';

  @override
  String get publicHolidayNewYearsEve => 'New Year\'s Eve';

  @override
  String get publicHolidayUnificationDay =>
      'Union of the Romanian Principalities Day';

  @override
  String get publicHolidayChildrensDay => 'Children\'s Day';

  @override
  String get publicHolidayStAndrewDay => 'Saint Andrew\'s Day';

  @override
  String get publicHolidayNationalDayRomania => 'Romanian National Day';

  @override
  String get publicHolidayDayAfterNewYear => 'Day after New Year\'s Day';

  @override
  String get publicHolidayStJohnTheBaptist => 'St John the Baptist';

  @override
  String get publicHolidayMartinLutherKingDay => 'Martin Luther King Jr. Day';

  @override
  String get publicHolidayPresidentsDay => 'Presidents\' Day';

  @override
  String get publicHolidayMemorialDay => 'Memorial Day';

  @override
  String get publicHolidayJuneteenth => 'Juneteenth';

  @override
  String get publicHolidayIndependenceDay => 'Independence Day';

  @override
  String get publicHolidayLaborDayUnitedStates => 'Labor Day';

  @override
  String get publicHolidayColumbusDay => 'Columbus Day';

  @override
  String get publicHolidayVeteransDay => 'Veterans Day';

  @override
  String get publicHolidayThanksgiving => 'Thanksgiving';

  @override
  String get publicHolidayEarlyMayBankHoliday => 'Early May Bank Holiday';

  @override
  String get publicHolidaySpringBankHoliday => 'Spring Bank Holiday';

  @override
  String get publicHolidaySummerBankHoliday => 'Summer Bank Holiday';

  @override
  String get publicHolidayGermanUnityDay => 'German Unity Day';

  @override
  String get publicHolidayEuropeDay => 'Europe Day';

  @override
  String get holidayProfileTitle => 'Holiday set';

  @override
  String get holidayProfileGeneric => 'Christian (Western)';

  @override
  String get holidayProfileRomania => 'Romania';

  @override
  String get holidayProfileUnitedStates => 'United States';

  @override
  String get holidayProfileUnitedKingdom => 'United Kingdom';

  @override
  String get holidayProfileGermany => 'Germany';

  @override
  String get holidayProfileEurope => 'Europe';

  @override
  String get holidayProfileNone => 'None';

  @override
  String get removeHoliday => 'Remove holiday';

  @override
  String removeHolidayConfirm(String holiday) {
    return 'Remove \"$holiday\" for this date? You can restore it anytime from Calendar Settings.';
  }

  @override
  String get holidayRemoved => 'Holiday removed';

  @override
  String get removedHolidays => 'Removed holidays';

  @override
  String get removedHolidaysEmpty => 'No holidays removed';

  @override
  String get holidayRestore => 'Restore';

  @override
  String get holidayRestored => 'Holiday restored';

  @override
  String get holidayRestoreFailed => 'Couldn\'t restore the holiday';

  @override
  String get holidayProfileSwitchFailed => 'Couldn\'t switch the holiday set';

  @override
  String get eventCategoryGym => 'Gym';

  @override
  String get eventCategoryCardio => 'Cardio';

  @override
  String get eventCategoryRest => 'Rest';

  @override
  String get eventCategoryHoliday => 'Holiday';

  @override
  String get eventCategoryCompetition => 'Competition';

  @override
  String get eventCategoryMeasurement => 'Measurement';

  @override
  String get eventCategoryMobility => 'Mobility';

  @override
  String get eventCategoryBirthday => 'Birthday';

  @override
  String get eventCategoryOther => 'Other';

  @override
  String get calendarCategories => 'Categories';

  @override
  String get calendarCategoriesDesc => 'Create and customize event categories';

  @override
  String get createCategory => 'Create category';

  @override
  String get editCategory => 'Edit category';

  @override
  String get categoryName => 'Name';

  @override
  String get categoryNameHint => 'e.g. Stretching';

  @override
  String get categoryDefault => 'Built-in category';

  @override
  String get deleteCategory => 'Delete category';

  @override
  String get categoryDeleted => 'Category deleted';

  @override
  String get categorySaveFailed => 'Couldn\'t save the category';

  @override
  String get categoryChangeFailed => 'Couldn\'t save the change';

  @override
  String categoryEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events',
      one: '1 event',
      zero: 'No events',
    );
    return '$_temp0';
  }

  @override
  String get searchCategories => 'Search categories';

  @override
  String get noCategoriesMatch => 'No categories match';

  @override
  String createCategoryNamed(String name) {
    return 'Create \"$name\"';
  }

  @override
  String get categoryHidden => 'Hidden';

  @override
  String categoryNameExists(String name) {
    return '\"$name\" already exists';
  }

  @override
  String categoryNameExistsHidden(String name) {
    return '\"$name\" already exists but is hidden';
  }

  @override
  String get categoriesAllSelected => 'All categories';

  @override
  String categoriesNSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
      zero: 'No categories',
    );
    return '$_temp0';
  }

  @override
  String categoriesMore(int count) {
    return '+$count more';
  }

  @override
  String get categoriesSelectAll => 'Select all';

  @override
  String get categoriesSelectNone => 'Select none';

  @override
  String get sortCategoriesAlphabetically => 'Sort A–Z';

  @override
  String get categorySortConfirmTitle => 'Sort categories A–Z?';

  @override
  String get categorySortConfirmBody => 'Your own order is replaced.';

  @override
  String get sort => 'Sort';

  @override
  String get moveToTop => 'Move to top';

  @override
  String get vocabularySection => 'Autocomplete';

  @override
  String get vocabularySuggestionsDismiss => 'Hide suggestions';

  @override
  String get vocabularyTriggerLabel => 'Trigger character';

  @override
  String get vocabularies => 'Word lists';

  @override
  String get vocabulariesEmpty =>
      'Create one to get suggestions for the things you write often — exercises, meals, clients.';

  @override
  String get createVocabulary => 'New list';

  @override
  String get editVocabulary => 'Edit list';

  @override
  String get vocabularyName => 'List name';

  @override
  String get vocabularyEnabled => 'Use for suggestions';

  @override
  String get vocabularyTerms => 'Terms';

  @override
  String get vocabularyTermsHint =>
      'One per line:\nBench Press\nDeadlift\n\n;; Legs\nSquat';

  @override
  String vocabularyTermCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count terms',
      one: '1 term',
      zero: 'No terms',
    );
    return '$_temp0';
  }

  @override
  String get deleteVocabulary => 'Delete list';

  @override
  String deleteVocabularyConfirm(String name) {
    return 'Delete \"$name\"? Notes you already wrote keep their text.';
  }

  @override
  String get vocabularyDeleted => 'List deleted';

  @override
  String get vocabularyByNameOnly => 'Only by name';

  @override
  String get vocabularyEditAs => 'Edit as';

  @override
  String get vocabularyViewList => 'List';

  @override
  String get vocabularyViewText => 'Text';

  @override
  String get vocabularyAddTerm => 'Add term';

  @override
  String vocabularyAddTermTo(String section) {
    return 'Add to $section';
  }

  @override
  String get vocabularyNewTerm => 'New term';

  @override
  String get vocabularyTermExists => 'Already in the list';

  @override
  String get vocabularyAddSection => 'Add section';

  @override
  String get vocabularyNewSection => 'New section';

  @override
  String get vocabularySectionName => 'Section name';

  @override
  String get vocabularySectionExists => 'A section with this name exists';

  @override
  String get vocabularyRenameSection => 'Rename section';

  @override
  String get vocabularySectionActions => 'Section actions';

  @override
  String get vocabularyListActions => 'List actions';

  @override
  String get vocabularyOff => 'Off';

  @override
  String get vocabularySwitchOff => 'Switch off';

  @override
  String get vocabularySwitchOn => 'Switch on';

  @override
  String get vocabularyMoveUp => 'Move up';

  @override
  String get vocabularyMoveDown => 'Move down';

  @override
  String get vocabularyDeleteHeading => 'Delete heading only';

  @override
  String get vocabularyDeleteSection => 'Delete section and terms';

  @override
  String vocabularyDeleteSectionConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete \"$name\" and its $count terms?',
      one: 'Delete \"$name\" and its term?',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyEditTerm => 'Edit term';

  @override
  String get vocabularyTermHint => 'Term';

  @override
  String get vocabularyKeywordsHint => 'Keywords';

  @override
  String get vocabularySectionLabel => 'Section';

  @override
  String get vocabularyNoSection => 'None';

  @override
  String get vocabularyDeleteTerm => 'Delete term';

  @override
  String get vocabularyDone => 'Done';

  @override
  String vocabularyReorderTerm(String term) {
    return 'Reorder $term';
  }

  @override
  String vocabularyReorderList(String name) {
    return 'Reorder $name';
  }

  @override
  String vocabularySectionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sections',
      one: '1 section',
    );
    return '$_temp0';
  }

  @override
  String get vocabularySaveFailed => 'Couldn\'t save the list';

  @override
  String get vocabulariesEmptyTitle => 'No word lists';

  @override
  String get vocabularySuggestTerms => 'Suggest terms';

  @override
  String vocabularySuggestWithoutTrigger(String trigger) {
    return 'Suggest without $trigger';
  }

  @override
  String get vocabularyShownCount => 'Suggestions shown';

  @override
  String get vocabularySpaceAfter => 'Space after a term';

  @override
  String get vocabularyMatching => 'Matching';

  @override
  String get vocabularyMatchingStarts => 'Word starts';

  @override
  String get vocabularyMatchingSmart => 'Smart';

  @override
  String get vocabularyMatchingLoose => 'Loose';

  @override
  String get vocabularyOrder => 'Order';

  @override
  String get vocabularyOrderListed => 'As listed';

  @override
  String get vocabularyOrderMostUsed => 'Most used';

  @override
  String get vocabularyForgetUsage => 'Forget most used';

  @override
  String get vocabularyForgetUsageConfirm =>
      'Forget which terms you pick most? The order goes back to your lists.';

  @override
  String get vocabularySectionSuggestions => 'Suggestions';

  @override
  String get vocabularySectionRanking => 'Ranking';

  @override
  String get vocabularySectionLists => 'Lists';

  @override
  String vocabularyTryHint(String trigger) {
    return 'Try it: type $trigger and a few letters';
  }

  @override
  String get vocabularyTryClear => 'Clear';

  @override
  String get vocabularyOptions => 'Autocomplete options';

  @override
  String get calendarEventsSection => 'Events';

  @override
  String get eventDescriptionLimit => 'Description length';

  @override
  String eventDescriptionLimitDesc(int count) {
    return 'Allow up to $count characters in an event description.';
  }

  @override
  String get calendarSuggestCategory => 'Suggest a category';

  @override
  String get calendarSuggestCategoryDesc =>
      'Offer a category for a new event from its title, learned from your own events';

  @override
  String get calendarWheelSetsDate => 'Date wheel sets the date';

  @override
  String get calendarWheelSetsDateMac => '“Pick a date” sets the date';

  @override
  String get calendarWheelSetsDateDesc =>
      'A date picked on the wheel is set at once, without returning to the month';

  @override
  String get calendarWheelSetsDateDescMac =>
      'A date picked in “Pick a date” is set at once, without returning to the month';

  @override
  String eventDescriptionCount(int count, int limit) {
    return '$count / $limit';
  }

  @override
  String eventDescriptionTooLong(int limit) {
    return 'The description is over the $limit character limit. Shorten it or raise the limit in calendar settings.';
  }

  @override
  String get eventPerOccurrenceDescriptions => 'Separate description per day';

  @override
  String get eventDescriptionScopeAllDays => 'All days';

  @override
  String get eventDescriptionScopeThisDay => 'This day';

  @override
  String get eventDescriptionScopeAllDaysHint =>
      'Editing the description every day starts from.';

  @override
  String get eventDescriptionScopeThisDayHint =>
      'Editing this day only. Other days keep the shared description.';

  @override
  String get eventDescriptionResetDay =>
      'Reset this day to the shared description';

  @override
  String get deleteAllEvents => 'Delete all events';

  @override
  String get deleteAllEventsDesc =>
      'Permanently remove every event you created. Holidays are kept.';

  @override
  String get deleteAllEventsConfirm =>
      'Delete all your events? Public holidays aren\'t affected. This can\'t be undone.';

  @override
  String get noEventsToDelete => 'No events to delete';

  @override
  String get allEventsDeleted => 'All events deleted';

  @override
  String get recurrence => 'Repeats';

  @override
  String get recurrenceNone => 'Once';

  @override
  String get recurrenceDaily => 'Daily';

  @override
  String get recurrenceWeekly => 'Weekly';

  @override
  String get recurrenceMonthly => 'Monthly';

  @override
  String get recurrenceYearly => 'Yearly';

  @override
  String get editEvent => 'Edit event';

  @override
  String get deleteEvent => 'Delete event';

  @override
  String deleteEventConfirm(String title) {
    return 'Delete \"$title\"? This cannot be undone.';
  }

  @override
  String get iconLabel => 'Icon';

  @override
  String get iconCustom => 'Custom icon';

  @override
  String get pickIcon => 'Choose icon';

  @override
  String get resetToDefault => 'Reset to default';

  @override
  String get eventDate => 'Start date';

  @override
  String get recurrenceWorkdays => 'Workdays';

  @override
  String get recurrenceWeekends => 'Weekends';

  @override
  String get recurrenceHolidaysOnly => 'Public holidays only';

  @override
  String recurrenceEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count days',
      one: 'Daily',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks',
      one: 'Weekly',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryWeeksOn(int count, String days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks · $days',
      one: 'Weekly · $days',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count months',
      one: 'Monthly',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count years',
      one: 'Yearly',
    );
    return '$_temp0';
  }

  @override
  String get recurrenceIntervalLabel => 'Repeat every';

  @override
  String get recurrenceIntervalDecrement => 'More frequent';

  @override
  String get recurrenceIntervalIncrement => 'Less frequent';

  @override
  String recurrenceUnitDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'weeks',
      one: 'week',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'months',
      one: 'month',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'years',
      one: 'year',
    );
    return '$_temp0';
  }

  @override
  String get weeklyDaysHint => 'Pick at least one weekday';

  @override
  String get recurrenceScopeLabel => 'Occurrences';

  @override
  String get recurrenceScopeAlways => 'Always';

  @override
  String get recurrenceScopeEveryYear => 'Every year';

  @override
  String recurrenceScopeAlwaysSuffix(String rule) {
    return '$rule · also before';
  }

  @override
  String get eventTrackPresence => 'Track presence';

  @override
  String get eventAssumePresent => 'Assume present';

  @override
  String get eventAssumeAbsent => 'Assume absent';

  @override
  String get eventAssumeAbsentFrom => 'Absent from';

  @override
  String get eventAssumeAbsentFromStart => 'Start of event';

  @override
  String get eventShowInDayRail => 'Day rail';

  @override
  String get eventShowInDayRailAuto => 'Auto';

  @override
  String get eventShowInDayRailAlways => 'Always';

  @override
  String get eventShowInDayRailNever => 'Never';

  @override
  String get eventPresencePresent => 'Present';

  @override
  String get eventPresenceMissed => 'Missed';

  @override
  String get eventMarkMissed => 'Mark as missed';

  @override
  String get eventMarkPresent => 'Mark as present';

  @override
  String get eventCountOccurrences => 'Count occurrences';

  @override
  String get eventCountStyleNumbered => 'Count from 1';

  @override
  String get eventCountStyleElapsed => 'Count from 0';

  @override
  String eventNumberedDays(int count) {
    return 'Day $count';
  }

  @override
  String eventNumberedWeeks(int count) {
    return 'Week $count';
  }

  @override
  String eventNumberedMonths(int count) {
    return 'Month $count';
  }

  @override
  String eventNumberedYears(int count) {
    return 'Year $count';
  }

  @override
  String eventElapsedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String eventElapsedWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String eventElapsedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String eventElapsedYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years',
      one: '1 year',
    );
    return '$_temp0';
  }

  @override
  String get datePickerSingleTitle => 'Pick a date';

  @override
  String get datePickerMultiTitle => 'Pick dates';

  @override
  String get datePickerCountOne => 'One date';

  @override
  String get datePickerCountSeveral => 'Several dates';

  @override
  String get monthYearPickerTitle => 'Pick a date';

  @override
  String get monthYearPickerTypedEntry => 'Type the date';

  @override
  String get monthYearPickerFieldLabel => 'Date';

  @override
  String get monthYearPickerFieldHint => '15/08/2026';

  @override
  String get monthYearPickerInvalid => 'Type a date, like 15/08/2026';

  @override
  String monthYearPickerRange(String first, String last) {
    return 'Choose a year between $first and $last';
  }

  @override
  String get fastingSectionTitle => 'Religious fasting';

  @override
  String get fastingSectionDesc =>
      'Computed fasting periods with each day\'s rule, shown on the grid and in the day panel';

  @override
  String get fastingTraditionOrthodox => 'Orthodox';

  @override
  String get fastingTraditionCatholic => 'Catholic';

  @override
  String get fastingTraditionMuslim => 'Muslim';

  @override
  String get fastingTraditionJewish => 'Jewish';

  @override
  String get fastingTraditionOrthodoxKeywords =>
      'orthodox, orthodoxe, ortodox, fasting, church';

  @override
  String get fastingTraditionCatholicKeywords =>
      'catholic, katholisch, catolic, roman catholic, church';

  @override
  String get fastingTraditionMuslimKeywords =>
      'muslim, muslimisch, musulman, islamic, mosque';

  @override
  String get fastingTraditionJewishKeywords =>
      'jewish, judisch, evreiesc, synagogue, hebrew';

  @override
  String get fastingGreatLent => 'Great Lent';

  @override
  String get fastingApostlesFast => 'Apostles\' Fast';

  @override
  String get fastingDormitionFast => 'Dormition Fast';

  @override
  String get fastingNativityFast => 'Nativity Fast';

  @override
  String get fastingWeekdayFast => 'Wednesday/Friday fast';

  @override
  String get fastingCheesefareWeek => 'Cheesefare Week';

  @override
  String get fastingEveOfTheophany => 'Eve of Theophany';

  @override
  String get fastingBeheadingOfStJohn => 'Beheading of St John';

  @override
  String get fastingExaltationOfCross => 'Exaltation of the Cross';

  @override
  String get fastingLent => 'Lent';

  @override
  String get fastingAshWednesday => 'Ash Wednesday';

  @override
  String get fastingGoodFriday => 'Good Friday';

  @override
  String get fastingFridayAbstinence => 'Friday abstinence';

  @override
  String get fastingAdvent => 'Advent';

  @override
  String get fastingRamadan => 'Ramadan';

  @override
  String get fastingDayOfArafah => 'Day of Arafah';

  @override
  String get fastingAshura => 'Ashura';

  @override
  String get fastingYomKippur => 'Yom Kippur';

  @override
  String get fastingTishaBAv => 'Tisha B\'Av';

  @override
  String get fastingGedaliah => 'Fast of Gedaliah';

  @override
  String get fastingTenthOfTevet => 'Tenth of Tevet';

  @override
  String get fastingSeventeenthOfTammuz => 'Seventeenth of Tammuz';

  @override
  String get fastingEstherFast => 'Fast of Esther';

  @override
  String get fastingGreatLentKeywords =>
      'lent, great lent, easter fast, post, postul mare, fastenzeit';

  @override
  String get fastingLentKeywords =>
      'fastenzeit, postul mare, lenten season, easter fast, penance';

  @override
  String get fastingAdventKeywords =>
      'advent, christmas fast, pre-christmas, waiting season';

  @override
  String get fastingRamadanKeywords =>
      'ramadan, ramazan, muslim fast, islamic month, fasting month';

  @override
  String get fastingNativityFastKeywords =>
      'nativity fast, christmas fast, weihnachtsfasten, postul craciunului, advent';

  @override
  String get fastingDormitionFastKeywords =>
      'dormition fast, assumption fast, august fast, entschlafungsfasten, postul adormirii';

  @override
  String get fastingApostlesFastKeywords =>
      'apostles fast, peter and paul fast, apostelfasten, postul sfintilor apostoli';

  @override
  String get fastingWeekdayFastKeywords =>
      'wednesday, friday, weekly fast, miercuri, vineri, mittwoch, freitag';

  @override
  String get fastingRegimeStrict => 'Strict fast';

  @override
  String get fastingRegimeOil => 'Wine and oil allowed';

  @override
  String get fastingRegimeFish => 'Fish allowed';

  @override
  String get fastingRegimeDairy => 'Dairy and eggs allowed';

  @override
  String get fastingRegimePenitential => 'Day of penance';

  @override
  String get fastingRegimeDaylight => 'Fast from dawn to sunset';

  @override
  String get fastingRegimeFull => 'Total fast';

  @override
  String get fastingStyleTitle => 'Show on the grid';

  @override
  String get fastingStyleTint => 'Subtle tint';

  @override
  String get fastingStyleBar => 'Day bar';

  @override
  String get fastingStyleStrong => 'Bold day number';

  @override
  String get fastingStyleNone => 'Day panel only';

  @override
  String get fastingOrthodoxGreatFasts => 'Multi-day fasts';

  @override
  String get fastingOrthodoxGreatFastsDesc =>
      'Great Lent, Nativity, Apostles\', Dormition, strict single days';

  @override
  String get fastingWeekdayDaysTitle => 'Weekly fast days';

  @override
  String get fastingWeekdayDaysDesc =>
      'Pick the days you keep — many fast only on Wednesday and Friday';

  @override
  String get fastingPlacementTitle => 'Order in the day panel';

  @override
  String get fastingPlacementFirst => 'First';

  @override
  String get fastingPlacementBeforeHolidays => 'After events';

  @override
  String get fastingPlacementAfterHolidays => 'After holidays';

  @override
  String get fastingPlacementLast => 'Last';

  @override
  String get fastingColorDefault => 'Default color';

  @override
  String get fastingIconDefault => 'Default icon';

  @override
  String get fastingPreviewLabel => 'Preview';

  @override
  String get fastingTitleOverrideLabel => 'Custom title';

  @override
  String get fastingDescriptionLabel => 'Description';

  @override
  String get fastingDescriptionHint =>
      'Shown under the rule — markdown works here';

  @override
  String get fastingScheduleAllYear => 'All year';

  @override
  String get fastingScheduleNoDays => 'No weekly days';

  @override
  String get fastingScheduleNoMonths => 'No months kept';

  @override
  String get fastingMonthsTitle => 'Months you keep';

  @override
  String get fastingMonthsDesc => 'A month you turn off is never marked';

  @override
  String fastingMonthsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String get fastingWeekdayScopeTitle => 'Weekdays apply to';

  @override
  String get fastingWeekdayScopeHintWeekly =>
      'Multi-day fasts still mark every one of their days';

  @override
  String get fastingWeekdayScopeHintAll => 'A day you turn off is never marked';

  @override
  String get fastingWeekdayScopeWeekly => 'Weekly fast only';

  @override
  String get fastingWeekdayScopeAll => 'All fasts';

  @override
  String get fastingExceptionsSkipTitle => 'Dates I don\'t fast';

  @override
  String get fastingExceptionsSkipHint =>
      'Never marked, whatever the calendar says';

  @override
  String get fastingExceptionsForceTitle => 'Extra fast days';

  @override
  String get fastingExceptionsForceHint =>
      'Always marked, even outside your practice';

  @override
  String fastingExceptionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exceptions',
      one: '1 exception',
    );
    return '$_temp0';
  }

  @override
  String get fastingExceptionsFull => 'Limit reached';

  @override
  String get fastingAddDates => 'Add dates';

  @override
  String get fastingPersonalFast => 'Personal fast';

  @override
  String get selectNone => 'None';

  @override
  String get eventSectionWhen => 'When';

  @override
  String get eventSectionDetails => 'Details';

  @override
  String datePickerSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dates selected',
      one: '1 date selected',
      zero: 'No dates selected',
    );
    return '$_temp0';
  }

  @override
  String get datePickerClear => 'Clear';

  @override
  String get datePickerToday => 'Today';

  @override
  String get datePickerBusyDay => 'Already has events';

  @override
  String get eventDescriptionPreviewOn => 'Show rendered description';

  @override
  String get eventDescriptionPreviewOff => 'Edit description';

  @override
  String get eventHasDescription => 'Has notes';

  @override
  String get eventDetailsTitle => 'Event';

  @override
  String get eventTime => 'Time';

  @override
  String get eventDetailsNext => 'Next occurrence';

  @override
  String eventDetailsThen(String dates) {
    return 'then $dates';
  }

  @override
  String get eventPresence => 'Presence';

  @override
  String get eventDetailsNoOccurrences => 'No upcoming occurrences';

  @override
  String get eventAppearance => 'Icon & color';

  @override
  String get eventColor => 'Color';

  @override
  String get eventColorCustomTitle => 'Custom color';

  @override
  String get select => 'Select';

  @override
  String get eventTintIcon => 'Tint icon with color';

  @override
  String get eventPriority => 'Priority';

  @override
  String get eventPriorityLowest => 'Lowest';

  @override
  String get eventPriorityLow => 'Low';

  @override
  String get eventPriorityNormal => 'Normal';

  @override
  String get eventPriorityHigh => 'High';

  @override
  String get eventPriorityHighest => 'Highest';

  @override
  String get eventAddDate => 'Add date';

  @override
  String get eventRemoveDate => 'Remove date';

  @override
  String recurrenceSpecificDates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dates',
      one: 'One date',
    );
    return '$_temp0';
  }

  @override
  String get eventDescription => 'Description';

  @override
  String get eventDescriptionEdit => 'Edit description';

  @override
  String get eventDescriptionAdd => 'Add description';

  @override
  String get eventDescriptionExpand => 'Open full editor';

  @override
  String get eventDescriptionDone => 'Done';

  @override
  String get eventDescriptionAppliesAllOccurrences =>
      'Applies to every occurrence';

  @override
  String get eventDescriptionTickAllOccurrences =>
      'Ticking here would apply to every occurrence. Turn on per-day descriptions to tick just this one.';

  @override
  String get eventLinkedNote => 'Linked note';

  @override
  String get eventLinkedNoteMissing => 'Linked note no longer exists';

  @override
  String get eventNoLongerExists => 'Event no longer exists';

  @override
  String get eventOpenLinkedNote => 'Open linked note';

  @override
  String get eventRemoveNoteLink => 'Remove link';

  @override
  String get iconGroupStrength => 'Strength';

  @override
  String get iconGroupCardio => 'Cardio';

  @override
  String get iconGroupSports => 'Sports';

  @override
  String get iconGroupRecovery => 'Recovery';

  @override
  String get iconGroupBody => 'Body & nutrition';

  @override
  String get iconGroupMeasurement => 'Measurement';

  @override
  String get iconGroupAchievements => 'Achievements';

  @override
  String get iconGroupTravel => 'Travel';

  @override
  String get iconGroupTime => 'Time';

  @override
  String get iconGroupGeneric => 'Other';

  @override
  String get iconGroupWork => 'Work';

  @override
  String get iconGroupEducation => 'Education';

  @override
  String get iconGroupHealth => 'Health';

  @override
  String get iconGroupHome => 'Home';

  @override
  String get iconGroupFinance => 'Finance';

  @override
  String get iconGroupFoodDrink => 'Food & drink';

  @override
  String get iconGroupTransport => 'Transport';

  @override
  String get iconGroupEntertainment => 'Entertainment';

  @override
  String get iconGroupPeople => 'People';

  @override
  String get iconGroupNature => 'Nature';

  @override
  String get iconGroupTech => 'Tech';

  @override
  String get iconGroupSymbols => 'Symbols';

  @override
  String get iconGroupLetters => 'Letters';

  @override
  String get iconGroupDigits => 'Numbers';

  @override
  String get iconGroupRecent => 'Recently used';

  @override
  String get welcomeToApp => 'Welcome to ANTA';

  @override
  String get onboardingDescription =>
      'Track your notes, spending, and schedule in one place. Get started by creating a fresh workspace or restore from a previous backup.';

  @override
  String get startFresh => 'Start Fresh';

  @override
  String get restoreFromBackup => 'Restore from Backup';

  @override
  String get confirmImport => 'Confirm Import';

  @override
  String get backupContains => 'This backup contains:';

  @override
  String onboardingBackupFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String onboardingBackupNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String get onboardingHowToHint =>
      'You can open How to use ANTA from the menu at any time';

  @override
  String get onboardingHowToHintMac =>
      'Later, you can open How to use ANTA from the Help menu.';

  @override
  String exportedOn(String date) {
    return 'Exported on: $date';
  }

  @override
  String get import => 'Import';

  @override
  String importSuccess(int folders, int notes) {
    return 'Successfully imported $folders folders and $notes notes';
  }

  @override
  String importSkippedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files skipped: could not be read',
      one: '1 file skipped: could not be read',
    );
    return '$_temp0';
  }

  @override
  String importSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items skipped: could not be read',
      one: '1 item skipped: could not be read',
    );
    return '$_temp0';
  }

  @override
  String get importFailed => 'Import failed';

  @override
  String get invalidBackupFile => 'Invalid backup file';

  @override
  String get exportBackup => 'Export Backup';

  @override
  String get folders => 'Folders';

  @override
  String get notes => 'Notes';

  @override
  String get createFolder => 'Create Folder';

  @override
  String get createNote => 'Create Note';

  @override
  String get folderName => 'Folder Name';

  @override
  String get noteName => 'Note Name';

  @override
  String get cancel => 'Cancel';

  @override
  String get create => 'Create';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get search => 'Search';

  @override
  String error(String message) {
    return 'Error: $message';
  }

  @override
  String created(String date) {
    return 'Created: $date';
  }

  @override
  String updated(String date) {
    return 'Updated: $date';
  }

  @override
  String get deleteFolder => 'Delete folder';

  @override
  String deleteFolderConfirm(String name) {
    return 'Are you sure you want to delete \"$name\"?';
  }

  @override
  String deleteFolderWithNotesConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This will also delete $count notes.',
      one: 'This will also delete 1 note.',
    );
    return 'Are you sure you want to delete \"$name\"? $_temp0';
  }

  @override
  String get rename => 'Rename';

  @override
  String get renameFolder => 'Rename folder';

  @override
  String get untitledNote => 'Untitled Note';

  @override
  String get emptyNote => 'Empty note';

  @override
  String get noteNotFound => 'Note not found';

  @override
  String get deleteNote => 'Delete note';

  @override
  String deleteNoteConfirm(String title) {
    return 'Are you sure you want to delete \"$title\"?';
  }

  @override
  String get deleteThisNote => 'this note';

  @override
  String get enterFolderName => 'Enter folder name';

  @override
  String get newNote => 'New Note';

  @override
  String get toolbarNewNote => 'New note';

  @override
  String get switchToEditMode => 'Switch to Edit mode';

  @override
  String get previewMarkdown => 'Preview markdown';

  @override
  String get preview => 'Preview';

  @override
  String get autoSaveOn => 'Auto-save is ON (saves every 5s after changes)';

  @override
  String get enableAutoSave => 'Enable auto-save';

  @override
  String get autoSaveOff => 'Auto-save OFF';

  @override
  String get saveNote => 'Save note';

  @override
  String get noContentYet => '*No content yet*';

  @override
  String get startWriting => 'Start writing your first note...';

  @override
  String get noteCannotBeEmpty => 'Note cannot be empty';

  @override
  String get noteSaved => 'Note saved!';

  @override
  String get editTitle => 'Edit title';

  @override
  String get enterNoteTitle => 'Enter note title';

  @override
  String get autoSaveEnabled => 'Auto-save enabled';

  @override
  String get autoSaveDisabled => 'Auto-save disabled';

  @override
  String get markdownShortcuts => 'Markdown Shortcuts';

  @override
  String get removeAllCustom => 'Remove All Custom';

  @override
  String get noCustomShortcutsYet => 'No custom shortcuts yet';

  @override
  String get tapToAddShortcut => 'Tap the + button to add one';

  @override
  String get tapToAddShortcutMac => 'Click + to add one';

  @override
  String get deleteShortcut => 'Delete Shortcut';

  @override
  String get deleteShortcutConfirm =>
      'Are you sure you want to delete this shortcut?';

  @override
  String get resetDialogTitle => 'Reset to Default';

  @override
  String get resetDialogMessage =>
      'This will restore all default shortcuts to their original order and settings. Custom shortcuts will be kept but moved to the end.';

  @override
  String get reset => 'Reset';

  @override
  String get removeCustomDialogTitle => 'Remove All Custom';

  @override
  String get removeCustomDialogMessage =>
      'This will permanently delete all custom shortcuts you created. Default shortcuts will remain.';

  @override
  String get remove => 'Remove';

  @override
  String get defaultLabel => 'DEFAULT';

  @override
  String get insertsCurrentDate => 'Inserts current date';

  @override
  String get opensHeaderMenu => 'Opens the heading menu (body text, H1-H6)';

  @override
  String get opensGenerator =>
      'Opens the Generator, which writes a series of lines';

  @override
  String beforeAfterText(String before, String after) {
    return 'Before: \"$before\" | After: \"$after\"';
  }

  @override
  String get hide => 'Hide';

  @override
  String get show => 'Show';

  @override
  String get newShortcut => 'New Shortcut';

  @override
  String get toolbarNewShortcut => 'New shortcut';

  @override
  String get editShortcut => 'Edit Shortcut';

  @override
  String get icon => 'Icon';

  @override
  String get tapToChangeIcon => 'Tap to change icon';

  @override
  String get tapToChangeIconMac => 'Click to change icon';

  @override
  String get selectIcon => 'Select Icon';

  @override
  String get searchIcons => 'Search icons...';

  @override
  String get noIconsFound => 'No icons found';

  @override
  String get label => 'Label';

  @override
  String get labelHint => 'e.g., Highlight';

  @override
  String get insertType => 'Insert Type';

  @override
  String get wrapSelectedText => 'Wrap Selected Text';

  @override
  String get insertCurrentDate => 'Insert Current Date';

  @override
  String get beforeDate => 'Before Date (optional)';

  @override
  String get markdownStart => 'Markdown Start';

  @override
  String get markdownStartHint => 'e.g., ==';

  @override
  String get optionalTextBeforeDate => 'Optional text before date';

  @override
  String get afterDate => 'After Date (optional)';

  @override
  String get markdownEnd => 'Markdown End';

  @override
  String get optionalTextAfterDate => 'Optional text after date';

  @override
  String get labelCannotBeEmpty => 'Label cannot be empty';

  @override
  String get formHasErrors => 'Please fix the errors in the form';

  @override
  String get bold => 'Bold';

  @override
  String get italic => 'Italic';

  @override
  String get headers => 'Heading';

  @override
  String get pointList => 'Point List';

  @override
  String get strikethrough => 'Strikethrough';

  @override
  String get bulletList => 'Bullet List';

  @override
  String get numberedList => 'Numbered List';

  @override
  String get checkbox => 'Checkbox';

  @override
  String get quote => 'Quote';

  @override
  String get inlineCode => 'Inline Code';

  @override
  String get codeBlock => 'Code Block';

  @override
  String get link => 'Link';

  @override
  String get currentDate => 'Current Date';

  @override
  String get header1 => 'Heading 1';

  @override
  String get header2 => 'Heading 2';

  @override
  String get header3 => 'Heading 3';

  @override
  String get header4 => 'Heading 4';

  @override
  String get header5 => 'Heading 5';

  @override
  String get header6 => 'Heading 6';

  @override
  String get headingBodyText => 'Body text';

  @override
  String get indentLine => 'Indent';

  @override
  String get outdentLine => 'Outdent';

  @override
  String get shortcutHighlight => 'Highlight';

  @override
  String get shortcutCallout => 'Callout';

  @override
  String get shortcutCheckedCheckbox => 'Checked Checkbox';

  @override
  String get shortcutTable => 'Table';

  @override
  String get shortcutHorizontalRule => 'Horizontal Rule';

  @override
  String get shortcutImage => 'Image';

  @override
  String get shortcutGhostText => 'Ghost Text';

  @override
  String get shortcutColorText => 'Color Text';

  @override
  String get shortcutColorHighlight => 'Color Highlight';

  @override
  String get shortcutMoneyAdd => 'Money +';

  @override
  String get shortcutMoneySubtract => 'Money -';

  @override
  String get shortcutMoneyMultiply => 'Money ×';

  @override
  String get shortcutMoneyDivide => 'Money ÷';

  @override
  String get shortcutMoneyStart => 'Money Start';

  @override
  String get shortcutMoneyTotal => 'Money Total';

  @override
  String get shortcutMoneyChange => 'Money Change';

  @override
  String get shortcutMoneyTarget => 'Money Target';

  @override
  String get shortcutMoneyDiff => 'Money Diff';

  @override
  String get shortcutMoneySpan => 'Money Span';

  @override
  String get undo => 'Undo';

  @override
  String get redo => 'Redo';

  @override
  String get paste => 'Paste';

  @override
  String get decreaseFontSize => 'Decrease Font Size';

  @override
  String get increaseFontSize => 'Increase Font Size';

  @override
  String get dropPosition => 'Drop position';

  @override
  String shortcutButton(String label) {
    return '$label button';
  }

  @override
  String get markdownSpaceWarning =>
      'Tip: Add a space after markdown syntax (e.g., \'# \' or \'- \') for proper formatting.';

  @override
  String get reorderShortcuts => 'Reorder shortcuts';

  @override
  String get doneReordering => 'Done';

  @override
  String get noSearchResults => 'No results found';

  @override
  String get searchHint => 'Type to search notes';

  @override
  String get loadingMore => 'Loading more...';

  @override
  String get noMoreNotes => 'No more notes';

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortByUpdated => 'Last updated';

  @override
  String get sortByCreated => 'Date created';

  @override
  String get sortByTitle => 'Title';

  @override
  String get sortByLabel => 'Label';

  @override
  String get ascending => 'Ascending';

  @override
  String get descending => 'Descending';

  @override
  String get loadingContent => 'Loading content...';

  @override
  String get largeNoteWarning =>
      'This note is very large and may take a moment to load';

  @override
  String noteStats(int count, int lines) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat linesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String linesString = linesNumberFormat.format(lines);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString characters',
      one: '1 character',
    );
    String _temp1 = intl.Intl.pluralLogic(
      lines,
      locale: localeName,
      other: '$linesString lines',
      one: '1 line',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String noteChunkCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chunks',
      one: '1 chunk',
    );
    return '$_temp0';
  }

  @override
  String get editorHint => 'Start typing…';

  @override
  String get closeSearch => 'Close search';

  @override
  String get saveStateSaved => 'Saved';

  @override
  String get saveStateUnsaved => 'Unsaved changes';

  @override
  String get saveStateSaving => 'Saving';

  @override
  String get saveStateError => 'Not saved';

  @override
  String get compressedNote => 'Compressed';

  @override
  String get searchInFolder => 'Search in this folder';

  @override
  String get searchAll => 'Search all notes';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get everywhere => 'Everywhere';

  @override
  String get thisFolder => 'This folder';

  @override
  String get recent => 'Recent';

  @override
  String get allNotes => 'All notes';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get titlesSection => 'Titles';

  @override
  String get inTextSection => 'In text';

  @override
  String get searchStillIndexing =>
      'Still indexing notes — some may be missing';

  @override
  String get clearSearchHistory => 'Clear search history';

  @override
  String get filterByDate => 'Filter by date';

  @override
  String get fromDate => 'From';

  @override
  String get toDate => 'To';

  @override
  String get applyFilter => 'Apply filter';

  @override
  String get clearFilter => 'Clear filter';

  @override
  String matchesFound(int count) {
    return '$count matches found';
  }

  @override
  String get autoSaving => 'Auto-saving...';

  @override
  String get changesSaved => 'Changes saved';

  @override
  String get unsavedChanges => 'Unsaved changes';

  @override
  String get discardChanges => 'Discard changes';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get virtualScrollEnabled => 'Virtual scroll enabled for large content';

  @override
  String lineCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
    );
    return '$_temp0';
  }

  @override
  String get emptyFoldersHint => 'Looks like you might want to create a folder';

  @override
  String get emptyNotesHint => 'Write your first note';

  @override
  String get createFromBarBelow => 'Use the bar below to add one';

  @override
  String get noNoteOpen => 'No note open';

  @override
  String get refreshList => 'Refresh';

  @override
  String get showSubfolders => 'Show subfolders';

  @override
  String get hideSubfolders => 'Hide subfolders';

  @override
  String get newFolder => 'New folder';

  @override
  String folderCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
      zero: 'No folders',
    );
    return '$_temp0';
  }

  @override
  String noteCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
      zero: 'No notes',
    );
    return '$_temp0';
  }

  @override
  String noteCountOrMore(int count) {
    return '$count+ notes';
  }

  @override
  String notesInAllFolders(String notes) {
    return '$notes in all folders';
  }

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
    );
    return '$_temp0';
  }

  @override
  String get clickRowsToSelect => 'Click rows to select them';

  @override
  String get clearSelection => 'Clear selection';

  @override
  String folderAndNoteCount(String folders, String notes) {
    return '$folders, $notes';
  }

  @override
  String charactersCount(int current, int max) {
    return '$current/$max characters';
  }

  @override
  String get settings => 'Settings';

  @override
  String get databaseSettings => 'Database';

  @override
  String get about => 'About';

  @override
  String get databaseLocation => 'Database Location';

  @override
  String get copyPath => 'Copy Path';

  @override
  String get openInFinder => 'Open Folder';

  @override
  String get databaseStats => 'Statistics';

  @override
  String get size => 'Size';

  @override
  String get lastModified => 'Last Modified';

  @override
  String get maintenance => 'Maintenance';

  @override
  String get maintenanceDesc =>
      'Run SQLite VACUUM to reclaim unused space from deleted notes and folders. This rebuilds the database file, defragments the data, and can significantly reduce file size after deleting large amounts of content. The operation may take a few seconds depending on database size.';

  @override
  String get optimizeDatabase => 'Optimize Database';

  @override
  String get dangerZone => 'Danger Zone';

  @override
  String get dangerZoneDesc =>
      'These actions are irreversible. All your notes and folders will be permanently deleted.';

  @override
  String get deleteAllData => 'Delete All Data';

  @override
  String get pathCopied => 'Path copied to clipboard';

  @override
  String get notSupportedOnPlatform => 'Not supported on this platform';

  @override
  String get errorOpeningFolder => 'Error opening folder';

  @override
  String get optimizing => 'Optimizing database...';

  @override
  String optimizeFreed(String size) {
    return 'Freed $size';
  }

  @override
  String get optimizeAlreadyCompact => 'Already compact';

  @override
  String get deleteConfirmation =>
      'This action cannot be undone. All your notes, folders, and data will be permanently deleted. Are you absolutely sure?';

  @override
  String get deleteNotImplemented =>
      'Delete functionality not yet implemented for safety';

  @override
  String get deletingData => 'Deleting all data...';

  @override
  String get dataDeleted => 'Data Deleted';

  @override
  String get restartRequiredAfterDeletion =>
      'All data has been deleted. Please restart the app to continue.';

  @override
  String get restartRequiredAfterRename =>
      'The database was renamed. Please restart the app to continue.';

  @override
  String get exitApp => 'Exit App';

  @override
  String get errorDeletingData => 'Error deleting data';

  @override
  String get shareDatabase => 'Share Database';

  @override
  String get shareDatabaseDesc =>
      'Export and share your database file via email, messaging apps, or cloud storage for backup purposes.';

  @override
  String get preparingShare => 'Preparing to share...';

  @override
  String get shareError => 'Error sharing database';

  @override
  String get databaseNotFound => 'Database file not found';

  @override
  String get renameNote => 'Rename note';

  @override
  String get enterNewName => 'Enter new name';

  @override
  String get sortByCustom => 'Custom Order';

  @override
  String get quickSort => 'Quick Sort';

  @override
  String get sortItems => 'Sort Items';

  @override
  String get sortFolders => 'Sort Folders';

  @override
  String get sortNotes => 'Sort Notes';

  @override
  String get sortByName => 'By Name';

  @override
  String get moveUp => 'Move Up';

  @override
  String get moveDown => 'Move Down';

  @override
  String get folderSwipeGesture => 'Swipe to open menu in folders';

  @override
  String get folderSwipeGestureDesc =>
      'Swipe from left edge to open the navigation menu when browsing folders';

  @override
  String get noteSwipeGesture => 'Swipe to open menu in notes';

  @override
  String get noteSwipeGestureDesc =>
      'Swipe from left edge to open the navigation menu when editing notes';

  @override
  String get feedbackSection => 'Feedback & confirmation';

  @override
  String get hapticFeedback => 'Haptic feedback';

  @override
  String get hapticFeedbackDesc =>
      'Vibrate on interactions like toggling switches';

  @override
  String get confirmDelete => 'Confirm before delete';

  @override
  String get confirmDeleteDesc =>
      'Show confirmation dialog before deleting notes or folders';

  @override
  String get autoSaveSection => 'Auto-save';

  @override
  String get autoSave => 'Auto-save notes';

  @override
  String get autoSaveDesc =>
      'Save while you type. Off, a note is saved when you leave it or the app goes to the background.';

  @override
  String get autoSaveInterval => 'Auto-save interval';

  @override
  String autoSaveIntervalDesc(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Saves $seconds seconds after the last change',
      one: 'Saves one second after the last change',
    );
    return '$_temp0';
  }

  @override
  String autoSaveSeconds(int count) {
    return '$count s';
  }

  @override
  String get startupSection => 'Startup';

  @override
  String get restoreLocation => 'Reopen last screen';

  @override
  String get restoreLocationDesc => 'What ANTA opens when you launch it';

  @override
  String get restoreLocationOff => 'Off';

  @override
  String get restoreLocationNotes => 'Folders and notes';

  @override
  String get restoreLocationEverything => 'Everything';

  @override
  String get restoreLocationKeywords =>
      'launch, resume, remember, last, screen, start';

  @override
  String get displaySection => 'Folders & notes';

  @override
  String get showNotePreview => 'Show note preview';

  @override
  String get showNotePreviewDesc =>
      'Display a preview of note content in the list';

  @override
  String get showStatsBar => 'Show stats bar';

  @override
  String get showStatsBarDesc =>
      'Display character count and line count in note editor';

  @override
  String get resetToDefaults => 'Reset to defaults';

  @override
  String get resetToDefaultsConfirm =>
      'Are you sure you want to reset all settings to their default values?';

  @override
  String get settingsReset => 'Settings have been reset to defaults';

  @override
  String get settingsResetFailed => 'Couldn\'t reset the settings';

  @override
  String get shareNote => 'Send a copy';

  @override
  String get shareFolder => 'Send a copy';

  @override
  String shareGoneFolder(String name) {
    return '$name no longer shares this folder.';
  }

  @override
  String shareOnlyPartnerChanges(String name) {
    return 'Only $name can change this.';
  }

  @override
  String shareThroughFolder(String folder) {
    return 'On for everything in $folder';
  }

  @override
  String shareMovedIn(String moved, String name) {
    return '$moved · now shared with $name';
  }

  @override
  String shareMovedOut(String moved) {
    return '$moved · no longer shared';
  }

  @override
  String get pickShareConfirm => 'Share';

  @override
  String get pickCopyConfirm => 'Copy here';

  @override
  String get exportingFolder => 'Exporting folder...';

  @override
  String get folderExportError => 'Error exporting folder';

  @override
  String get importingFile => 'Importing...';

  @override
  String get importFileError => 'Error importing file';

  @override
  String get importNoteOrFolder => 'Import';

  @override
  String importedSummary(int folders, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: 'Imported $folders folders',
      one: 'Imported 1 folder',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '1 note',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get shareSelected => 'Send a copy';

  @override
  String get exportingSelection => 'Exporting selection...';

  @override
  String get selectionExportError => 'Error exporting selection';

  @override
  String get noteOptions => 'Note Options';

  @override
  String get exportingNote => 'Exporting note...';

  @override
  String get noteExportError => 'Error exporting note';

  @override
  String get chooseExportFormat => 'Choose Export Format';

  @override
  String get exportAsMarkdown => 'Markdown (.md)';

  @override
  String get exportAsJson => 'JSON (.json)';

  @override
  String get exportAsText => 'Plain Text (.txt)';

  @override
  String get activeDatabaseSection => 'Active Database';

  @override
  String get activeDatabaseDesc =>
      'Select which database to use. Creating or switching databases will restart the app.';

  @override
  String get selectDatabase => 'Select Database';

  @override
  String currentDatabase(String name) {
    return 'Current: $name';
  }

  @override
  String get createNewDatabase => 'Create New Database';

  @override
  String get newDatabaseName => 'Database Name';

  @override
  String get enterDatabaseName => 'Enter database name';

  @override
  String get invalidDatabaseName =>
      'Invalid name. Use only letters, numbers, underscores, and hyphens (max 50 characters).';

  @override
  String get databaseExists => 'A database with this name already exists.';

  @override
  String get creatingDatabase => 'Creating database...';

  @override
  String get databaseCreated => 'Database created successfully';

  @override
  String get importDatabase => 'Import Database';

  @override
  String get importingDatabase => 'Importing database...';

  @override
  String get databaseImported => 'Database imported successfully';

  @override
  String get invalidDatabaseFile => 'This file is not a valid database.';

  @override
  String get checkingDatabaseFile => 'Checking the file...';

  @override
  String get databaseImportCorrupt =>
      'This database file is damaged and can\'t be imported.';

  @override
  String get databaseImportNotAnta => 'This file is not an ANTA database.';

  @override
  String get databaseImportTooNew =>
      'This database is from a newer version of ANTA. Update the app to import it.';

  @override
  String get renameDatabase => 'Rename Database';

  @override
  String get renamingDatabase => 'Renaming database...';

  @override
  String get databaseRenamed => 'Database renamed successfully';

  @override
  String get switchingDatabase => 'Switching database...';

  @override
  String get availableDatabases => 'Available Databases';

  @override
  String get noDatabases => 'No databases found';

  @override
  String get databaseOptions => 'Database Options';

  @override
  String get switchTo => 'Switch to this database';

  @override
  String databaseSwitchConfirm(String name) {
    return 'Switch to $name? ANTA restarts on it.';
  }

  @override
  String databaseSizeBytes(String size) {
    return '$size B';
  }

  @override
  String databaseSizeKilobytes(String size) {
    return '$size KB';
  }

  @override
  String databaseSizeMegabytes(String size) {
    return '$size MB';
  }

  @override
  String get unknownValue => 'Unknown';

  @override
  String get databasePathError => 'Could not read the storage path';

  @override
  String get databaseCreateFailed => 'Couldn\'t create the database';

  @override
  String get databaseRenameFailed => 'Couldn\'t rename the database';

  @override
  String get databaseDeleteFailed => 'Couldn\'t delete the database';

  @override
  String get databaseSwitchFailed => 'Couldn\'t switch the database';

  @override
  String get databaseOptimizeFailed => 'Couldn\'t optimize the database';

  @override
  String databaseReclaimable(String size) {
    return 'Reclaimable: $size';
  }

  @override
  String get databaseReclaimableUnknown => 'Reclaimable space unknown';

  @override
  String get launchUpdatingData => 'Updating your data…';

  @override
  String get launchOpeningData => 'Opening your data…';

  @override
  String get launchOpenFailed => 'Couldn\'t open your data';

  @override
  String get launchOpenFailedNext =>
      'Try again, or restart the app. If this keeps happening, free up some storage space.';

  @override
  String deleteDatabaseConfirm(String name) {
    return 'Are you sure you want to delete the database \"$name\"? This action cannot be undone.';
  }

  @override
  String get cannotDeleteActive =>
      'Cannot delete the currently active database. Please switch to another database first.';

  @override
  String get databaseDeleted => 'Database deleted';

  @override
  String get restartRequiredNewDatabase =>
      'Please restart the app to use the new database.';

  @override
  String get findInNote => 'Find in note';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get jumpToMatch => 'Jump to match';

  @override
  String get goToMatchNumber => 'Go to match';

  @override
  String get matchNumberHint => 'Match #';

  @override
  String matchNumberRange(int min, int max) {
    return '$min–$max';
  }

  @override
  String enterMatchNumber(int min, int max) {
    return 'Enter a number between $min and $max';
  }

  @override
  String get typeMatchNumber => 'Type a match number';

  @override
  String matchesForQuery(String query) {
    return 'Matches for “$query”';
  }

  @override
  String matchPosition(int current, int total) {
    return 'Match $current of $total';
  }

  @override
  String matchCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String matchAtLine(int line) {
    return 'Line $line';
  }

  @override
  String get wrappedToFirstMatch => 'Wrapped to first match';

  @override
  String get wrappedToLastMatch => 'Wrapped to last match';

  @override
  String get replaceWith => 'Replace with';

  @override
  String get replaceOne => 'Replace';

  @override
  String get replaceAll => 'All';

  @override
  String get replaceAllMatches => 'Replace all';

  @override
  String replacedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Replaced $count matches',
      one: 'Replaced 1 match',
    );
    return '$_temp0';
  }

  @override
  String get matchCase => 'Match case';

  @override
  String get wholeWord => 'Whole word';

  @override
  String get useRegex => 'Use regex';

  @override
  String get findAndReplace => 'Find & Replace';

  @override
  String get options => 'Options';

  @override
  String get previous => 'Previous';

  @override
  String get next => 'Next';

  @override
  String get close => 'Close';

  @override
  String get dateFormatSettings => 'Date Format';

  @override
  String get selectDateFormat => 'Choose how dates will be displayed:';

  @override
  String get longPressToChangeFormat => 'Long press to change format';

  @override
  String get languageSettings => 'Language';

  @override
  String get languageSettingsDesc => 'Change app display language';

  @override
  String get selectLanguage => 'Select Language';

  @override
  String get english => 'English';

  @override
  String get german => 'German';

  @override
  String get romanian => 'Romanian';

  @override
  String get systemDefault => 'System Default';

  @override
  String get themeSettings => 'Appearance';

  @override
  String get themeSettingsDesc => 'Light, dark or follow the phone';

  @override
  String get selectTheme => 'Select Theme';

  @override
  String get lightTheme => 'Light';

  @override
  String get darkTheme => 'Dark';

  @override
  String get systemTheme => 'System';

  @override
  String get restartRequiredTitle => 'Restart required';

  @override
  String get searchSection => 'Search';

  @override
  String get searchCursorBehavior => 'Search Navigation';

  @override
  String get searchCursorBehaviorDesc =>
      'Where to place the cursor when jumping to a search match';

  @override
  String get cursorAtStart => 'Before';

  @override
  String get cursorAtEnd => 'After';

  @override
  String get selectMatch => 'Select';

  @override
  String get searching => 'Searching...';

  @override
  String get editorSection => 'Editor';

  @override
  String get liveMarkdownRendering => 'Live Markdown Rendering';

  @override
  String get liveMarkdownRenderingDesc =>
      'Render headers, lists, checkboxes and text styles directly while editing';

  @override
  String get showLineNumbers => 'Line Numbers';

  @override
  String get showLineNumbersDesc =>
      'Display line numbers on the left side of the editor';

  @override
  String get wordWrap => 'Word Wrap';

  @override
  String get wordWrapDesc => 'Wrap long lines to fit within the editor width';

  @override
  String get showCursorLine => 'Highlight Current Line';

  @override
  String get showCursorLineDesc =>
      'Highlight the line where the cursor is positioned';

  @override
  String get autoBreakLongLines => 'Auto-Break Long Lines';

  @override
  String get autoBreakLongLinesDesc =>
      'Automatically break long lines when pasting text.';

  @override
  String get previewWhenKeyboardHidden => 'Preview When Keyboard Hidden';

  @override
  String get previewWhenKeyboardHiddenDesc =>
      'Show rendered markdown preview when the keyboard is hidden. The editor appears when you tap to type.';

  @override
  String get scrollCursorOnKeyboard => 'Scroll Cursor on Keyboard';

  @override
  String get scrollCursorOnKeyboardDesc =>
      'Automatically scroll to keep the cursor visible when the keyboard appears.';

  @override
  String linesFormatted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count long lines were formatted',
      one: '1 long line was formatted',
    );
    return '$_temp0';
  }

  @override
  String get deprecatedSection => 'Deprecated features';

  @override
  String get deprecatedSectionIntro =>
      'Kept for people who already use them. Off by default, and they may be removed in a future version.';

  @override
  String get previewModeEnabled => 'Preview Mode';

  @override
  String get previewModeEnabledDesc =>
      'Bring back the separate rendered preview and its eye button. The editor already renders markdown as you type.';

  @override
  String get previewModeKeywords => 'preview, render, eye, deprecated, legacy';

  @override
  String get showPreviewScrollbar => 'Preview Scrollbar';

  @override
  String get showPreviewScrollbarDesc =>
      'Show an interactive scrollbar in preview mode (experimental)';

  @override
  String get previewLinesPerChunk => 'Lines Per Chunk';

  @override
  String previewLinesPerChunkDesc(int count) {
    return '$count lines per chunk (higher = better performance, lower = more precise search scroll)';
  }

  @override
  String get calendarSection => 'Holidays';

  @override
  String get calendarSettings => 'Calendar settings';

  @override
  String get holidayProfileDesc =>
      'Public holidays shown on the calendar; also used by Workdays repeats';

  @override
  String get calendarSettingsPagesSection => 'More settings';

  @override
  String get deleteAllEventsFailed => 'Couldn\'t delete the events';

  @override
  String get appGroupLabel => 'App';

  @override
  String get calendarMaxDayBars => 'Maximum bars per day';

  @override
  String calendarMaxDayBarsDesc(int count) {
    return 'Show up to $count bars per day. Extra categories collapse into a +N indicator.';
  }

  @override
  String get calendarAppearanceSection => 'Appearance';

  @override
  String get calendarAppearanceDesc => 'Preview and tune how the grid looks';

  @override
  String get calendarAppearanceDayCellSection => 'Day cell';

  @override
  String get calendarAppearanceMarkersSection => 'Markers';

  @override
  String get calendarAppearanceRailSection => 'Day rail';

  @override
  String get calendarAppearanceWeekSection => 'Week';

  @override
  String get calendarAppearanceColorSection => 'Color';

  @override
  String get calendarAppearanceLabelsSection => 'Row labels';

  @override
  String get calendarTodayStyleTitle => 'Today highlight';

  @override
  String get todayStyleTonal => 'Soft';

  @override
  String get todayStyleRing => 'Ring';

  @override
  String get todayStyleFilled => 'Filled';

  @override
  String get calendarAccentColor => 'Highlight color';

  @override
  String get calendarAccentColorDesc => 'Colors today and the selected day';

  @override
  String get calendarAccentThemeDefault => 'Theme color';

  @override
  String get calendarMarkerStyleTitle => 'Event markers';

  @override
  String get markerStyleBars => 'Bars';

  @override
  String get markerStyleDots => 'Dots';

  @override
  String get calendarDayRailStyleTitle => 'Day rail';

  @override
  String get calendarDayRailStyleDesc =>
      'A vertical rail on the left of each day, one mark per tracked commitment — so a day carrying three of them stops reading as one. Rail events leave the bottom markers.';

  @override
  String get dayRailStyleNone => 'Off';

  @override
  String get dayRailStyleLine => 'Lines';

  @override
  String get dayRailStyleDot => 'Dots';

  @override
  String get calendarMaxDayRailMarks => 'Maximum rail marks per day';

  @override
  String calendarMaxDayRailMarksDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Show up to $count rail marks per day. The rest collapse into one neutral mark.',
      one:
          'Show one rail mark per day. The rest collapse into one neutral mark.',
    );
    return '$_temp0';
  }

  @override
  String get calendarDayRailBasePositionTitle => 'Fasting half of the rail';

  @override
  String get calendarDayRailBasePositionDesc =>
      'On a day that is both, the rail splits in two equal halves — your marks and the fast. This picks which end the fast takes.';

  @override
  String get dayRailBasePositionTop => 'Top';

  @override
  String get dayRailBasePositionBottom => 'Bottom';

  @override
  String get calendarHighlightWeekends => 'Tint weekends';

  @override
  String get calendarHighlightWeekendsDesc =>
      'Show Saturday and Sunday in a distinct color';

  @override
  String get calendarShowWeekNumbers => 'Week numbers';

  @override
  String get calendarShowWeekNumbersDesc =>
      'Show week numbers at the left edge';

  @override
  String get calendarFilteringSection => 'Filtering';

  @override
  String get calendarShowFilterChips => 'Filter chips';

  @override
  String get calendarShowFilterChipsDesc =>
      'Show a row of active filters above the grid';

  @override
  String get calendarSavedFilterChipRows => 'Quick filter rows';

  @override
  String calendarSavedFilterChipRowsDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Up to $count rows of saved filters as chips at the top of Filters',
      one: 'Up to one row of saved filters as chips at the top of Filters',
      zero: 'No saved filters as chips at the top of Filters',
    );
    return '$_temp0';
  }

  @override
  String publicHolidayObserved(String name) {
    return '$name (observed)';
  }

  @override
  String get calendarShowRecurrenceLabels => 'Repeat pattern in rows';

  @override
  String get calendarShowRecurrenceLabelsDesc =>
      'Mention the repeat pattern (Daily, Weekly…) in event rows';

  @override
  String get calendarMissedDisplayTitle => 'Missed days';

  @override
  String get calendarMissedDisplayDesc =>
      'How missed days of a tracked event appear in the calendar';

  @override
  String get calendarMissedDisplayFaded => 'Faded';

  @override
  String get calendarMissedDisplayHidden => 'Hidden';

  @override
  String get eventSkipOccurrence => 'Skip this day';

  @override
  String get eventOccurrenceSkipped => 'Occurrence skipped';

  @override
  String get eventSkippedDays => 'Skipped days';

  @override
  String eventSkippedDaysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days skipped',
      few: '$count days skipped',
      one: '1 day skipped',
    );
    return '$_temp0';
  }

  @override
  String get eventNoSkippedDays => 'None';

  @override
  String get eventAlertAtStart => 'At start';

  @override
  String eventAlertMinutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count min before',
      one: '1 min before',
    );
    return '$_temp0';
  }

  @override
  String eventAlertHoursBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count h before',
      one: '1 h before',
    );
    return '$_temp0';
  }

  @override
  String eventAlertDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days before',
      one: '1 day before',
    );
    return '$_temp0';
  }

  @override
  String eventAlertAllDayOnDay(String time) {
    return 'On the day, $time';
  }

  @override
  String eventAlertAllDayDayBefore(String time) {
    return 'The day before, $time';
  }

  @override
  String eventAlertAllDayDaysBefore(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days before, $time',
      one: '1 day before, $time',
    );
    return '$_temp0';
  }

  @override
  String get eventTemplates => 'Event templates';

  @override
  String get eventTemplatesDesc =>
      'Reusable presets — category, schedule, color and details prefilled';

  @override
  String get createTemplate => 'New template';

  @override
  String get editTemplate => 'Edit template';

  @override
  String get templateName => 'Template name';

  @override
  String get saveAsTemplate => 'Save as template';

  @override
  String get templateSaved => 'Template saved';

  @override
  String get deleteTemplate => 'Delete template';

  @override
  String deleteTemplateConfirm(String name) {
    return 'Delete \"$name\"? Events already created from it are not affected.';
  }

  @override
  String get templateDeleted => 'Template deleted';

  @override
  String get addFromTemplate => 'Add from template';

  @override
  String get templateBlankEvent => 'Blank event';

  @override
  String get quickAlarmRow => 'Alarm…';

  @override
  String get quickAlarmTitle => 'Quick alarm';

  @override
  String get quickAlarmName => 'Alarm';

  @override
  String get quickAlarmPickTime => 'Change time';

  @override
  String get quickAlarmIn20Min => 'In 20 min';

  @override
  String get quickAlarmIn1Hour => 'In 1 hour';

  @override
  String quickAlarmTonight(String time) {
    return 'Tonight $time';
  }

  @override
  String quickAlarmSet(String title, String time) {
    return '$title set for $time';
  }

  @override
  String quickAlarmSetOn(String title, String time, String day) {
    return '$title set for $time, $day';
  }

  @override
  String eventCreatedFromTemplate(String title) {
    return 'Added: $title';
  }

  @override
  String eventCreatedFromTemplateOn(String title, String date) {
    return 'Added: $title — first on $date';
  }

  @override
  String get noEventTemplates => 'No templates yet';

  @override
  String get noEventTemplatesDesc =>
      'Save an event as a template to reuse its details later.';

  @override
  String eventAdherenceSummary(int attended, int total, int days) {
    return '$attended/$total attended · last $days days';
  }

  @override
  String eventAdherenceStreak(int count, int best) {
    return 'Streak $count · best $best';
  }

  @override
  String get calendarEventTintTitle => 'Tint days by event color';

  @override
  String get calendarEventTintDesc =>
      'Wash each day with its top event\'s color. Stronger color means higher priority.';

  @override
  String get calendarTintConflictTitle => 'On fasting days';

  @override
  String get calendarTintConflictDesc =>
      'Which color wins when a day has both an event and a fast';

  @override
  String get calendarTintConflictEvent => 'Event';

  @override
  String get calendarTintConflictFasting => 'Fasting';

  @override
  String get calendarTintConflictBoth => 'Both';

  @override
  String get calendarCellStyleTitle => 'Day cell style';

  @override
  String get calendarCellStyleDesc =>
      'How an event\'s color fills the day cell. Each theme keeps its own choice.';

  @override
  String get calendarCellStyleLight => 'Light';

  @override
  String get calendarCellStyleDark => 'Dark';

  @override
  String get calendarCellStyleSolid => 'Solid';

  @override
  String get calendarCellStyleFade => 'Fade';

  @override
  String get calendarCellStyleOutline => 'Outline';

  @override
  String get calendarWeekStartTitle => 'Week starts on';

  @override
  String daySummaryEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$_temp0';
  }

  @override
  String get dateOffset => 'Date Offset';

  @override
  String get dateOffsetDescription =>
      'Shift the date forward or backward from today';

  @override
  String get days => 'Days';

  @override
  String get monthsLabel => 'Months';

  @override
  String get yearsLabel => 'Years';

  @override
  String get repeatSettings => 'Repeat';

  @override
  String get repeatDescription => 'Insert this shortcut multiple times';

  @override
  String get repeatCount => 'Repeat count';

  @override
  String get separator => 'Separator';

  @override
  String get newLine => 'New line';

  @override
  String get noSeparator => 'None';

  @override
  String get space => 'Space';

  @override
  String get nbspSpace => 'Non-breaking';

  @override
  String get blankLine => 'Blank line';

  @override
  String get comma => 'Comma';

  @override
  String get pipe => 'Pipe';

  @override
  String get incrementDateOnRepeat => 'Increment date on repeat';

  @override
  String get incrementByEachRepeat => 'Increment by for each repetition:';

  @override
  String get advancedOptions => 'Advanced Options';

  @override
  String get advancedOptionsDescription => 'Date offset, repeat, and more';

  @override
  String get repeatWrapperText => 'Wrapper text';

  @override
  String get repeatWrapperTextDesc =>
      'Text inserted before/after all repeated items';

  @override
  String get beforeAllRepeats => 'Before all';

  @override
  String get beforeAllRepeatsHint => 'e.g., ## Week 1\\n';

  @override
  String get afterAllRepeats => 'After all';

  @override
  String get afterAllRepeatsHint => 'e.g., \\n---';

  @override
  String get developerOptions => 'Developer options';

  @override
  String get developerOptionsDesc => 'Debug tools and diagnostics';

  @override
  String get developerOptionsWarning =>
      'These options are for debugging only. Enabling them may affect app performance.';

  @override
  String get developerOptionsReset => 'Developer options reset to defaults';

  @override
  String get developerOptionsResetConfirm =>
      'Reset every developer option? This also locks developer mode.';

  @override
  String get developerModeUnlocked => 'Developer mode unlocked!';

  @override
  String get lockDeveloperMode => 'Lock Developer Mode';

  @override
  String get developerModeLocked => 'Developer mode locked';

  @override
  String get visualizationDebug => 'Visualization / Debug';

  @override
  String get colorMarkdownBlocks => 'Color Markdown Blocks';

  @override
  String get colorMarkdownBlocksDesc =>
      'Show different colors for headers, code, lists, etc.';

  @override
  String get showBlockBoundaries => 'Show Block Boundaries';

  @override
  String get showBlockBoundariesDesc =>
      'Draw borders around each parsed element';

  @override
  String get showWhitespace => 'Show Whitespace';

  @override
  String get showWhitespaceDesc => 'Visualize spaces, tabs, and newlines';

  @override
  String get showAddButtonTrace => 'Trace the calendar add button';

  @override
  String get showAddButtonTraceDesc =>
      'Show the last scroll event the add button reacted to and whether it extended or collapsed';

  @override
  String get performanceMonitoring => 'Performance Monitoring';

  @override
  String get showRenderTime => 'Show Render Time';

  @override
  String get showRenderTimeDesc => 'Display how long preview takes to render';

  @override
  String get showFpsCounter => 'Show FPS Counter';

  @override
  String get showFpsCounterDesc => 'Monitor scroll and animation performance';

  @override
  String get showChunkIndicators => 'Show Chunk Indicators';

  @override
  String get showChunkIndicatorsDesc =>
      'Highlight which chunks are loaded in preview';

  @override
  String get showRepaintRainbow => 'Show Repaint Rainbow';

  @override
  String get showRepaintRainbowDesc =>
      'Color widgets when they repaint (Flutter debug)';

  @override
  String get editorDebug => 'Editor Debug';

  @override
  String get showCursorInfo => 'Show Cursor Info';

  @override
  String get showCursorInfoDesc => 'Display line, column, and character offset';

  @override
  String get showSelectionDetails => 'Show Selection Details';

  @override
  String get showSelectionDetailsDesc =>
      'Display start, end positions and length';

  @override
  String get logParserEvents => 'Log Parser Events';

  @override
  String get logParserEventsDesc => 'Output parsing info to debug console';

  @override
  String get storageData => 'Storage / Data';

  @override
  String get showNoteSize => 'Show Note Size';

  @override
  String get showNoteSizeDesc => 'Display content size in bytes';

  @override
  String get showDatabaseStats => 'Show Database Stats';

  @override
  String get showDatabaseStatsDesc => 'Query count and cache information';

  @override
  String get saveStatusSaved => 'Saved';

  @override
  String get saveStatusUnsaved => 'Unsaved';

  @override
  String get saveStatusSaving => 'Saving…';

  @override
  String get saveStatusError => 'Save failed';

  @override
  String get noteKeptOpenUnsaved =>
      'Couldn\'t save this note, so it stays open';

  @override
  String get noteTextKeptAsNew => 'Your text was kept as a new note';

  @override
  String get quitUnsavedTitle => 'Not everything is saved';

  @override
  String get quitUnsavedBody =>
      'Some text couldn\'t be saved. If you quit now, it is lost.';

  @override
  String get quitAnyway => 'Quit anyway';

  @override
  String get toolbarLayout => 'Toolbar Layout';

  @override
  String get shortcuts => 'Shortcuts';

  @override
  String get utilities => 'Utilities';

  @override
  String get splitToolbar => 'Split toolbar';

  @override
  String get pinUndoRedo => 'Pin undo and redo';

  @override
  String get utilityButtons => 'Utility Buttons';

  @override
  String get utilityButtonsHint => 'Toggle visibility and drag to reorder';

  @override
  String get markdownBars => 'Markdown Bars';

  @override
  String get activeBar => 'Active Bar';

  @override
  String get editingBar => 'Editing Bar';

  @override
  String get addBar => 'Add Bar';

  @override
  String get deleteBar => 'Delete Bar';

  @override
  String get deleteBarConfirm =>
      'Are you sure you want to delete this bar? Notes using it will fall back to the global active bar.';

  @override
  String get renameBar => 'Rename Bar';

  @override
  String get duplicateBar => 'Duplicate Bar';

  @override
  String get barName => 'Bar Name';

  @override
  String get defaultBar => 'Default';

  @override
  String get switchBar => 'Switch Bar';

  @override
  String get searchBars => 'Search bars...';

  @override
  String get noMatchingBars => 'No matching bars';

  @override
  String get perNoteBarAssignment => 'Per-Note Bar Assignment';

  @override
  String get perNoteBarHint =>
      'Assign a specific bar to individual notes. Notes without an override use the global active bar.';

  @override
  String get useGlobalBar => 'Use Global Bar';

  @override
  String get cannotDeleteDefault => 'Cannot delete the default bar';

  @override
  String get cannotRenameDefault => 'Cannot rename the default bar';

  @override
  String get barSwitcherTitle => 'Select Markdown Bar';

  @override
  String get noteBarOverride => 'Note Override';

  @override
  String get clearOverride => 'Clear Override';

  @override
  String get manageBarProfiles => 'Manage Bar Profiles';

  @override
  String get alwaysVisible => 'Always visible';

  @override
  String get visible => 'Visible';

  @override
  String get goToTop => 'Go to Top';

  @override
  String get goToBottom => 'Go to Bottom';

  @override
  String get hidden => 'Hidden';

  @override
  String get insertCounter => 'Insert Counter Value';

  @override
  String get counterBindingsTitle => 'Counter Bindings';

  @override
  String get counterBindingsDescription =>
      'Bind up to two counters to this shortcut and use the c1 and c2 tokens (in curly braces) inside the before/after text to insert their values. Each token expansion mutates the counter once per repeat.';

  @override
  String get addCounterBinding => 'Add counter binding';

  @override
  String get addSecondCounterBinding => 'Add second counter binding';

  @override
  String get removeCounterBinding => 'Remove counter binding';

  @override
  String get counterTokensHint =>
      'Tap a token to insert it where the cursor is.';

  @override
  String get counterTokensHintMac =>
      'Click a token to insert it where the cursor is.';

  @override
  String get counterOperation => 'Operation';

  @override
  String get counterOpIncrement => 'Increment';

  @override
  String get counterOpKeep => 'Keep';

  @override
  String get counterOpDecrement => 'Decrement';

  @override
  String get selectCounter => 'Select Counter';

  @override
  String get noCountersYet => 'No counters created yet';

  @override
  String get noCountersYetHint =>
      'No counters created yet. Use the \"Add counter\" button below to create one.';

  @override
  String get addCounter => 'Add Counter';

  @override
  String get counterName => 'Counter Name';

  @override
  String get startValue => 'Start Value';

  @override
  String get step => 'Step';

  @override
  String get counterNumberInvalid => 'Enter a whole number';

  @override
  String get counterStepZero => 'Step can\'t be 0';

  @override
  String get counterScope => 'Counter Scope';

  @override
  String get global => 'Global';

  @override
  String get perNote => 'Per Note';

  @override
  String get editCounter => 'Edit Counter';

  @override
  String get deleteCounter => 'Delete Counter';

  @override
  String get deleteCounterConfirm =>
      'Are you sure you want to delete this counter? This cannot be undone.';

  @override
  String get resetCounter => 'Reset Counter';

  @override
  String get resetCounterConfirm => 'Reset this counter to its start value?';

  @override
  String get counters => 'Counters';

  @override
  String get counterSettings => 'Counters';

  @override
  String counterCurrentValue(int value) {
    return 'Current: $value';
  }

  @override
  String counterStepLabel(int step) {
    return 'Step: $step';
  }

  @override
  String get counterEmptyState => 'No counters yet. Tap + to create one.';

  @override
  String get counterEmptyStateMac => 'No counters yet. Click + to create one.';

  @override
  String get counterResetSuccess => 'Counter reset to start value';

  @override
  String get counterDeleteSuccess => 'Counter deleted';

  @override
  String get counterSetValue => 'Set Value';

  @override
  String counterAddStep(int step) {
    return 'Add $step';
  }

  @override
  String counterSubtractStep(int step) {
    return 'Subtract $step';
  }

  @override
  String countersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count counters',
      one: '1 counter',
      zero: 'No counters',
    );
    return '$_temp0';
  }

  @override
  String get counterValuePerNote => 'Value varies per note';

  @override
  String get counterScopeGlobalDesc => 'Shared across all notes';

  @override
  String get counterScopePerNoteDesc => 'Independent value per note';

  @override
  String get pickCounter => 'Pick Counter';

  @override
  String get searchCounters => 'Search counters…';

  @override
  String get noCountersMatchSearch => 'No counters match your search';

  @override
  String get counterInsertTooltip => 'Insert counter value';

  @override
  String get createCounterInline => 'Create new counter';

  @override
  String get manageCounters => 'Manage counters';

  @override
  String counterPickerPage(int current, int total) {
    return '$current / $total';
  }

  @override
  String get selectNote => 'Select a note';

  @override
  String get searchNotes => 'Search notes…';

  @override
  String get noNotesAvailable => 'No notes yet';

  @override
  String get noNotesMatchSearch => 'No notes match your search';

  @override
  String get counterSelectNoteToView => 'Tap to manage note values';

  @override
  String get counterSelectNoteToViewMac => 'Click to manage note values';

  @override
  String get counterLoadError => 'Failed to load counters';

  @override
  String get counterNotFound => 'This counter no longer exists';

  @override
  String get counterPickerNotCounted => 'Not counted — nothing inserted';

  @override
  String get counterRetry => 'Retry';

  @override
  String get counterPerNoteValues => 'Values per Note';

  @override
  String get counterPerNoteEmpty => 'No notes have values for this counter yet';

  @override
  String get counterResetAllNotes => 'Reset All Notes';

  @override
  String get counterResetAllConfirm =>
      'Reset this counter to its start value for all notes?';

  @override
  String get counterResetAllSuccess => 'All note values reset';

  @override
  String get counterManageNoteValues => 'Manage note values';

  @override
  String get chartNew => 'New chart';

  @override
  String get chartEdit => 'Edit chart';

  @override
  String get chartNameHint => 'Chart name';

  @override
  String get chartValues => 'Values';

  @override
  String get chartAddNote => 'Add note';

  @override
  String get chartAddValue => 'Add value';

  @override
  String get chartNoteNotFound => 'Note not found';

  @override
  String get chartReadFailed => 'Couldn\'t read the notes';

  @override
  String get chartNotAvailableYet => 'Not available yet';

  @override
  String get chartLines => 'Lines';

  @override
  String get chartTrend => 'Trend';

  @override
  String get chartTrendHint => 'Smooths the ups and downs';

  @override
  String get chartTrendByDayOnly => 'Only when grouped by day';

  @override
  String get chartTrendDays => 'Days smoothed';

  @override
  String get chartTrendDaysLess => 'Less smooth';

  @override
  String get chartTrendDaysMore => 'Smoother';

  @override
  String get chartAverageLineHint => 'Flat line at the average';

  @override
  String get chartMedian => 'Median';

  @override
  String get chartMedianLineHint => 'Flat line at the middle value';

  @override
  String get chartExtremes => 'Low and high';

  @override
  String get chartExtremesLineHint => 'Flat lines at the low and high';

  @override
  String get chartDates => 'Dates';

  @override
  String get chartDatesWrittenAs => 'Written as';

  @override
  String get chartDatesAny => 'Any date';

  @override
  String get chartDatesAnyCaption => 'Every way with a year';

  @override
  String chartDatesFound(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString dates found',
      one: '1 date found',
      zero: 'None found',
    );
    return '$_temp0';
  }

  @override
  String get chartDatesCounting => 'Counting…';

  @override
  String get chartDatesNoNotes => 'No notes yet';

  @override
  String get chartDatesNotCounted => 'Not counted';

  @override
  String get chartDatesCustom => 'Custom';

  @override
  String get chartDatesCustomHint => 'Format, like dd-MM-yyyy';

  @override
  String chartDatesCustomExample(String example) {
    return 'Like $example';
  }

  @override
  String get chartDatesLetters =>
      'd day · M month · MMM the month\'s name · yy or yyyy the year · anything else as written';

  @override
  String get chartDateFormatEmpty => 'No format yet';

  @override
  String chartDateFormatTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: 'At most $maxString characters',
      one: 'At most $maxString character',
    );
    return '$_temp0';
  }

  @override
  String get chartDateFormatLetter => 'Use only the letters d, M and y';

  @override
  String get chartDateFormatNoDay => 'No day: add d or dd';

  @override
  String get chartDateFormatNoMonth => 'No month: add M, MM, MMM or MMMM';

  @override
  String get chartDateFormatNoYear => 'No year: add yy or yyyy';

  @override
  String get chartDateFormatRepeated => 'A part is written twice';

  @override
  String get chartDateFormatTouching =>
      'Put a mark between two numbers, like dd.MM';

  @override
  String get chartDatesUnreadable => 'This date format can\'t be read';

  @override
  String chartDatesHintLine(String line) {
    return 'Write lines like $line';
  }

  @override
  String chartDatesHintDate(String date) {
    return 'Write dates like $date';
  }

  @override
  String get chartOpensOn => 'Opens on';

  @override
  String get chartLater => 'After today';

  @override
  String get chartLaterApart => 'Dashed';

  @override
  String get chartLaterAlike => 'Like the rest';

  @override
  String get chartLaterHidden => 'Not drawn';

  @override
  String get chartKind => 'Type';

  @override
  String get chartKindLine => 'Line';

  @override
  String get chartKindBars => 'Bars';

  @override
  String get chartBucket => 'Group by';

  @override
  String get chartBucketDay => 'Day';

  @override
  String get chartBucketWeek => 'Week';

  @override
  String get chartBucketMonth => 'Month';

  @override
  String get chartRange1M => '1M';

  @override
  String get chartRange3M => '3M';

  @override
  String get chartRange6M => '6M';

  @override
  String get chartRange1Y => '1Y';

  @override
  String get chartRangeAll => 'All';

  @override
  String get chartRangeSpoken1M => '1 month';

  @override
  String get chartRangeSpoken3M => '3 months';

  @override
  String get chartRangeSpoken6M => '6 months';

  @override
  String get chartRangeSpoken1Y => '1 year';

  @override
  String get chartRangeSpokenAll => 'All time';

  @override
  String get chartTimeframe => 'Timeframe';

  @override
  String chartTimeframeSpoken(String window) {
    return 'Timeframe, $window';
  }

  @override
  String get chartTimeframePrevious => 'Previous timeframe';

  @override
  String get chartTimeframeNext => 'Next timeframe';

  @override
  String get chartTimeframeThisWeek => 'This week';

  @override
  String get chartTimeframeLastWeek => 'Last week';

  @override
  String get chartTimeframeThisMonth => 'This month';

  @override
  String get chartTimeframeLastMonth => 'Last month';

  @override
  String get chartTimeframeThisYear => 'This year';

  @override
  String get chartTimeframeLastYear => 'Last year';

  @override
  String get chartRangeCustomItem => 'Custom…';

  @override
  String get chartValue => 'Value';

  @override
  String get chartValueNameHint => 'Name';

  @override
  String get chartFoundBy => 'Found by';

  @override
  String get chartByLabel => 'Label';

  @override
  String get chartByPattern => 'Pattern';

  @override
  String get chartLabelHint => 'Label, like kg';

  @override
  String get chartPatternHint => 'Pattern';

  @override
  String get chartFoundInNotes => 'Found in your notes';

  @override
  String get chartNothingFound => 'Nothing found yet';

  @override
  String chartPreviewValues(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString values',
      one: '$countString value',
    );
    return '$_temp0';
  }

  @override
  String chartPreviewNoDate(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString lines without a date',
      one: '$countString line without a date',
    );
    return '$_temp0';
  }

  @override
  String chartPreviewAfterToday(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString after today',
      one: '$countString after today',
    );
    return '$_temp0';
  }

  @override
  String chartPreviewSkipped(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString lines left out',
      one: '1 line left out',
    );
    return '$_temp0';
  }

  @override
  String get chartSkipHint => 'Leave out lines with: plan, goal…';

  @override
  String get chartSeveralADay => 'Several on one day';

  @override
  String get chartSeveralAWeek => 'Several in one week';

  @override
  String get chartSeveralAMonth => 'Several in one month';

  @override
  String get chartFoldLast => 'Last';

  @override
  String get chartFoldAverage => 'Average';

  @override
  String get chartFoldHighest => 'Highest';

  @override
  String get chartFoldLowest => 'Lowest';

  @override
  String get chartFoldTotal => 'Total';

  @override
  String get chartGoal => 'Goal';

  @override
  String chartColour(int number) {
    return 'Colour $number';
  }

  @override
  String get chartPatternRanOut => 'This pattern takes too long on these notes';

  @override
  String get chartSaveNeedsName => 'Name the chart first';

  @override
  String get chartSaveNeedsValue => 'Add a value first';

  @override
  String get chartSaveFailed => 'Couldn\'t save the chart';

  @override
  String get charts => 'Charts';

  @override
  String get chartsRowDesc => 'Numbers from notes over time';

  @override
  String chartsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count charts',
      one: '1 chart',
      zero: 'No charts',
    );
    return '$_temp0';
  }

  @override
  String get noChartOpen => 'No chart open';

  @override
  String get noCheckOpen => 'No check open';

  @override
  String get chart => 'Chart';

  @override
  String get chartLatest => 'Latest';

  @override
  String get chartChange => 'Change';

  @override
  String get chartLow => 'Low';

  @override
  String get chartHigh => 'High';

  @override
  String get chartFactAverage => 'Average';

  @override
  String chartLatestOn(String date) {
    return 'Latest · $date';
  }

  @override
  String chartKeyTrend(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Trend, $count days',
      one: 'Trend, $count day',
    );
    return '$_temp0';
  }

  @override
  String chartReadingTrend(String date, String value) {
    return '$date · trend $value';
  }

  @override
  String chartToGoalOf(String goal) {
    return 'to goal $goal';
  }

  @override
  String get chartBackToLatest => 'Back to latest';

  @override
  String get chartNoneInRange => 'No values in this range';

  @override
  String chartSpokenLatest(
    String name,
    String range,
    String value,
    String date,
  ) {
    return '$name, $range. Latest $value on $date.';
  }

  @override
  String chartSpokenLatestBucket(
    String name,
    String range,
    String value,
    String bucket,
  ) {
    return '$name, $range. Latest $value, $bucket.';
  }

  @override
  String chartSpokenFacts(
    String change,
    String low,
    String high,
    String average,
  ) {
    return 'Change $change. Low $low. High $high. Average $average.';
  }

  @override
  String chartSpokenMedian(String median) {
    return 'Median $median.';
  }

  @override
  String chartSpokenTrend(String value, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Trend $value, over $count days.',
      one: 'Trend $value, over $count day.',
    );
    return '$_temp0';
  }

  @override
  String chartSpokenGoal(String goal, String distance) {
    return 'Goal $goal, $distance to go.';
  }

  @override
  String get chartReferenceLines => 'Reference lines';

  @override
  String get chartReferenceAdd => 'Add line';

  @override
  String get chartReferenceLine => 'Reference line';

  @override
  String get chartReferenceNumberHint => 'Number';

  @override
  String get chartReferenceNeedsNumber => 'Enter a number first';

  @override
  String chartSpokenReference(String name, String value) {
    return '$name: line at $value.';
  }

  @override
  String chartSpokenReferenceUnnamed(String value) {
    return 'Line at $value.';
  }

  @override
  String chartSpokenEmpty(String name, String range) {
    return '$name, $range. No values.';
  }

  @override
  String chartSpokenOnlyLater(String name, String range, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name, $range. $countString after today.',
      one: '$name, $range. $countString after today.',
    );
    return '$_temp0';
  }

  @override
  String chartNewFull(int count) {
    return '$count charts at most';
  }

  @override
  String get chartActions => 'Chart actions';

  @override
  String chartReorder(String name) {
    return 'Reorder $name';
  }

  @override
  String chartNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes',
      one: '$countString note',
    );
    return '$_temp0';
  }

  @override
  String chartValuesCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString values',
      one: '$countString value',
    );
    return '$_temp0';
  }

  @override
  String get chartNewerVersion => 'Made by a newer version';

  @override
  String get chartsEmpty =>
      'A chart draws the numbers you keep in your notes — a weight on a line a day, say — over time.';

  @override
  String get chartDeleteTitle => 'Delete chart?';

  @override
  String chartDeleteBody(String name) {
    return '\"$name\" is removed. Your notes stay as they are.';
  }

  @override
  String get chartNoValuesTitle => 'No values yet';

  @override
  String get chartNoValuesLine => 'Lines with a date and a value show here.';

  @override
  String get chartOnlyFutureLine => 'Every value found is dated after today.';

  @override
  String get chartNoNotesTitle => 'No notes yet';

  @override
  String get chartNoNotesLine => 'Add the notes this chart reads.';

  @override
  String get chartNotesMissingTitle => 'Notes missing';

  @override
  String chartNotesNotFound(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes not found',
      one: '$countString note not found',
    );
    return '$_temp0';
  }

  @override
  String chartNoteNotAvailable(String title) {
    return '\"$title\" is not available yet';
  }

  @override
  String chartNotesNotAvailable(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes are not available yet',
      one: '$countString note is not available yet',
    );
    return '$_temp0';
  }

  @override
  String chartPatternSlow(String name) {
    return 'The pattern of \"$name\" takes too long';
  }

  @override
  String get chartOpensNote => 'Opens the note';

  @override
  String get pinCounter => 'Pin';

  @override
  String get unpinCounter => 'Unpin';

  @override
  String get addNote => 'Add Note';

  @override
  String get removeNote => 'Remove Note';

  @override
  String get removeNoteConfirm =>
      'Remove this note from the counter? The value will be lost.';

  @override
  String get noteAlreadyAdded => 'This note is already added';

  @override
  String get moveToFolder => 'Move to folder';

  @override
  String get selectDestinationFolder => 'Select Destination';

  @override
  String get moveToTitle => 'Move to…';

  @override
  String get currentlyIn => 'Currently in';

  @override
  String subfoldersOf(String name) {
    return 'Subfolders of $name';
  }

  @override
  String moveToDestination(String name) {
    return 'Move to $name';
  }

  @override
  String get rootFolder => 'Root';

  @override
  String get noteMoved => 'Note moved successfully';

  @override
  String get noteMoveFailed => 'Failed to move note';

  @override
  String get alreadyInThisFolder => 'Note is already in this folder';

  @override
  String get noFoldersAvailable => 'No folders available';

  @override
  String get noSubfolders => 'No subfolders here';

  @override
  String get back => 'Back';

  @override
  String get openFolder => 'Open folder';

  @override
  String get selectAsDestination => 'Select as destination';

  @override
  String get moveHere => 'Move Here';

  @override
  String get folderMoved => 'Folder moved successfully';

  @override
  String get folderMoveFailed => 'Failed to move folder';

  @override
  String get cannotMoveIntoSelf =>
      'Cannot move a folder into itself or its subfolder';

  @override
  String folderNameAlreadyExists(String name) {
    return 'A folder named \"$name\" already exists here';
  }

  @override
  String noteTitleAlreadyExists(String title) {
    return 'A note titled \"$title\" already exists here';
  }

  @override
  String moveSkippedDueToDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items were skipped because the destination already has items with the same name',
      one:
          '1 item was skipped because the destination already has an item with the same name',
    );
    return '$_temp0';
  }

  @override
  String get moveHistory => 'Move History';

  @override
  String get noMoveHistory => 'No recent moves';

  @override
  String get clearHistory => 'Clear History';

  @override
  String movedToTarget(String target) {
    return 'Moved to $target';
  }

  @override
  String get undone => 'Undone';

  @override
  String get moveUndone => 'Move undone';

  @override
  String get timeLessThanMinute => '<1m';

  @override
  String timeMinutes(int count) {
    return '${count}m';
  }

  @override
  String timeHours(int count) {
    return '${count}h';
  }

  @override
  String timeDays(int count) {
    return '${count}d';
  }

  @override
  String get originalLocationGone => 'Original location no longer exists';

  @override
  String get moveUndoCanceled => 'Restore canceled';

  @override
  String get clearMoveHistoryConfirm =>
      'Clear all move history? This cannot be undone.';

  @override
  String get searchFolders => 'Search folders';

  @override
  String get noFoldersFound => 'No folders found';

  @override
  String get recentDestinations => 'Recent';

  @override
  String itemsMoved(int count) {
    return '$count items moved';
  }

  @override
  String get moveSelected => 'Move';

  @override
  String get deleteSelected => 'Delete';

  @override
  String deleteSelectedConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count selected items? This cannot be undone.',
      one: 'Delete 1 selected item? This cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get linkOpenFailed => 'Couldn\'t open link';

  @override
  String get linkSchemeNotAllowed => 'Link type not supported';

  @override
  String linkOpenPrompt(String target) {
    return 'Open $target?';
  }

  @override
  String get linkOpenAction => 'Open';

  @override
  String wikiLinkNoteNotFound(String title) {
    return 'No note titled \"$title\"';
  }

  @override
  String get moneySection => 'Money ledger';

  @override
  String get moneyLedgerEnabledLabel => 'Enable money ledger';

  @override
  String get moneyLedgerEnabledDesc =>
      'Render \$ money lines in notes and on the calendar';

  @override
  String get moneyStartBalance => 'Start balance';

  @override
  String get moneyStartBalanceDesc =>
      'Every note\'s ledger starts from this amount';

  @override
  String get moneyCurrencySymbolLabel => 'Currency symbol';

  @override
  String get moneyCurrencySymbolDesc =>
      'Shown on computed amounts (e.g. lei, €, \$)';

  @override
  String get moneyCurrencySuffixLabel => 'Symbol after amount';

  @override
  String get moneyCurrencySuffixDesc => '12.50 lei instead of lei12.50';

  @override
  String get moneyPerNoteCurrency => 'Per-note currency';

  @override
  String get useGlobalCurrency => 'Use global currency';

  @override
  String get moneyCustomSymbol => 'Custom…';

  @override
  String get moneyDetailTitle => 'Ledger';

  @override
  String get moneyErrorMissingAmount => 'missing amount after \":\"';

  @override
  String get moneyErrorUnknownColour => 'unknown colour name';

  @override
  String get moneyErrorInvalidAmount => 'invalid amount';

  @override
  String get moneyErrorInvalidCount => 'invalid count';

  @override
  String get moneyErrorDivideByZero => 'divide by zero';

  @override
  String get moneyErrorAmountTooLarge =>
      'amount too large (max 99,999,999,999.99)';

  @override
  String get moneyErrorTooManyDecimals => 'too many decimals';

  @override
  String moneyDaySummaryTitle(String amount) {
    return 'Money: $amount';
  }

  @override
  String get markdownColorsTitle => 'Text colors';

  @override
  String get markdownColorsSubtitle => 'Colors for text and highlights';

  @override
  String get editColors => 'Edit colors';

  @override
  String get markdownColorsHowTo =>
      'Type a color name before the text. Unknown names stay plain.';

  @override
  String get markdownColorsSampleText => 'sample text';

  @override
  String get markdownColorsFallbackNote =>
      'Custom colors are adjusted automatically when they would be unreadable on the current theme.';

  @override
  String get markdownColorsPresets => 'Presets';

  @override
  String get markdownColorsCustom => 'Custom colors';

  @override
  String get markdownColorsEmpty => 'No custom colors yet. Tap + to add one.';

  @override
  String get markdownColorsEmptyMac =>
      'No custom colors yet. Click + to add one.';

  @override
  String get markdownColorsNameTitle => 'Color name';

  @override
  String get markdownColorsNameHint => 'lowercase letters, digits, - and _';

  @override
  String get markdownColorsNameInvalid =>
      'Enter a name using letters, digits, - or _';

  @override
  String get markdownColorsRecolor => 'Change color';

  @override
  String get markdownColorsRename => 'Rename';

  @override
  String get markdownColorsDelete => 'Delete';

  @override
  String get markdownColorsDeleteTitle => 'Delete color';

  @override
  String get markdownColorsOverridden => 'Overridden by a custom color';

  @override
  String markdownColorsNameTaken(String name) {
    return '\"$name\" is already used';
  }

  @override
  String markdownColorsLimitReached(int count) {
    return 'Color limit reached ($count)';
  }

  @override
  String markdownColorsDeleteMessage(String name) {
    return 'Delete \"$name\"? Notes using it will show plain text.';
  }

  @override
  String get upcomingEvents => 'Upcoming';

  @override
  String get upcomingSearchHint => 'Search events';

  @override
  String get upcomingClearSearch => 'Clear search';

  @override
  String get upcomingEventDisplayTitle => 'Event rows';

  @override
  String get upcomingEventDisplayEveryOccurrence => 'Every one';

  @override
  String get upcomingEventDisplayPerEvent => 'Per event';

  @override
  String get upcomingEventDisplaySummary => 'One card';

  @override
  String upcomingEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events',
      one: '1 event',
    );
    return '$_temp0';
  }

  @override
  String get upcomingFastingDisplayTitle => 'Fasting rows';

  @override
  String get upcomingFastingDisplayEveryDay => 'Every day';

  @override
  String get upcomingFastingDisplayPeriods => 'Periods';

  @override
  String get upcomingFastingDisplaySummary => 'One card';

  @override
  String get upcomingHolidayDisplayTitle => 'Holiday rows';

  @override
  String get upcomingHolidayDisplayEveryDay => 'Every day';

  @override
  String get upcomingHolidayDisplaySummary => 'One card';

  @override
  String upcomingHolidayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count holidays',
      one: '1 holiday',
    );
    return '$_temp0';
  }

  @override
  String get upcomingShowAllDays => 'Show every day';

  @override
  String get upcomingFollowSelectedDay => 'Start from selected day';

  @override
  String upcomingCollapsedTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count× in window',
      one: '1× in window',
    );
    return '$_temp0';
  }

  @override
  String upcomingFastingSpanDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String upcomingAnchorFrom(String date) {
    return 'from $date';
  }

  @override
  String get upcomingRemoveFilter => 'Remove filter';

  @override
  String get upcomingResetAnchor => 'Back to today';

  @override
  String get upcomingSectionDisplay => 'Display';

  @override
  String get upcomingShowEvents => 'Events';

  @override
  String get upcomingEventsHidden => 'No events';

  @override
  String get upcomingPeriod => 'Period';

  @override
  String upcomingPeriodDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get upcomingPeriodRestOfYear => 'Rest of year';

  @override
  String get upcomingPeriodWholeYear => 'This year';

  @override
  String get upcomingPeriodCustom => 'Custom range…';

  @override
  String get upcomingPriority => 'Priority';

  @override
  String get upcomingPriorityAny => 'Any';

  @override
  String get upcomingNoEvents => 'Nothing coming up';

  @override
  String get upcomingDidYouMean => 'Did you mean';

  @override
  String get upcomingNoEventsHint => 'Try a longer period or a lower priority';

  @override
  String get upcomingToday => 'Today';

  @override
  String get upcomingTomorrow => 'Tomorrow';

  @override
  String get upcomingEditEvent => 'Edit event';

  @override
  String get upcomingShowHolidays => 'Holidays';

  @override
  String get upcomingShowFasting => 'Fasting';

  @override
  String get upcomingEventType => 'Events';

  @override
  String get upcomingEventTypeAll => 'All';

  @override
  String get upcomingEventTypeRecurring => 'Recurring';

  @override
  String get upcomingEventTypeOneTime => 'One-time';

  @override
  String get upcomingFilters => 'Filters';

  @override
  String get panelExpand => 'Expand panel';

  @override
  String get panelShowCalendar => 'Show calendar';

  @override
  String get panelModeDay => 'Day';

  @override
  String get panelModeTimeline => 'Timeline';

  @override
  String get timelineEmptyHint =>
      'Events with a start time appear on the timeline';

  @override
  String get exportEventsIcs => 'Export events (.ics)';

  @override
  String get exportingEvents => 'Exporting events...';

  @override
  String get eventsExportError => 'Could not export events';

  @override
  String eventsExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events exported',
      one: '1 event exported',
      zero: 'No events exported',
    );
    return '$_temp0';
  }

  @override
  String get searchShortcuts => 'Search shortcuts';

  @override
  String get shortcutCategory => 'Category';

  @override
  String get setCategory => 'Set category';

  @override
  String get uncategorized => 'Uncategorized';

  @override
  String get categoryHint => 'e.g. Push day';

  @override
  String get noCategory => 'No category';

  @override
  String get existingCategories => 'Existing categories';

  @override
  String get clearFilters => 'Clear';

  @override
  String get clearSearchToReorder => 'Clear search and filters to reorder';

  @override
  String get noShortcutsMatchFilter => 'No shortcuts match';

  @override
  String shortcutCountFiltered(int shown, int total) {
    return '$shown / $total';
  }

  @override
  String get collapseAll => 'Collapse all';

  @override
  String get expandAll => 'Expand all';

  @override
  String get searchUtilityButtons => 'Search buttons';

  @override
  String get noMatchesFound => 'No matches';

  @override
  String get searchSettings => 'Search settings';

  @override
  String settingsSectionCollapsedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count options',
      one: '1 option',
    );
    return '$_temp0';
  }

  @override
  String get hapticFeedbackKeywords => 'vibration, buzz, rumble';

  @override
  String get autoSaveKeywords => 'backup, persist, write';

  @override
  String get wordWrapKeywords => 'line, overflow, break';

  @override
  String get swipeKeywords => 'gesture, slide, drag';

  @override
  String get liveMarkdownKeywords => 'preview, render, format';

  @override
  String get lineNumbersKeywords => 'gutter, numbering';

  @override
  String get confirmDeleteKeywords => 'trash, remove, prompt';

  @override
  String get performanceKeywords => 'speed, lag, chunk, fast';

  @override
  String get cursorKeywords => 'caret, current line';

  @override
  String get keyboardKeywords => 'typing, input';

  @override
  String get sharingSettings => 'Sync & sharing';

  @override
  String get accountSection => 'Account';

  @override
  String get signInWithGoogle => 'Sign in with Google';

  @override
  String get signOut => 'Sign out';

  @override
  String get notSignedIn => 'Not signed in';

  @override
  String get signingIn => 'Signing in…';

  @override
  String get syncUnavailablePlatform => 'Not available on this platform';

  @override
  String get syncUnavailablePlatformDesc =>
      'Sharing works on Android, iOS and macOS. Your data stays on this device.';

  @override
  String syncConflictCopyTitle(String title, DateTime dateTime) {
    final intl.DateFormat dateTimeDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_Hm();
    final String dateTimeString = dateTimeDateFormat.format(dateTime);

    return '$title (conflict copy, $dateTimeString)';
  }

  @override
  String get syncNoteUpdatedElsewhere => 'Updated from another device';

  @override
  String get syncNoteConflictCopyFiled =>
      'Another device\'s version was saved as a copy';

  @override
  String get syncNoteDeletedElsewhere => 'Deleted on another device';

  @override
  String get syncNoteKeptAsNew =>
      'Deleted on another device — your text was kept as a new note';

  @override
  String get syncNoteConflictCopyFailed =>
      'Couldn\'t save a copy — your text is kept and the next save tries again';

  @override
  String get syncNoteKeptAsNewFailed =>
      'Deleted on another device — couldn\'t keep your text as a new note yet; the next save tries again';

  @override
  String get signInFailed => 'Sign-in failed';

  @override
  String get authSignOutFailed => 'Sign-out failed';

  @override
  String get authSignOutFailedRetry => 'Sign-out failed — try again';

  @override
  String get authErrorOffline =>
      'No connection. Check your network and try again.';

  @override
  String get authErrorUnavailable => 'Sign-in is not available here';

  @override
  String get authErrorNotSupported =>
      'Google Sign-In is not available on this device';

  @override
  String get authErrorUnknown => 'Sign-in failed. Try again.';

  @override
  String get retry => 'Retry';

  @override
  String get sharingKeywords =>
      'cloud, sync, account, google, login, share, partner, pairing, code, invite, unpair';

  @override
  String get syncSection => 'Sync';

  @override
  String get syncKeywords =>
      'cloud, sync, devices, phone, tablet, space, merge, download, upload, status, offline, stop, automatic, manual, delete';

  @override
  String get syncThisDatabase => 'Sync this database';

  @override
  String get syncThisDatabaseDesc =>
      'Your other devices signed in to this account get every change, and send theirs';

  @override
  String get syncSignInFirst => 'Sign in to sync this database';

  @override
  String get syncThisDatabaseUnavailable =>
      'Sync isn\'t available in this version of ANTA';

  @override
  String get syncUpToDate => 'Up to date';

  @override
  String get syncWaitingFirst => 'Waiting for the first sync';

  @override
  String syncSending(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sending $countString changes',
      one: 'Sending 1 change',
      zero: 'Sending changes',
    );
    return '$_temp0';
  }

  @override
  String get syncReceiving => 'Receiving changes';

  @override
  String syncDownloading(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Downloading — $countString items so far',
      one: 'Downloading — 1 item so far',
    );
    return '$_temp0';
  }

  @override
  String syncUpdatingNotes(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Finishing update — notes $doneString of $totalString';
  }

  @override
  String get syncUpdating => 'Finishing update';

  @override
  String syncUpdatingSending(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Finishing update — sending $doneString of $totalString';
  }

  @override
  String get syncOffline => 'Offline — will retry';

  @override
  String get syncRetrying => 'Couldn\'t sync — will retry';

  @override
  String get syncOfflineManual => 'Offline — couldn\'t sync';

  @override
  String get syncFailedManual => 'Couldn\'t sync';

  @override
  String get syncManualIdle => 'Syncs when you tap “Sync now”';

  @override
  String get syncManualIdleMac => 'Syncs when you click “Sync now”';

  @override
  String get syncPausedQuota => 'Paused — daily limit reached';

  @override
  String syncPausedQuotaUntil(String time) {
    return 'Paused until $time — daily limit reached';
  }

  @override
  String get syncPausedSignedOut => 'Paused — signed out';

  @override
  String get syncPausedOtherAccount =>
      'Paused — this database syncs with another account';

  @override
  String get syncPausedAppOutdated => 'Paused — update ANTA on this device';

  @override
  String get syncPausedNoAccess => 'Paused — the cloud copy can\'t be reached';

  @override
  String get syncPausedSpaceDeleted => 'Paused — the cloud copy was deleted';

  @override
  String get drawerAccountNotSyncing => 'Not syncing';

  @override
  String get drawerSyncPausedQuota => 'Paused — daily limit';

  @override
  String drawerSyncPausedQuotaUntil(String time) {
    return 'Paused until $time';
  }

  @override
  String get drawerSyncPausedOtherAccount => 'Paused — another account';

  @override
  String get drawerSyncPausedAppOutdated => 'Paused — update ANTA';

  @override
  String get drawerSyncPausedNoAccess => 'Paused — no access';

  @override
  String get drawerSyncPausedSpaceDeleted => 'Paused — cloud copy deleted';

  @override
  String get drawerSyncRetrying => 'Couldn\'t sync — will retry';

  @override
  String drawerSyncUpdating(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Finishing update ($doneString of $totalString)';
  }

  @override
  String get drawerSyncUpdatingNoTotal => 'Finishing update';

  @override
  String syncLastSynced(String time) {
    return 'Last synced $time';
  }

  @override
  String get syncNeverSynced => 'Not synced yet';

  @override
  String syncPendingCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString changes waiting',
      one: '1 change waiting',
    );
    return '$_temp0';
  }

  @override
  String syncDetailsWaiting(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString waiting',
      one: '1 waiting',
    );
    return '$_temp0';
  }

  @override
  String syncParkedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString held back',
      one: '1 held back',
    );
    return '$_temp0';
  }

  @override
  String get syncHeldBackRefused => 'Refused by the cloud copy';

  @override
  String get syncHeldBackUnencodable => 'Couldn\'t be prepared for sending';

  @override
  String get syncHeldBackAwaitingText => 'Waiting for its text';

  @override
  String get syncHeldBackSharedParent =>
      'Waiting for its folder, event or category';

  @override
  String get syncHeldBackUnreadable => 'Couldn\'t be read from the cloud copy';

  @override
  String syncHeldBackDeleted(String kind, String reason) {
    String _temp0 = intl.Intl.selectLogic(kind, {'other': 'Deleted'});
    return '$_temp0 · $reason';
  }

  @override
  String syncHeldBackKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'note': 'A note',
      'folder': 'A folder',
      'event': 'A calendar event',
      'category': 'A calendar category',
      'counter': 'A counter',
      'template': 'An event template',
      'view': 'A saved view',
      'filter': 'A saved filter',
      'digest': 'A digest',
      'vocabulary': 'A vocabulary list',
      'check': 'A check',
      'chart': 'A chart',
      'other': 'An item',
    });
    return '$_temp0';
  }

  @override
  String syncHeldBackMoreHeld(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'And $countString more still held back',
      one: 'And 1 more still held back',
    );
    return '$_temp0';
  }

  @override
  String syncHeldBackMoreSynced(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The other $countString were synced',
      one: 'The other one was synced',
    );
    return '$_temp0';
  }

  @override
  String syncHeldBackSynced(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {'other': 'Synced'});
    return '$_temp0';
  }

  @override
  String get syncHeldBackAllDone => 'All synced';

  @override
  String get syncHeldBackIntro => '“Sync now” tries these again.';

  @override
  String get syncHeldBackIntroDone => 'Nothing is held back any more.';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncAutomatic => 'Sync automatically';

  @override
  String get syncAutomaticOnDesc =>
      'Changes sync while the app is open, and when you leave it';

  @override
  String get syncAutomaticOffDesc => 'Only when you tap “Sync now”';

  @override
  String get syncAutomaticOffDescMac => 'Only when you click “Sync now”';

  @override
  String get syncStop => 'Stop syncing';

  @override
  String get syncStopConfirmTitle => 'Stop syncing this database?';

  @override
  String get syncStopConfirmBody =>
      'This device stops sending and receiving changes for this database. The copy in the cloud stays, and your other devices keep it.';

  @override
  String get syncStopConfirmAction => 'Stop syncing';

  @override
  String get syncStopFailed => 'Syncing couldn\'t be stopped — try again';

  @override
  String get syncStopConfirmBodyDeleted =>
      'This database\'s cloud copy was deleted. This device keeps everything and stops trying to sync.';

  @override
  String get syncDeleteCloud => 'Delete cloud copy';

  @override
  String get syncDeleteCloudDesc =>
      'Removes it from your account. This device keeps everything.';

  @override
  String syncDeleteCloudProgress(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items removed',
      one: '1 item removed',
      zero: 'Starting…',
    );
    return '$_temp0';
  }

  @override
  String get syncDeleteCloudConfirmTitle =>
      'Delete this database\'s cloud copy?';

  @override
  String get syncDeleteCloudConfirmBody =>
      'The copy is removed from your account for good, and this database stops syncing. Nothing is deleted on this device. Your other devices keep what they hold and stop syncing too.';

  @override
  String get syncDeleteCloudConfirmAction => 'Delete cloud copy';

  @override
  String get syncDeleteCloudDone => 'Cloud copy deleted';

  @override
  String get syncDeletionSection => 'Cloud copy deletion';

  @override
  String get syncDeleteCloudRunning => 'Deleting cloud copy';

  @override
  String get syncDeleteCloudFinish => 'Finish deleting';

  @override
  String get syncDeleteCloudFinishUpdate => 'Update ANTA to finish';

  @override
  String syncDeleteCloudFinishDesc(String space) {
    return 'Partly deleted from your account: “$space”';
  }

  @override
  String syncDeleteCloudFinishMany(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString cloud copies are partly deleted from your account',
      one: '1 cloud copy is partly deleted from your account',
    );
    return '$_temp0';
  }

  @override
  String get syncDeleteAccount => 'Delete account';

  @override
  String get syncDeleteAccountDesc =>
      'Removes the account and all its cloud copies. This device keeps everything.';

  @override
  String get syncDeleteAccountConfirmTitle => 'Delete your account?';

  @override
  String get syncDeleteAccountConfirmBody =>
      'Every cloud copy of this account is removed for good, sharing with your partner ends, and the account itself is deleted. Nothing is deleted on this device. Google will ask you to sign in once more.';

  @override
  String get syncDeleteAccountRunning => 'Deleting account';

  @override
  String get syncDeleteAccountFinish => 'Finish deleting account';

  @override
  String get syncDeleteAccountFinishDesc => 'Sign in again to finish';

  @override
  String get syncDeleteAccountDone => 'Account deleted';

  @override
  String get syncFailedOtherAccount =>
      'That is another account — nothing was deleted';

  @override
  String get syncDeleteAccountFailed =>
      'The account couldn\'t be deleted — try again';

  @override
  String get syncFailedAccountDeleting =>
      'This account is being deleted — finish that, or sign out to keep the account';

  @override
  String get signOutConfirmDeleting =>
      'Sign out? Your account stays. Cloud copies already being deleted are still removed.';

  @override
  String get syncPickerSpaces => 'Cloud spaces';

  @override
  String get syncPickerTitle => 'Choose a space';

  @override
  String syncPickerLastUsed(String time) {
    return 'Last used $time';
  }

  @override
  String get syncPickerNotUsed => 'Not used yet';

  @override
  String syncPickerHeldBy(String database) {
    return 'Synced by “$database” on this device';
  }

  @override
  String syncPickerMerge(String space) {
    return 'Merge this database into “$space”';
  }

  @override
  String get syncPickerMergeSelected =>
      'Merge this database into the selected space';

  @override
  String syncPickerDownload(String space) {
    return 'Download “$space” into a new database';
  }

  @override
  String get syncPickerDownloadSelected =>
      'Download the selected space into a new database';

  @override
  String syncPickerJoin(String space) {
    return 'Sync with “$space”';
  }

  @override
  String get syncPickerUpload => 'Upload this database as a new space';

  @override
  String get syncFailedOffline =>
      'You\'re offline — try again once you\'re connected';

  @override
  String get syncFailedQuota =>
      'Today\'s sync limit is reached — try again tomorrow';

  @override
  String get syncFailedPermission =>
      'The cloud refused this — check you\'re signed in to the right account, or that sync is set up in the cloud';

  @override
  String get syncFailedSpaceGone =>
      'That cloud space no longer exists — pick another, or upload this database as a new space';

  @override
  String get syncFailedAppOutdated =>
      'A newer ANTA wrote to this cloud copy — update the app first';

  @override
  String get syncFailedSuspended =>
      'A restore is running — try again when it finishes';

  @override
  String get syncFailedAlreadyBound =>
      'This database already syncs — stop syncing it first';

  @override
  String syncFailedHeld(String database) {
    return 'The database “$database” on this device already syncs with that space';
  }

  @override
  String get syncFailedHeldUnnamed =>
      'Another database on this device already syncs with that space';

  @override
  String get syncFailedInvalidName => 'A space name needs 1 to 100 characters';

  @override
  String get syncFailedNewDatabase =>
      'The new database couldn\'t be created — nothing changed';

  @override
  String get syncFailedUnknown => 'Sync couldn\'t be turned on — try again';

  @override
  String syncMergeConfirmTitle(String space) {
    return 'Merge into “$space”?';
  }

  @override
  String get syncMergeConfirmBody =>
      'Rows this database and the cloud both hold take the cloud\'s version. Rows only here are uploaded.';

  @override
  String get syncMergeConfirmAction => 'Merge';

  @override
  String syncUnboundAsCopyOf(String database) {
    return 'Stopped syncing — a copy of “$database” already syncs with this space';
  }

  @override
  String get syncBusyLabel => 'Working…';

  @override
  String syncAnnounceBound(String space) {
    return 'Syncing with “$space”';
  }

  @override
  String get syncAnnounceBoundUnnamed => 'Syncing this database';

  @override
  String get syncAnnounceStopped => 'Stopped syncing';

  @override
  String get aboutDescription =>
      'An offline-first personal tracker: folders, markdown notes, a money ledger, counters, and a calendar.';

  @override
  String get pairingSection => 'Pairing';

  @override
  String get pairingNotPaired => 'Not paired';

  @override
  String get pairingNotPairedDesc => 'Share with someone';

  @override
  String get pairingSignInFirst => 'Sign in to share';

  @override
  String get pairingWaiting => 'Waiting for your partner';

  @override
  String pairingPairedWith(String name) {
    return 'Paired with $name';
  }

  @override
  String get pairingPairedDesc => 'Linked. Nothing is shared yet.';

  @override
  String get pairingPartnerUnknown => 'Paired';

  @override
  String get pairingTitle => 'Pair with someone';

  @override
  String get pairingGenerateCode => 'Create a code';

  @override
  String get pairingCodeIntro =>
      'Read this code to the other person. It works once.';

  @override
  String pairingCodeExpiresIn(String time) {
    return 'Expires in $time';
  }

  @override
  String get pairingCodeExpired => 'This code expired';

  @override
  String get copy => 'Copy';

  @override
  String get share => 'Share';

  @override
  String get pairingCodeCopied => 'Code copied';

  @override
  String pairingShareMessage(String code) {
    return 'Pair with me in ANTA using this code: $code';
  }

  @override
  String get pairingEnterCode => 'Enter their code';

  @override
  String get pairingCodeHint => 'XXXX-XXXX';

  @override
  String get pairingConnect => 'Connect';

  @override
  String get pairingOr => 'or';

  @override
  String get unpair => 'Unpair';

  @override
  String pairingUnpairConfirm(String name) {
    return 'Stop sharing with $name? Your notes and events stay on this device. Nothing new will be shared.';
  }

  @override
  String get pairingEndedTitle => 'Sharing ended';

  @override
  String pairingEndedBy(String name) {
    return '$name ended sharing. Your notes and events stay on this device.';
  }

  @override
  String get pairingEndedByPartner =>
      'Your partner ended sharing. Your notes and events stay on this device.';

  @override
  String pairingSignOutConfirm(String name) {
    return 'Sign out? Sharing with $name stops until you sign in again.';
  }

  @override
  String get signOutConfirm => 'Sign out of this account?';

  @override
  String get pairingErrorOffline =>
      'No connection. Pairing needs to be online.';

  @override
  String get pairingErrorNotSignedIn => 'Sign in first';

  @override
  String get pairingErrorUnavailable => 'Pairing is not available here';

  @override
  String get pairingErrorCodeInvalid =>
      'That code is not valid any more. Ask for a new one.';

  @override
  String get pairingErrorOwnCode => 'That is your own code';

  @override
  String get pairingErrorAlreadyPaired => 'You are already paired';

  @override
  String get pairingErrorPermissionDenied => 'Not allowed';

  @override
  String get pairingErrorUnknown => 'Pairing failed';

  @override
  String get colorPaletteTitle => 'Colors';

  @override
  String get colorPaletteDesc =>
      'Every color the calendar\'s pickers offer. Colors you add show up in all of them.';

  @override
  String get colorPaletteDefaultsLabel => 'Built-in colors';

  @override
  String get colorPaletteCustomLabel => 'Your colors';

  @override
  String get colorPaletteEmpty =>
      'No colors of your own yet. Add one and it appears in every picker.';

  @override
  String get colorPaletteReset => 'Reset colors';

  @override
  String get colorPaletteResetConfirm =>
      'Delete all the colors you added and keep only the built-in ones?';

  @override
  String get colorPaletteResetDone => 'Palette reset';

  @override
  String get colorPaletteFull =>
      'Your palette is full. Delete a color to add another.';

  @override
  String get colorAlreadyInPalette => 'That color is already in the palette';

  @override
  String colorPaletteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count colors of your own',
      one: '1 color of your own',
      zero: 'No colors of your own',
    );
    return '$_temp0';
  }

  @override
  String get addColor => 'Add color';

  @override
  String get editColor => 'Edit color';

  @override
  String get deleteColor => 'Delete color';

  @override
  String get deleteColorConfirm =>
      'Remove this color from the palette? Anything already using it keeps its color.';

  @override
  String get manageColors => 'Manage colors';

  @override
  String get colorHexLabel => 'Hex';

  @override
  String get colorHexInvalid => 'Enter a color like #3A7BDE';

  @override
  String get colorCopyHex => 'Copy hex code';

  @override
  String get colorHexCopied => 'Copied';

  @override
  String get colorPickerCurrent => 'Current color, tap to restore';

  @override
  String get colorPickerCurrentMac => 'Current color, click to restore';

  @override
  String get colorPickerNew => 'New color';

  @override
  String get colorHue => 'Hue';

  @override
  String get colorSaturationBrightness => 'Saturation and brightness';

  @override
  String colorSaturationBrightnessValue(int saturation, int brightness) {
    return 'Saturation $saturation%, brightness $brightness%';
  }

  @override
  String get colorReorder => 'Drag to reorder';

  @override
  String colorPaletteCapCount(int count, int max) {
    return '$count of $max';
  }

  @override
  String get colorModeSquare => 'Square';

  @override
  String get colorModeWheel => 'Wheel';

  @override
  String get colorBrightness => 'Brightness';

  @override
  String get colorHueSaturation => 'Hue and saturation';

  @override
  String colorHueSaturationValue(int hue, int saturation) {
    return 'Hue $hue°, saturation $saturation%';
  }

  @override
  String colorShowAll(int count) {
    return 'Show $count more colors';
  }

  @override
  String get eventColorCategoryDefault => 'Category color';

  @override
  String get dayListModeList => 'List';

  @override
  String get dayListModeMonth => 'Month';

  @override
  String get dayListModeYear => 'Year';

  @override
  String get dayListBackToYear => 'Back to months';

  @override
  String get dayListWholeMonth => 'Whole month';

  @override
  String get dayListEmptyMonth => 'Nothing this month';

  @override
  String get dayListEmptyRange => 'Nothing in this range';

  @override
  String get renderErrorTitle => 'This part of the screen could not be drawn';

  @override
  String renderErrorDetail(String error) {
    return 'Drag down or go back to close. Details: $error';
  }

  @override
  String get dayListPreviousMonth => 'Previous month';

  @override
  String get dayListNextMonth => 'Next month';

  @override
  String get dayListScopeUpcoming => 'Upcoming';

  @override
  String get dayListScopeThisYear => 'This year';

  @override
  String get dayListScopeCalendarYear => 'Calendar year';

  @override
  String get calendarOverview => 'Overview';

  @override
  String get calendarOverviewDesc => 'Events by category, year by year';

  @override
  String get calendarViewMenuTooltip => 'Switch view';

  @override
  String get overviewPeriod => 'Period';

  @override
  String get overviewPeriodThisWeek => 'This week';

  @override
  String get overviewPeriodThisMonth => 'This month';

  @override
  String get overviewPeriodLast12Months => 'Last 12 months';

  @override
  String get overviewPeriodLast90Days => 'Last 90 days';

  @override
  String get overviewPeriodAllTime => 'All time';

  @override
  String get overviewPeriodPrevious => 'Previous period';

  @override
  String get overviewPeriodNext => 'Next period';

  @override
  String overviewPeriodHome(String period) {
    return 'Back to $period';
  }

  @override
  String overviewCategoryTotal(String label, int count) {
    return '$label $count';
  }

  @override
  String get overviewListOptions => 'List options';

  @override
  String get overviewOrder => 'Order';

  @override
  String get overviewOrderOldestFirst => 'Oldest first';

  @override
  String get overviewOrderNewestFirst => 'Newest first';

  @override
  String get overviewRows => 'Rows';

  @override
  String get overviewRowsEveryOccurrence => 'Every occurrence';

  @override
  String get overviewRowsPerEvent => 'One per event';

  @override
  String get overviewViewsTitle => 'Saved views';

  @override
  String get overviewViewSaveCurrent => 'Save the current list';

  @override
  String overviewViewSaved(String name) {
    return 'Saved as \"$name\"';
  }

  @override
  String get overviewViewUpdate => 'Update to current list';

  @override
  String get overviewViewDelete => 'Delete saved view';

  @override
  String overviewViewDeleteConfirm(String name) {
    return 'Delete \"$name\"? The events it lists are untouched.';
  }

  @override
  String get overviewViewActions => 'Saved view options';

  @override
  String overviewViewLimitReached(int count) {
    return 'You can save up to $count views';
  }

  @override
  String get overviewViewSearchHint => 'Search saved views';

  @override
  String get overviewViewNoMatches => 'No saved view matches your search';

  @override
  String get overviewEmptyPeriod => 'Nothing in this period';

  @override
  String get overviewLoading => 'Loading more…';

  @override
  String overviewCapReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Showing the first $countString entries. Narrow the period to see the rest.';
  }

  @override
  String overviewEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events',
      one: '1 event',
    );
    return '$_temp0';
  }

  @override
  String overviewFastCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fasts',
      one: '1 fast',
    );
    return '$_temp0';
  }

  @override
  String overviewEventSpan(String first, String last) {
    return '$first – $last';
  }

  @override
  String get overviewScrubberLabel => 'Scroll by month';

  @override
  String get overviewYearScrubberLabel => 'Scroll by year';

  @override
  String get datePickerApply => 'Apply';

  @override
  String get datePickerRangeNone => 'Pick a start day';

  @override
  String get dayListJumpToToday => 'This month';

  @override
  String dayListMissedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missed',
      one: '1 missed',
    );
    return '$_temp0';
  }

  @override
  String get editorZoneToggleTask => 'Toggle task';

  @override
  String get editorZoneOpenLink => 'Open link';

  @override
  String get editorZoneOpenMoney => 'Open ledger details';

  @override
  String get editorZoneSearchTag => 'Search tag';

  @override
  String get editorZoneOpenWikiLink => 'Open linked note';

  @override
  String editorZoneToggleTaskNamed(String task) {
    return 'Toggle task: $task';
  }

  @override
  String editorZoneOpenLinkNamed(String link) {
    return 'Open link: $link';
  }

  @override
  String editorZoneOpenWikiLinkNamed(String note) {
    return 'Open linked note: $note';
  }

  @override
  String editorZoneSearchTagNamed(String tag) {
    return 'Search tag: $tag';
  }

  @override
  String get showAncestors => 'Show parent folders';

  @override
  String get labelAction => 'Label';

  @override
  String get labelSelected => 'Label';

  @override
  String get labelNone => 'No label';

  @override
  String get labelRed => 'Red';

  @override
  String get labelOrange => 'Orange';

  @override
  String get labelYellow => 'Yellow';

  @override
  String get labelGreen => 'Green';

  @override
  String get labelTeal => 'Teal';

  @override
  String get labelBlue => 'Blue';

  @override
  String get labelPink => 'Pink';

  @override
  String labelSemantics(String color) {
    return '$color label';
  }

  @override
  String get labelStyle => 'Label style';

  @override
  String get labelStyleDesc =>
      'How a labelled note or folder shows its colour in the list';

  @override
  String get labelStyleDot => 'Dot';

  @override
  String get labelStyleStripe => 'Edge stripe';

  @override
  String get labelStyleKeywords =>
      'colour, color, label, dot, stripe, edge, marker';

  @override
  String labelledNotesHeader(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names · $count notes',
      one: '$names · 1 note',
    );
    return '$_temp0';
  }

  @override
  String get alarmPageTitle => 'Alarm';

  @override
  String get alarmTestTitle => 'Test alarm';

  @override
  String get alarmStop => 'Stop';

  @override
  String alarmSnoozeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Snooze $count min',
      one: 'Snooze 1 min',
    );
    return '$_temp0';
  }

  @override
  String get alarmOpenEvent => 'Open event';

  @override
  String get alarmKeep => 'Keep';

  @override
  String get alarmKeepEvent => 'Keep the event';

  @override
  String get alarmKeptEvent => 'The event will be kept';

  @override
  String get alarmRemoveAfterCaption => 'Stop also removes this event';

  @override
  String alarmSwitchDatabase(String name) {
    return 'Switch to $name';
  }

  @override
  String alarmDatabaseSwitchedTitle(String name) {
    return 'Switched to $name';
  }

  @override
  String get alarmDatabaseSwitchedBody =>
      'Exit ANTA and open it again to see this event. The alarm keeps ringing until you stop it.';

  @override
  String get calendarAlertsSection => 'Alerts';

  @override
  String get alertsNotifications => 'Notifications';

  @override
  String get alertsNotificationsDesc =>
      'Needed for reminders and alarms to show';

  @override
  String get alertsFullScreenAlarms => 'Full-screen alarms';

  @override
  String get alertsFullScreenAlarmsDesc =>
      'Lets an alarm take over a locked screen';

  @override
  String get alertsBattery => 'Unrestricted battery';

  @override
  String get alertsBatteryDesc => 'Battery limits can delay or drop an alarm';

  @override
  String get alertsPermissionOn => 'On';

  @override
  String get alertsPermissionOff => 'Off';

  @override
  String get alertsTurnOn => 'Turn on';

  @override
  String get alertsOpenSettings => 'Open settings';

  @override
  String get alertsSnoozeLength => 'Snooze length';

  @override
  String alertsSnoozeLengthDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Snooze postpones an alert by $count minutes',
      one: 'Snooze postpones an alert by 1 minute',
    );
    return '$_temp0';
  }

  @override
  String get alertsSilenceAfter => 'Silence after';

  @override
  String alertsSilenceAfterDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'An unanswered alarm stops after $count minutes',
      one: 'An unanswered alarm stops after 1 minute',
    );
    return '$_temp0';
  }

  @override
  String get alertsNoticeLead => 'Upcoming alarm notice';

  @override
  String alertsNoticeLeadDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'A quiet notice $count minutes before an alarm, with Skip and Open',
      one: 'A quiet notice 1 minute before an alarm, with Skip and Open',
    );
    return '$_temp0';
  }

  @override
  String get alertsNoticeLeadOff => 'Off — no notice before an alarm';

  @override
  String alertsNoticeLeadHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'A quiet notice $count hours before an alarm, with Skip and Open',
      one: 'A quiet notice 1 hour before an alarm, with Skip and Open',
    );
    return '$_temp0';
  }

  @override
  String alertsUpcomingTitle(String time) {
    return 'Alarm at $time';
  }

  @override
  String alertsKindWhen(String kind, String when) {
    return '$kind · $when';
  }

  @override
  String alertsWhenOnDay(String when, String day) {
    return '$when, $day';
  }

  @override
  String alertsDayThenWhen(String day, String when) {
    return '$day · $when';
  }

  @override
  String get alertsSkipAction => 'Skip';

  @override
  String get alertsOpenAction => 'Open';

  @override
  String get alertsSessionInProgress => 'Session in progress';

  @override
  String alertsSessionUntil(String time) {
    return 'Until $time';
  }

  @override
  String get alertsSessionOpenNote => 'Open note';

  @override
  String alertsSkippedSnack(String title) {
    return 'Skipped $title';
  }

  @override
  String get alertsRecent => 'Recent';

  @override
  String get alertsHistoryRemoved => 'Removed event';

  @override
  String get alertsOutcomeRang => 'Rang';

  @override
  String get alertsOutcomeStopped => 'Stopped';

  @override
  String get alertsOutcomeSnoozed => 'Snoozed';

  @override
  String get alertsOutcomeMissed => 'Missed';

  @override
  String get alertsOutcomeDelivered => 'Delivered';

  @override
  String get alertsForceStopNote =>
      'Force stopping ANTA disarms every alarm until you open it again.';

  @override
  String get alertsTestAlarm => 'Test alarm in 10 s';

  @override
  String get alertsTestAlarmScheduled =>
      'Test alarm set for 10 seconds from now';

  @override
  String get alertsTestAlarmFailed => 'The alarm could not be scheduled';

  @override
  String get alertsReminderChannel => 'Reminders';

  @override
  String get alertsReminderChannelDesc =>
      'Event reminders you can snooze or dismiss';

  @override
  String get alertsAlarmChannel => 'Alarms';

  @override
  String get alertsAlarmChannelDesc => 'Event alarms that ring until stopped';

  @override
  String get alertsQuietChannel => 'Quiet notices';

  @override
  String get alertsQuietChannelDesc =>
      'Notices of upcoming and missed alarms and the session in progress, always silent';

  @override
  String get alertsDigestChannel => 'Digests';

  @override
  String get alertsDigestChannelDesc => 'Bundled summaries of upcoming events';

  @override
  String get digestAllCategories => 'Events';

  @override
  String digestCategoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String digestCountPeriod(int count, String period) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events $period',
      one: '1 event $period',
      zero: 'No events $period',
    );
    return '$_temp0';
  }

  @override
  String get digestPeriodToday => 'today';

  @override
  String get digestPeriodTomorrow => 'tomorrow';

  @override
  String get digestPeriodThisWeek => 'this week';

  @override
  String get digestPeriodNextWeek => 'next week';

  @override
  String get digestPeriodThisMonth => 'this month';

  @override
  String get digestPeriodNextMonth => 'next month';

  @override
  String digestPeriodSpan(String start, String end) {
    return 'from $start to $end';
  }

  @override
  String digestMoreCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more',
      one: '+1 more',
    );
    return '$_temp0';
  }

  @override
  String get digestsAdd => 'Add digest';

  @override
  String get digestNew => 'New digest';

  @override
  String get digestEdit => 'Edit digest';

  @override
  String get digestShows => 'Shows';

  @override
  String get digestShowsUpcoming => 'Upcoming';

  @override
  String get digestShowsWeekReport => 'The week just ended';

  @override
  String get digestShowsMonthReport => 'The month just ended';

  @override
  String get digestEvery => 'Every';

  @override
  String get digestOn => 'On';

  @override
  String digestOnDayOfMonth(String day) {
    String _temp0 = intl.Intl.selectLogic(day, {
      '1': '1st',
      '2': '2nd',
      '3': '3rd',
      '21': '21st',
      '22': '22nd',
      '23': '23rd',
      'other': '${day}th',
    });
    return '$_temp0';
  }

  @override
  String get digestAt => 'At';

  @override
  String get digestCovers => 'Covers';

  @override
  String get digestCoversSameDay => 'From that day';

  @override
  String get digestCoversNextDay => 'From the next day';

  @override
  String get digestIncludeEmpty => 'Also when empty';

  @override
  String get digestIncludeEmptyDesc => 'Send it when nothing is due';

  @override
  String digestNext(String when, String count) {
    return 'Next: $when · $count';
  }

  @override
  String get digestNextNone => 'Nothing to send yet';

  @override
  String get digestUnreadable => 'Saved by a newer version of the app';

  @override
  String digestNextFire(String when) {
    return 'next $when';
  }

  @override
  String digestOverLimit(int count) {
    return 'not armed, $count digests at most';
  }

  @override
  String get digestDelete => 'Delete digest';

  @override
  String get digestDeleteConfirm => 'Delete this digest?';

  @override
  String digestLimitReached(int count) {
    return 'You can keep up to $count digests';
  }

  @override
  String digestDescribeDaily(String time) {
    return 'Daily at $time';
  }

  @override
  String digestDescribeWeekly(String weekday, String time) {
    return 'Weekly on $weekday, $time';
  }

  @override
  String digestDescribeMonthly(String day, String time) {
    return 'Monthly on the $day, $time';
  }

  @override
  String digestDescribeWeeklyReport(String weekday, String time) {
    return 'Weekly report on $weekday, $time';
  }

  @override
  String digestDescribeMonthlyReport(String day, String time) {
    return 'Monthly report on the $day, $time';
  }

  @override
  String get digestReportWeeklyTitle => 'Weekly report';

  @override
  String get digestReportMonthlyTitle => 'Monthly report';

  @override
  String get digestPeriodLastWeek => 'last week';

  @override
  String get digestPeriodLastMonth => 'last month';

  @override
  String get digestReportReadyWeek => 'Last week\'s report is ready';

  @override
  String get digestReportReadyMonth => 'Last month\'s report is ready';

  @override
  String digestReportSummary(String categories, String facts) {
    return '$categories — $facts';
  }

  @override
  String get reportDigestGoalsLead => 'Goals';

  @override
  String get reportDigestDueLead => 'Due';

  @override
  String reportDigestGoalMet(String name, String value, String target) {
    return '$name $value of $target ✓';
  }

  @override
  String reportDigestGoalOver(String name, String value, String target) {
    return '$name $value (over $target)';
  }

  @override
  String reportDigestGoalPace(String name, String value, String target) {
    return '$name $value of $target';
  }

  @override
  String reportDigestGoalGap(String name, String since, String limit) {
    return '$name $since ($limit)';
  }

  @override
  String reportDigestGoalPeriods(String name, String periods) {
    return '$name $periods';
  }

  @override
  String reportDigestDueItem(String title, String phrase) {
    return '$title $phrase';
  }

  @override
  String get alertsDoneAction => 'Done';

  @override
  String get eventAlerts => 'Alerts';

  @override
  String get eventAlertAdd => 'Add alert';

  @override
  String get eventAlertRemove => 'Remove alert';

  @override
  String get eventAlertRemoveAfter => 'Remove after it rings';

  @override
  String get eventAlertRemoveAfterHint =>
      'The event is deleted once you stop the alarm. Undo is offered right after.';

  @override
  String get eventAlert => 'Alert';

  @override
  String get eventAlertTypeSection => 'Type';

  @override
  String get eventAlertModeNotify => 'Reminder';

  @override
  String get eventAlertModeRing => 'Alarm';

  @override
  String get eventAlertNotifyHint =>
      'Sits in the shade with Snooze and Done. Silent mode and Focus apply.';

  @override
  String get eventAlertRingHint =>
      'Plays on the alarm stream until you stop or snooze it.';

  @override
  String get eventAlertFullScreenOff =>
      'Full-screen alarms are off, so this rings as a banner instead of taking over the screen.';

  @override
  String get eventAlertWhenSection => 'When';

  @override
  String get eventAlertCustom => 'Custom';

  @override
  String get eventAlertCustomItem => 'Custom…';

  @override
  String get eventAlertUnitMinutes => 'Minutes';

  @override
  String get eventAlertUnitHours => 'Hours';

  @override
  String get eventAlertUnitDays => 'Days';

  @override
  String get eventAlertOffsetDecrement => 'Less time before';

  @override
  String get eventAlertOffsetIncrement => 'More time before';

  @override
  String get eventAlertOnTheDay => 'On the day';

  @override
  String get eventAlertTheDayBefore => 'The day before';

  @override
  String get eventAlertAWeekBefore => 'A week before';

  @override
  String get eventAlertTimeOfDay => 'Time of day';

  @override
  String eventAlertNext(String time) {
    return 'Next $time';
  }

  @override
  String eventAlertFromCategory(String category) {
    return 'From $category';
  }

  @override
  String get eventCategoryAlerts => 'Category alerts';

  @override
  String eventCategoryAlertsDesc(String category) {
    return 'Use the alerts set on $category';
  }

  @override
  String get categoryAlertsHint =>
      'Every event in this category gets these alerts.';

  @override
  String categoryAlertTimedCaption(String when) {
    return 'Timed events: $when';
  }

  @override
  String get categorySectionInUse => 'In use';

  @override
  String get categorySectionArchived => 'Archived';

  @override
  String get categoryRowArchived => 'Archived';

  @override
  String get categoryCaptionBuiltIn => 'Built in';

  @override
  String get categoryCaptionAlertsOn => 'Alerts on';

  @override
  String get categoryActions => 'Category options';

  @override
  String categoryReorderLabel(String name) {
    return 'Reorder $name';
  }

  @override
  String get categoryMoveUp => 'Move up';

  @override
  String get categoryMoveDown => 'Move down';

  @override
  String get categoryReorderLockedHint => 'Clear the search to reorder';

  @override
  String get categoryArchive => 'Archive';

  @override
  String get categoryRestore => 'Restore';

  @override
  String get categoryDeleteEllipsis => 'Delete…';

  @override
  String get categoryDeleteMoveTo => 'Move events to';

  @override
  String categoryDeleteImpactAlerts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alerts',
      one: '1 alert',
    );
    return '$_temp0';
  }

  @override
  String categoryDeleteImpactTemplates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count templates',
      one: '1 template',
    );
    return '$_temp0';
  }

  @override
  String categoryDeleteConsequences(String name) {
    return 'Saved views, digests and reports that pick only $name show nothing until you pick again.';
  }

  @override
  String get categoryDeleteAlertsRemoved => 'Its alerts are removed.';

  @override
  String get categoryDeleteTemplatesMove =>
      'Its templates move with the events.';

  @override
  String eventAlertCountdown(String kind, String duration) {
    return '$kind in $duration';
  }

  @override
  String eventAlertCountdownDays(int count, String kind) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$kind in $count days',
      one: '$kind in 1 day',
    );
    return '$_temp0';
  }

  @override
  String eventAlertCountdownDaysHours(int days, String kind, int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$kind in $days days $hours h',
      one: '$kind in 1 day $hours h',
    );
    return '$_temp0';
  }

  @override
  String get eventRemovedAfterAlert => 'removed after it rings';

  @override
  String get eventAlertEventRemoved => 'Event removed';

  @override
  String get alertsDefaultTimed => 'Timed events';

  @override
  String get alertsDefaultTimedDesc =>
      'The alert a new timed event starts with';

  @override
  String get alertsDefaultAllDay => 'All-day events';

  @override
  String get alertsDefaultAllDayDesc =>
      'The alert a new all-day event starts with';

  @override
  String get alertsDefaultNone => 'No alert';

  @override
  String get alertsDefaultRemove => 'No default alert';

  @override
  String get alertSettingsTitle => 'Alert settings';

  @override
  String get alertSettingsSectionDefaults => 'Defaults';

  @override
  String get alertSettingsSectionTiming => 'Sound and timing';

  @override
  String get alertSettingsCategoriesRow => 'Alerts per category';

  @override
  String get alertSettingsCategoriesDesc => 'Set on each category';

  @override
  String get fastingSettingsTitle => 'Fasting';

  @override
  String get fastingSectionTraditions => 'Traditions';

  @override
  String get fastingLookRow => 'Look on the calendar';

  @override
  String get fastingGreatFastsOffDesc =>
      'Off: only your weekly fast days, all year';

  @override
  String get fastingPracticeRow => 'Your practice';

  @override
  String get fastingTraditionsOff => 'Off';

  @override
  String get alertsSound => 'Alarm sound';

  @override
  String get alertsSoundDesc =>
      'What an alarm plays when its alert names no sound';

  @override
  String get alertSoundUseAppSetting => 'Use the app setting';

  @override
  String get alertSoundPhoneDefault => 'Phone\'s default alarm';

  @override
  String get alertSoundChooseFromPhone => 'Choose from phone';

  @override
  String get alertSoundFromPhone => 'Sound from phone';

  @override
  String get alertSoundUnavailable =>
      'Not on this phone — plays the phone\'s default alarm';

  @override
  String get alertSoundPickerUnavailable => 'This phone has no sound picker';

  @override
  String get alertsTitle => 'Alerts';

  @override
  String get alertsRowDesc => 'Upcoming reminders and alarms';

  @override
  String get alertsEmpty => 'No upcoming alerts';

  @override
  String get alertsEmptyDesc =>
      'Add a reminder or an alarm to an event and it shows up here.';

  @override
  String get alertsNotificationsOffBanner =>
      'Notifications are off. Reminders stay hidden, and an alarm rings without waking the screen.';

  @override
  String get alertsFullScreenOffBanner =>
      'Full-screen alarms are off. Alarms show as a banner on a locked phone.';

  @override
  String alertsSnoozedRow(String alert) {
    return 'Snoozed · $alert';
  }

  @override
  String get alertsCancelSnooze => 'Cancel snooze';

  @override
  String alertsToggleLabel(String title) {
    return 'Alert for $title';
  }

  @override
  String get alertsCancelAlarm => 'Cancel alarm';

  @override
  String alertsCancelAlarmConfirm(String title) {
    return '\"$title\" is removed after it rings, so cancelling the alarm removes the event.';
  }

  @override
  String get permissionsTitle => 'Permissions';

  @override
  String get permissionsRowDesc => 'What ANTA may do on this device';

  @override
  String permissionsRowAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count permissions are off',
      one: '1 permission is off',
    );
    return '$_temp0';
  }

  @override
  String get settingsHubTitle => 'Settings';

  @override
  String get settingsHubRowDesc => 'Everything you can change';

  @override
  String get howToUseAnta => 'How to use ANTA';

  @override
  String get guidePhoneNote => 'The guides show ANTA on the phone.';

  @override
  String get calendarReportRowDesc => 'How a week or a month went';

  @override
  String get calendarChecks => 'Checks';

  @override
  String get calendarChecksRowDesc => 'Rules you keep, week by week';

  @override
  String get calendarCheckAdd => 'Add check';

  @override
  String get calendarCheckEmpty =>
      'A check is a rule you keep — cardio 5 times a week, say. Each day, week, month or year it is kept or missed.';

  @override
  String calendarCheckAddFull(int max) {
    return 'You have $max checks — delete one to add another';
  }

  @override
  String get calendarCheckSaveFailed => 'Couldn\'t save the check';

  @override
  String get calendarCheckDeleteFailed => 'Couldn\'t delete the check';

  @override
  String calendarCheckSummaryKept(int count) {
    return '$count kept';
  }

  @override
  String calendarCheckSummaryMissed(int count) {
    return '$count missed';
  }

  @override
  String calendarCheckSummaryOpen(int count) {
    return '$count open';
  }

  @override
  String get calendarCheckScaleTooltip => 'Week, month or year';

  @override
  String get calendarCheckEveryDay => 'Every day';

  @override
  String get calendarCheckEveryWeek => 'Every week';

  @override
  String get calendarCheckEveryMonth => 'Every month';

  @override
  String get calendarCheckEveryYear => 'Every year';

  @override
  String get calendarCheckPausedSection => 'Paused';

  @override
  String get calendarCheckToday => 'Today';

  @override
  String get calendarCheckYears => 'Years';

  @override
  String calendarCheckLeaveOut(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Don\'t count this day',
      'week': 'Don\'t count this week',
      'month': 'Don\'t count this month',
      'year': 'Don\'t count this year',
      'other': 'Don\'t count this period',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckCountAgain(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Count this day again',
      'week': 'Count this week again',
      'month': 'Count this month again',
      'year': 'Count this year again',
      'other': 'Count this period again',
    });
    return '$_temp0';
  }

  @override
  String get calendarCheckNothingCounted => 'Nothing counted';

  @override
  String calendarCheckSampleAdded(String value) {
    return '+$value';
  }

  @override
  String get calendarCheckSampleAddedMissed => '+1 missed';

  @override
  String get calendarCheckSampleMissed => 'missed';

  @override
  String get calendarCheckSamplePlanned => 'planned';

  @override
  String get calendarCheckSampleNoNumber => 'no number found';

  @override
  String calendarCheckSampleSpokenAdded(String value) {
    return 'added $value';
  }

  @override
  String calendarCheckSampleTicked(int count) {
    return '$count ticked';
  }

  @override
  String get calendarCheckSoFar => 'So far';

  @override
  String get calendarCheckStreak => 'Streak';

  @override
  String get calendarCheckSince => 'Since';

  @override
  String calendarCheckPeriodCount(int count, String period) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString $_temp0',
      one: '1 $_temp1',
    );
    return '$_temp2';
  }

  @override
  String calendarCheckStreakBest(int best) {
    final intl.NumberFormat bestNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String bestString = bestNumberFormat.format(best);

    return 'best $bestString';
  }

  @override
  String calendarCheckKeptOfPeriods(int kept, int total, String period) {
    final intl.NumberFormat keptNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String keptString = keptNumberFormat.format(kept);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$keptString of $totalString $_temp0',
      one: '$keptString of 1 $_temp1',
    );
    return '$_temp2';
  }

  @override
  String calendarCheckKeptCount(int kept, int total) {
    return '$kept of $total kept';
  }

  @override
  String calendarCheckSpanOfYear(String span, String year) {
    return '$span, $year';
  }

  @override
  String get calendarCheckPause => 'Pause';

  @override
  String get calendarCheckResume => 'Resume';

  @override
  String get calendarCheckDuplicate => 'Duplicate';

  @override
  String calendarCheckCopyName(String name) {
    return '$name (copy)';
  }

  @override
  String get calendarCheckOpensEditorHint => 'Opens the editor';

  @override
  String get calendarCheckOpensEventHint => 'Opens the event';

  @override
  String get calendarCheckUnnamed => 'Check';

  @override
  String get calendarCheckStateKept => 'Kept';

  @override
  String get calendarCheckStateOpen => 'Open';

  @override
  String get calendarCheckStateOnCourse => 'On course';

  @override
  String get calendarCheckStateBehind => 'Behind';

  @override
  String get calendarCheckStateNotCounted => 'Not counted';

  @override
  String get calendarCheckStatePaused => 'Paused';

  @override
  String get calendarCheckNewerVersion => 'Made by a newer version';

  @override
  String calendarCheckTimes(String comparison, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'at most $countString times',
      one: 'at most once',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'at least $countString times',
      one: 'at least once',
    );
    String _temp2 = intl.Intl.selectLogic(comparison, {
      'atMost': '$_temp0',
      'other': '$_temp1',
    });
    return '$_temp2';
  }

  @override
  String calendarCheckDays(String comparison, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'at most $countString days',
      one: 'at most 1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'at least $countString days',
      one: 'at least 1 day',
    );
    String _temp2 = intl.Intl.selectLogic(comparison, {
      'atMost': '$_temp0',
      'other': '$_temp1',
    });
    return '$_temp2';
  }

  @override
  String calendarCheckMissed(String comparison, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'at most $countString missed',
      one: 'at most 1 missed',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'at least $countString missed',
      one: 'at least 1 missed',
    );
    String _temp2 = intl.Intl.selectLogic(comparison, {
      'atMost': '$_temp0',
      'other': '$_temp1',
    });
    return '$_temp2';
  }

  @override
  String calendarCheckTasks(String comparison, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'at most $countString tasks',
      one: 'at most 1 task',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'at least $countString tasks',
      one: 'at least 1 task',
    );
    String _temp2 = intl.Intl.selectLogic(comparison, {
      'atMost': '$_temp0',
      'other': '$_temp1',
    });
    return '$_temp2';
  }

  @override
  String calendarCheckAmount(String comparison, String amount) {
    String _temp0 = intl.Intl.selectLogic(comparison, {
      'atMost': 'at most $amount',
      'other': 'at least $amount',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckNumberUse(String label, String use) {
    String _temp0 = intl.Intl.selectLogic(use, {
      'average': '$label, average',
      'highest': '$label, highest',
      'lowest': '$label, lowest',
      'other': '$label, total',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckNumberThreshold(
    String label,
    String comparison,
    String threshold,
  ) {
    String _temp0 = intl.Intl.selectLogic(comparison, {
      'atMost': '$label at most $threshold',
      'other': '$label at least $threshold',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckPer(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'a day',
      'week': 'a week',
      'month': 'a month',
      'year': 'a year',
      'other': 'a period',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckWithPeriod(String measure, String per) {
    return '$measure $per';
  }

  @override
  String calendarCheckContaining(String text) {
    return 'containing “$text”';
  }

  @override
  String calendarCheckCategoriesMore(String names, int count) {
    return '$names +$count';
  }

  @override
  String calendarCheckMoreRules(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count rules',
      one: '+1 rule',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckRulesOf(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$count of $total rules',
      one: '$count of 1 rule',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckLimit(String limit) {
    return 'limit $limit';
  }

  @override
  String calendarCheckSpokenCount(int count, String measure) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.selectLogic(measure, {
      'days': 'days',
      'tasks': 'tasks',
      'missed': 'missed',
      'other': 'times',
    });
    String _temp1 = intl.Intl.selectLogic(measure, {
      'days': 'day',
      'tasks': 'task',
      'missed': 'missed',
      'other': 'time',
    });
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString $_temp0',
      one: '1 $_temp1',
    );
    return '$_temp2';
  }

  @override
  String calendarCheckCountsFromDay(String date) {
    return 'Counts from $date';
  }

  @override
  String calendarCheckKeptOf(int kept, int total, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Kept $kept of $total $_temp0',
      one: 'Kept $kept of 1 $_temp1',
    );
    return '$_temp2';
  }

  @override
  String calendarCheckOpenTail(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'today open',
      'week': 'this week open',
      'month': 'this month open',
      'year': 'this year open',
      'other': 'this period open',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckSpokenOf(String value, int target, String measure) {
    final intl.NumberFormat targetNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String targetString = targetNumberFormat.format(target);

    String _temp0 = intl.Intl.selectLogic(measure, {
      'days': 'days',
      'tasks': 'tasks',
      'missed': 'missed',
      'other': 'times',
    });
    String _temp1 = intl.Intl.selectLogic(measure, {
      'days': 'day',
      'tasks': 'task',
      'missed': 'missed',
      'other': 'time',
    });
    String _temp2 = intl.Intl.pluralLogic(
      target,
      locale: localeName,
      other: '$value of $targetString $_temp0',
      one: '$value of 1 $_temp1',
    );
    return '$_temp2';
  }

  @override
  String calendarCheckSpokenKept(int count, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $_temp0 kept',
      one: '1 $_temp1 kept',
    );
    return '$_temp2';
  }

  @override
  String calendarCheckSpokenMissed(int count, String period) {
    return '$count missed';
  }

  @override
  String calendarCheckSpokenNotCounted(int count, String period) {
    return '$count not counted';
  }

  @override
  String calendarCheckSpokenToCome(int count) {
    return '$count to come';
  }

  @override
  String calendarCheckSpokenThis(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Today',
      'week': 'This week',
      'month': 'This month',
      'year': 'This year',
      'other': 'Now',
    });
    return '$_temp0';
  }

  @override
  String get calendarCheckNew => 'New check';

  @override
  String get calendarCheckEdit => 'Edit check';

  @override
  String get calendarCheckNameHint => 'Name';

  @override
  String get calendarCheckRules => 'Rules';

  @override
  String get calendarCheckAddRule => 'Add rule';

  @override
  String get calendarCheckSaveNeedsRule => 'Add a rule first';

  @override
  String get calendarCheckKeptWhen => 'Kept when';

  @override
  String get calendarCheckMatchAll => 'All rules';

  @override
  String get calendarCheckMatchAny => 'Any rule';

  @override
  String get calendarCheckMatchNeedsRules => 'Needs two rules';

  @override
  String get calendarCheckCountsFrom => 'Counts from';

  @override
  String get calendarCheckStartFirstEvent => 'The first event';

  @override
  String get calendarCheckStartCreated => 'When it was made';

  @override
  String calendarCheckStartThisPeriod(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Today',
      'week': 'This week',
      'month': 'This month',
      'year': 'This year',
      'other': 'Now',
    });
    return '$_temp0';
  }

  @override
  String get calendarCheckStartDate => 'A date…';

  @override
  String get calendarCheckResult => 'Result';

  @override
  String get calendarCheckReminder => 'Reminder';

  @override
  String get calendarCheckNoticeOff => 'Off';

  @override
  String get calendarCheckReminderUnavailable => 'No \"at least\" rule';

  @override
  String get calendarCheckDelete => 'Delete check';

  @override
  String get calendarCheckDeleteTitle => 'Delete this check?';

  @override
  String get calendarCheckDeleteBody =>
      'Its history goes with it. Your events stay.';

  @override
  String get calendarCheckNeedsCategory => 'Needs a category';

  @override
  String get calendarCheckEveryCategory => 'Every category';

  @override
  String calendarCheckCategoriesGone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deleted',
      one: '$count deleted',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckCategoriesPickerCaption =>
      'None ticked counts every category';

  @override
  String get calendarCheckRuleNew => 'New rule';

  @override
  String get calendarCheckRuleEdit => 'Edit rule';

  @override
  String get calendarCheckRuleCountedSection => 'What is counted';

  @override
  String get calendarCheckContainsHint => 'Only containing…';

  @override
  String get calendarCheckCount => 'Count';

  @override
  String get calendarCheckMeasureMissedItem => 'Missed sessions';

  @override
  String get calendarCheckMeasureTasks => 'Ticked tasks';

  @override
  String get calendarCheckMeasureNumber => 'Text number';

  @override
  String get calendarCheckMeasureNumberItem => 'A number in the text';

  @override
  String get calendarCheckNumber => 'Number';

  @override
  String get calendarCheckNumberNotSet => 'Not set';

  @override
  String get calendarCheckNumberPatternName => 'pattern';

  @override
  String get calendarCheckTargetSection => 'Target';

  @override
  String get calendarCheckUnitValue => 'Value';

  @override
  String get calendarCheckRuleRemove => 'Remove rule';

  @override
  String get calendarCheckTargetEmpty => 'Enter a number';

  @override
  String get calendarCheckAtLeastZero => 'At least 0 is always kept — set more';

  @override
  String calendarCheckDaysTooMany(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'A day is one day',
      'week': 'A week has only 7 days',
      'month': 'A month has at most 31 days',
      'year': 'A year has at most 366 days',
      'other': 'Too many days',
    });
    return '$_temp0';
  }

  @override
  String get calendarCheckNumberMissing => 'Choose the number to read';

  @override
  String get calendarCheckNumberTitle => 'Number in the text';

  @override
  String get calendarCheckPreviewSection => 'In your events';

  @override
  String calendarCheckPreviewCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString found',
      one: '$countString found',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckPreviewNothing => 'Nothing found in the last year';

  @override
  String get calendarCheckReadBySection => 'Read by';

  @override
  String get calendarCheckLabelHint => 'Label, like minutes';

  @override
  String get calendarCheckLabelEmpty => 'Enter a label';

  @override
  String get calendarCheckPatternHint => 'Pattern';

  @override
  String get calendarCheckCustomPattern => 'Custom pattern';

  @override
  String get calendarCheckCountAsSection => 'Count it as';

  @override
  String get calendarCheckUse => 'Use';

  @override
  String get calendarCheckUseHighest => 'Highest';

  @override
  String get calendarCheckUseLowest => 'Lowest';

  @override
  String get calendarCheckUseTimesAtLeast => 'Times at least';

  @override
  String get calendarCheckUseTimesAtMost => 'Times at most';

  @override
  String get calendarCheckThreshold => 'Threshold';

  @override
  String get calendarCheckPatternEmpty => 'Enter a pattern';

  @override
  String calendarCheckPatternTooLong(int max) {
    return 'The pattern is longer than $max characters';
  }

  @override
  String get calendarCheckPatternInvalid => 'This pattern cannot be read';

  @override
  String get calendarCheckPatternRanOut =>
      'This pattern takes too long on your events';

  @override
  String get calendarCheckReading => 'Reading…';

  @override
  String get calendarCheckPatternTooSlow =>
      'This pattern is too big — use smaller counts';

  @override
  String get calendarCheckResultSub => 'When the period ends';

  @override
  String get calendarCheckReminderSub => 'While something is still to do';

  @override
  String get calendarCheckReminderNeedsAtLeast => 'Needs an \"at least\" rule';

  @override
  String get calendarCheckNoticeWhen => 'When';

  @override
  String get calendarCheckNoticeLastDay => 'The last day';

  @override
  String get calendarCheckNoticeDayAfter => 'The day after';

  @override
  String get calendarCheckNoticeSameDay => 'The same day';

  @override
  String calendarCheckNoticeDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days before',
      one: '1 day before',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckReminderDaysBefore => 'Days before';

  @override
  String get calendarCheckReminderEarlier => 'Earlier';

  @override
  String get calendarCheckReminderLater => 'Later';

  @override
  String calendarCheckReadResultOn(String day, String time) {
    return 'The result arrives on $day at $time.';
  }

  @override
  String calendarCheckReadResultLastDay(String time) {
    return 'The result arrives on the period\'s last day at $time.';
  }

  @override
  String calendarCheckReadResultDayAfter(String time) {
    return 'The result arrives the day after the period at $time.';
  }

  @override
  String calendarCheckReadResultDaily(String time) {
    return 'The result arrives each day at $time.';
  }

  @override
  String calendarCheckReadResultDailyNext(String time) {
    return 'Each day\'s result arrives the next day at $time.';
  }

  @override
  String calendarCheckReadReminderOn(String day, String time) {
    return 'A reminder on $day at $time, only while something is still to do.';
  }

  @override
  String calendarCheckReadReminderLastDay(String time) {
    return 'A reminder on the last day at $time, only while something is still to do.';
  }

  @override
  String calendarCheckReadReminderBefore(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'A reminder $count days before the end at $time, only while something is still to do.',
      one:
          'A reminder 1 day before the end at $time, only while something is still to do.',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckReadReminderDaily(String time) {
    return 'A reminder each day at $time, only while something is still to do.';
  }

  @override
  String get calendarCheckReadNothing => 'Nothing is sent.';

  @override
  String calendarCheckReadTen(int max) {
    return '$max checks already notify — this one waits until one of them stops.';
  }

  @override
  String calendarCheckReadTenFull(int max) {
    return '$max checks already notify — switch one off first.';
  }

  @override
  String get calendarCheckReadPaused =>
      'Nothing is sent while the check is paused.';

  @override
  String get calendarCheckReadReminderShadowed =>
      'The reminder falls at the same time — only the result is sent.';

  @override
  String get calendarCheckRepeats => 'Repeats';

  @override
  String calendarCheckRepeatEvery(int count, String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(unit, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count $_temp0',
      one: 'Every $_temp1',
    );
    return '$_temp2';
  }

  @override
  String get calendarCheckRepeatCustom => 'Custom…';

  @override
  String get calendarCheckRepeatOnce => 'Doesn\'t repeat';

  @override
  String get calendarCheckUntil => 'Until';

  @override
  String get calendarCheckUntilNone => 'No end';

  @override
  String get calendarCheckUntilDuration => 'A duration…';

  @override
  String get calendarCheckLengthEvery => 'Every';

  @override
  String get calendarCheckLengthLasts => 'Lasts';

  @override
  String get calendarCheckLengthUnit => 'Unit';

  @override
  String get calendarCheckDurationTitle => 'Duration';

  @override
  String calendarCheckReadEach(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Each day is kept or missed on its own.',
      'week': 'Each week is kept or missed on its own.',
      'month': 'Each month is kept or missed on its own.',
      'year': 'Each year is kept or missed on its own.',
      'other': 'Each period is kept or missed on its own.',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckReadThisPeriod(String range) {
    return 'This period: $range.';
  }

  @override
  String calendarCheckReadFirstPeriod(String range) {
    return 'The first period: $range.';
  }

  @override
  String calendarCheckReadLastEnds(String period, String date) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'other': 'The last one ends on $date.',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckReadOnce(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days, judged as a whole.',
      one: '1 day, judged as a whole.',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckReadUntilDay(String date) {
    return 'Until $date.';
  }

  @override
  String get calendarCheckEndBeforeStart => 'The end is before the start';

  @override
  String calendarCheckOnceTooLong(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'At most $years years',
      one: 'At most 1 year',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckUntilTooLate(String date) {
    return 'No later than $date';
  }

  @override
  String calendarCheckDaysTooManyIn(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This period has only $countString days',
      one: 'This period has only 1 day',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckCustomSection => 'Custom periods';

  @override
  String get calendarCheckOnceSection => 'One-time';

  @override
  String get calendarCheckEndedSection => 'Ended';

  @override
  String get calendarCheckStateEnded => 'Ended';

  @override
  String calendarCheckEndedOn(String date) {
    return 'Ended $date';
  }

  @override
  String get calendarCheckThisPeriod => 'This period';

  @override
  String get calendarCheckPeriodsSection => 'Periods';

  @override
  String calendarCheckLengthMax(int count, String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(unit, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'At most $count $_temp0',
      one: 'At most 1 $_temp1',
    );
    return '$_temp2';
  }

  @override
  String calendarCheckPerEvery(int count, String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(unit, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $count $_temp0',
      one: 'every $_temp1',
    );
    return '$_temp2';
  }

  @override
  String calendarCheckPerBy(String date) {
    return 'by $date';
  }

  @override
  String get calendarCheckTimeframe => 'Timeframe';

  @override
  String get calendarCheckFrom => 'From';

  @override
  String get calendarCheckLength => 'Length';

  @override
  String calendarCheckLengthDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckWhatCounted => 'What counted';

  @override
  String get calendarCheckReadEnded => 'Nothing is sent — the check has ended.';

  @override
  String get settingsHubSearchHint => 'Search settings';

  @override
  String get settingsSectionCalendar => 'Calendar';

  @override
  String get settingsSectionNotes => 'Notes';

  @override
  String get settingsSectionApp => 'App';

  @override
  String get settingsSectionHowTo => 'How to';

  @override
  String get settingsRowCalendarDesc => 'Holidays, filtering, events';

  @override
  String get settingsRowAppearanceDesc => 'Week start, cells, markers, colors';

  @override
  String get settingsRowAlertsDesc => 'Defaults, sound, timing, permissions';

  @override
  String get settingsRowFastingDesc => 'Traditions, your practice';

  @override
  String get calendarCategoriesRowDesc => 'Create, order, archive';

  @override
  String get settingsRowEditor => 'Editor and markdown';

  @override
  String get settingsRowEditorDesc =>
      'Shortcuts, toolbar, colors, vocabularies, money';

  @override
  String get settingsRowCountersDesc => 'Pinned and per-note counters';

  @override
  String get settingsRowGeneral => 'General';

  @override
  String get settingsRowGeneralDesc => 'Startup, browsing, editor, auto-save';

  @override
  String get settingsRowTheme => 'Theme';

  @override
  String get settingsRowDatabases => 'Databases and backup';

  @override
  String get settingsRowDatabasesDesc => 'Switch, export, import, delete';

  @override
  String get settingsRowSharingDesc => 'Account, sync and paired devices';

  @override
  String get permissionsCalendarRowDesc =>
      'Notifications, exact timing, full-screen alarms, battery';

  @override
  String get permissionsAllSet => 'All set';

  @override
  String get permissionsAllSetBody =>
      'ANTA has everything it needs on this device.';

  @override
  String get permissionsAttentionTitle =>
      'Alarms and reminders can\'t work yet';

  @override
  String get permissionsEssentialsOk => 'Essentials are allowed';

  @override
  String get permissionsRecommendedBody =>
      'The recommended ones make alarms more reliable.';

  @override
  String get permissionsEssentialSection => 'Essential';

  @override
  String get permissionsRecommendedSection => 'Recommended';

  @override
  String get permissionsOptionsSection => 'Options';

  @override
  String get permissionExactAlarms => 'Alarms & reminders';

  @override
  String get permissionExactAlarmsDesc =>
      'Lets alerts fire at their exact time';

  @override
  String get permissionsLaunchCheck => 'Check at launch';

  @override
  String get permissionsLaunchCheckDesc =>
      'Ask once when something essential is off';

  @override
  String get permissionsSystemSettings => 'System settings';

  @override
  String get permissionsSystemSettingsDesc =>
      'Open ANTA\'s page in the system settings';

  @override
  String get permissionsNoneNeeded => 'Nothing to allow';

  @override
  String get permissionsNoneNeededDesc =>
      'ANTA needs no system permissions on this device. Alarms and reminders only ring on Android for now.';

  @override
  String get permissionsPromptTitle => 'ANTA needs your permission';

  @override
  String get permissionsPromptBody =>
      'Without these, alarms and reminders stay silent.';

  @override
  String get permissionsPromptContinue => 'Continue';

  @override
  String get permissionsPromptNotNow => 'Not now';

  @override
  String get permissionsSettingsUnavailable =>
      'Couldn\'t open the system settings';

  @override
  String get permissionsAlertBlocked =>
      'This can\'t ring until a permission is turned on';

  @override
  String get permissionsReview => 'Review';

  @override
  String get alertsExactAlarmsOffBanner =>
      'Alarms & reminders access is off. Alerts can\'t be set for their exact time.';

  @override
  String get permissionsUnknownTitle => 'Couldn\'t check permissions';

  @override
  String get permissionsUnknownBody => 'Open the system settings to see them.';

  @override
  String permissionsPromptRecommended(String description) {
    return 'Recommended · $description';
  }

  @override
  String get timePadDone => 'Done';

  @override
  String get timePadOnTheHour => 'On the hour';

  @override
  String get timePadHalfPast => 'Half past';

  @override
  String timePadChoosePeriod(String am, String pm) {
    return '$am or $pm?';
  }

  @override
  String timePadEndsAt(String time) {
    return 'Ends $time';
  }

  @override
  String timePadEndsNextDayAt(String time) {
    return 'Ends $time next day';
  }

  @override
  String timePadAfterStart(String duration, String time) {
    return '$duration after $time';
  }

  @override
  String eventDurationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String eventDurationHours(int hours) {
    return '$hours h';
  }

  @override
  String eventDurationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get quickAlarmTime => 'Alarm time';

  @override
  String get eventCategory => 'Category';

  @override
  String get eventCategorySuggestion => 'Suggestion';

  @override
  String get eventCategorySuggestionNone => 'None';

  @override
  String eventCategorySuggestionPutBackHint(String category) {
    return 'Puts back $category';
  }

  @override
  String get eventDateLabel => 'Date';

  @override
  String get eventStarts => 'Starts';

  @override
  String get eventEnds => 'Ends';

  @override
  String get eventEndTimeRemove => 'Remove end time';

  @override
  String get eventRepeat => 'Repeat';

  @override
  String get recurrenceDoesNotRepeat => 'Does not repeat';

  @override
  String get recurrenceEnds => 'Ends';

  @override
  String get never => 'Never';

  @override
  String get recurrenceEndDateRemove => 'Remove end date';

  @override
  String get recurrenceBeforeStart => 'Also before the start date';

  @override
  String recurrenceBeforeStartHint(String date) {
    return 'Shows on matching days before $date';
  }

  @override
  String get recurrenceBeforeStartYearlyHint => 'Also in earlier years';

  @override
  String get recurrenceBeforeStartTemplateHint =>
      'Also on matching days before the day it is added';

  @override
  String recurrenceUntilSuffix(String rule, String date) {
    return '$rule · until $date';
  }

  @override
  String get eventLookDefault => 'Default';

  @override
  String get eventLookCustom => 'Custom';

  @override
  String get eventLinkedNoteNone => 'None';

  @override
  String get eventLinkedNoteNotFound => 'Not found';

  @override
  String get eventDescriptionResetDayShort => 'Reset day';

  @override
  String eventTitleCount(int count, int limit) {
    return '$count/$limit';
  }

  @override
  String get eventDatesLabel => 'Dates';

  @override
  String eventDatesSummary(String count, String range) {
    return '$count · $range';
  }

  @override
  String get datePickerListEmpty => 'No dates yet. Pick them in Month or Year.';

  @override
  String datePickerListIndex(int index, int count) {
    return '$index of $count';
  }

  @override
  String get datePickerPreviousYear => 'Previous year';

  @override
  String get datePickerNextYear => 'Next year';

  @override
  String get datePickerRepeatPicked => 'Repeat the picked dates…';

  @override
  String get datePickerRepeatTimes => 'Times';

  @override
  String get datePickerRepeatWeek => 'Week';

  @override
  String get datePickerRepeatMonth => 'Month';

  @override
  String get datePickerRepeatYear => 'Year';

  @override
  String datePickerRepeatTimesValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more',
      one: '1 more',
    );
    return '$_temp0';
  }

  @override
  String get datePickerRepeatFewer => 'Fewer';

  @override
  String get datePickerRepeatMore => 'More';

  @override
  String datePickerRepeatAdds(int count, String last) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Adds $count dates',
      one: 'Adds 1 date',
    );
    return '$_temp0 · through $last';
  }

  @override
  String datePickerRepeatSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count skipped, no such day',
      one: '1 skipped, no such day',
    );
    return '$_temp0';
  }

  @override
  String get datePickerRepeatNothing => 'Nothing to add';

  @override
  String datePickerRepeatApply(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count dates',
      one: 'Add 1 date',
      zero: 'Add dates',
    );
    return '$_temp0';
  }

  @override
  String eventDatesNext(String date) {
    return 'Next $date';
  }

  @override
  String eventDatesAhead(int ahead, int total) {
    return '$ahead of $total ahead';
  }

  @override
  String get eventDatesAllPast => 'All in the past';

  @override
  String get calendarGuideTitle => 'How the calendar works';

  @override
  String get calendarGuideSearchHint => 'Search the guide';

  @override
  String get calendarGuideIntro => 'Tap a page. Nothing you try there is real.';

  @override
  String get calendarGuideSectionCalendar => 'The calendar screen';

  @override
  String get calendarGuideMarksTitle => 'The coloured bars under a day';

  @override
  String get calendarGuideMarksBody =>
      'A bar under a day means something is planned there, in its category\'s colour. Holidays and weekends have bars of their own.';

  @override
  String get calendarGuideViewsTitle => 'Month, two weeks or one week';

  @override
  String calendarGuideViewsBody(String month) {
    return 'If the days shrink to one or two rows, the title menu was switched: pick “$month” there again.';
  }

  @override
  String get calendarGuideCategoriesWhereTitle => 'Where they are managed';

  @override
  String calendarGuideCategoriesWhereBody(String categories) {
    return 'Open the menu (☰) and tap “$categories”, or tap ⋮ on the calendar, then “$categories”.';
  }

  @override
  String get calendarGuideCategoryTitle => 'Categories';

  @override
  String calendarGuideCategoryBody(String category) {
    return 'Every event has a category — the “$category” row under its name — which gives it its colour and icon. Create your own at the bottom of that list.';
  }

  @override
  String get calendarGuideDescriptionTitle => 'Notes on an event';

  @override
  String get calendarGuideDescriptionBody =>
      'Under the name there is room for an address, a phone number, what to bring. It shows when you open the event.';

  @override
  String calendarGuideUnsavedTitle(String save) {
    return 'Nothing is saved until “$save”';
  }

  @override
  String get calendarGuideUnsavedBody =>
      'If you close an event you were changing, the app asks whether to keep editing or discard. A saved event stays on the phone — no internet needed.';

  @override
  String get calendarGuideTemplatesTitle => 'Templates';

  @override
  String calendarGuideTemplatesBody(String saveAsTemplate) {
    return 'An event you add often can be saved with “$saveAsTemplate” at the bottom of the editor. Press and hold + to use it.';
  }

  @override
  String get calendarGuideAlertKindsTitle => 'Reminder or alarm';

  @override
  String calendarGuideAlertKindsBody(
    String reminder,
    String alarm,
    String allDay,
  ) {
    return '“$reminder”: a notification you can dismiss or snooze. “$alarm”: it rings until you stop it, even on a locked phone; to go off minutes before, the event needs a start time — turn off “$allDay”.';
  }

  @override
  String get calendarGuidePermissionsTitle => 'Let the phone ring';

  @override
  String calendarGuidePermissionsBody(
    String battery,
    String settings,
    String permissions,
  ) {
    return 'The first time, ANTA asks to show notifications and set alarms: allow both, or nothing rings. On a Samsung phone also turn on “$battery”; if something stays silent later, “$settings” in the main menu, then “$permissions”, shows what is missing.';
  }

  @override
  String get calendarGuideRingTitle => 'When it goes off';

  @override
  String calendarGuideRingBody(String done, String snooze, String stop) {
    return 'A reminder is a notification with “$done” and “$snooze”. An alarm fills the screen with “$stop” and “$snooze”, and falls silent by itself if nobody answers.';
  }

  @override
  String get calendarGuideOpenOftenTitle => 'Open ANTA now and then';

  @override
  String get calendarGuideOpenOftenBody =>
      'ANTA lines up the next reminders each time you open it — about ten of each. Open the app every week or so and they never run out.';

  @override
  String get calendarGuideOverviewTitle => 'The overview';

  @override
  String calendarGuideOverviewBody(String overview, String year, String list) {
    return '“$overview” in the title menu shows the months as tiles (“$year”) or everything in a period as one list (“$list”). The arrow at the top left brings you back.';
  }

  @override
  String get calendarGuideFiltersTitle => 'Filters hide, they never delete';

  @override
  String calendarGuideFiltersBody(String reset, String apply) {
    return 'A filter hides, it never deletes. If events seem to be missing, open the funnel and tap “$reset”, then “$apply”.';
  }

  @override
  String get calendarGuideSettingsTitle => 'Where the settings are';

  @override
  String calendarGuideSettingsBody(
    String settings,
    String calendarSettings,
    String save,
  ) {
    return 'Open the menu (☰), tap “$settings”, then “$calendarSettings” — or tap ⋮ on the calendar, then “$calendarSettings”. Everything there applies at once — there is no “$save” button.';
  }

  @override
  String calendarGuideSetupFastingBody(
    String settings,
    String fasting,
    String calendarSettings,
  ) {
    return 'Under “$settings” → “$fasting”, or from “$calendarSettings”: the traditions, how each looks, your own practice.';
  }

  @override
  String calendarGuideSetupAlertsBody(
    String settings,
    String alerts,
    String alertsPage,
  ) {
    return 'Under “$settings” → “$alerts”, or the ⚙ on the $alertsPage page: the default alerts, the sound, snooze and the notice.';
  }

  @override
  String get calendarGuideLanguageTitle => 'Language, dark mode and text size';

  @override
  String calendarGuideLanguageBody(
    String settings,
    String language,
    String theme,
  ) {
    return 'In the main menu (three lines, top left), open “$settings”: “$language” switches the language and “$theme” chooses light or dark. The text size follows your phone\'s font size.';
  }

  @override
  String get calendarGuideSectionGood => 'Good to know';

  @override
  String get calendarGuideOpeningTitle => 'Opening the calendar';

  @override
  String calendarGuideOpeningBody(String calendar, String title) {
    return 'From the app\'s first screen, tap the menu button at the top left, then “$calendar”. To come back here: the three dots on the calendar, then “$title”.';
  }

  @override
  String get calendarGuideBackTitle => 'Going back';

  @override
  String get calendarGuideBackBody =>
      'The arrow at the top left, or your phone\'s back gesture, returns to the previous screen. A sheet that slid up closes with its X, or by swiping it down.';

  @override
  String get calendarGuideNotesTitle => 'The rest of ANTA';

  @override
  String calendarGuideNotesBody(String linkedNote) {
    return 'ANTA is also a notebook: the folders and notes behind the main menu. An event can point to a note through “$linkedNote”.';
  }

  @override
  String get calendarGuideAssumeTitle => 'Present unless you say otherwise';

  @override
  String calendarGuideAssumeBody(
    String trackPresence,
    String present,
    String missed,
    String assumeAbsent,
  ) {
    return 'With “$trackPresence” on, every day counts as “$present” until you mark it “$missed”. “$assumeAbsent” turns that around for things you rarely manage.';
  }

  @override
  String calendarGuideRailTitle(String dayRail) {
    return 'What “$dayRail” is';
  }

  @override
  String calendarGuideRailBody(
    String dayRail,
    String settingsRow,
    String appearance,
    String railAuto,
    String railAlways,
    String railNever,
  ) {
    return '“$dayRail” is a thin strip at the left edge of a day with one mark per tracked event. Turn it on in “$settingsRow”, under “$appearance”; each event can then choose “$railAuto”, “$railAlways” or “$railNever”.';
  }

  @override
  String get calendarGuidePerDayTitle => 'A note for one day only';

  @override
  String calendarGuidePerDayBody(String perDay, String thisDay) {
    return 'A repeating event shares one description across its days. Turn on “$perDay” and, above the description, “$thisDay” writes for that day alone.';
  }

  @override
  String calendarGuidePriorityTitle(String priority) {
    return '“$priority” and the look';
  }

  @override
  String calendarGuidePriorityBody(String priority, String iconColor) {
    return '“$priority” orders a busy day and decides which events get a bar when there are more than three. “$iconColor” gives one event its own icon or colour.';
  }

  @override
  String get calendarGuideTryIt => 'Try it';

  @override
  String get calendarGuideHowDoI => 'How do I…';

  @override
  String get calendarGuidePagePractice => 'Practice calendar events';

  @override
  String get calendarGuidePagePracticeCaption =>
      'A calendar that saves nothing. Add, change and delete freely.';

  @override
  String get calendarGuidePagePracticeFiltering =>
      'Practice calendar filtering';

  @override
  String get calendarGuidePagePracticeFilteringCaption =>
      'The same calendar, fuller. Hide things with the funnel and bring them back.';

  @override
  String get calendarGuidePageScreenCaption =>
      'The month, the bars, the panel, the menus';

  @override
  String get calendarGuidePageEvents => 'Add, change or delete an event';

  @override
  String get calendarGuidePageEventsCaption =>
      'The editor, saving, deleting, templates';

  @override
  String get calendarGuidePageKinds => 'One-time and repeating events';

  @override
  String get calendarGuidePageKindsCaption =>
      'How the two kinds differ, and the quirks of each';

  @override
  String get calendarGuidePageAlerts => 'Get reminded';

  @override
  String get calendarGuidePageAlertsCaption =>
      'Reminders, alarms, permissions, the quick alarm';

  @override
  String get calendarGuidePageAttendance => 'Keep track of attendance';

  @override
  String calendarGuidePageAttendanceCaption(
    String present,
    String missed,
    String dayRail,
  ) {
    return '“$present” or “$missed”, counting, “$dayRail”, a note per day';
  }

  @override
  String get calendarGuidePageCategories => 'Use categories';

  @override
  String get calendarGuidePageCategoriesCaption =>
      'What they are; create, change, hide, delete';

  @override
  String get calendarGuidePageFinding => 'Find an event';

  @override
  String calendarGuidePageFindingCaption(String overview) {
    return 'Search, filters, “$overview”';
  }

  @override
  String get calendarGuidePageSetup => 'Set up the calendar';

  @override
  String get calendarGuidePageSetupCaption =>
      'Holidays, the week\'s first day, language and dark mode';

  @override
  String get calendarGuidePageGoodCaption =>
      'Opening the calendar, going back, the rest of ANTA';

  @override
  String get calendarGuideStartHere => 'Start here';

  @override
  String get calendarGuideHowItWorks => 'How it works';

  @override
  String get calendarGuideScreenLead =>
      'What you see when the calendar opens, and what each part is for.';

  @override
  String get calendarGuideEventsLead =>
      'An event is anything with a day: an appointment, a bill, a class.';

  @override
  String get calendarGuideKindsLead =>
      'Most events happen once; some come back every week or month.';

  @override
  String get calendarGuideAlertsLead =>
      'Nothing rings by itself: you add a reminder or an alarm where you want one.';

  @override
  String get calendarGuideAttendanceLead =>
      'For a class or a habit, the calendar can count the days you made it.';

  @override
  String get calendarGuideCategoriesLead =>
      'A category gives an event its colour and icon.';

  @override
  String get calendarGuideFindingLead =>
      'Search by name, hide what you do not need, or look at a whole year.';

  @override
  String get calendarGuideSetupLead =>
      'Whose holidays, which day starts the week, the language and the look.';

  @override
  String get calendarGuideKindsOnlyRepeatTitle =>
      'What only a repeating event can do';

  @override
  String calendarGuideKindsOnlyRepeatBody(
    String trackPresence,
    String countOccurrences,
    String skippedDays,
  ) {
    return '“$trackPresence”, “$countOccurrences” and a note per day appear once an event has more than one day. “$skippedDays” in the editor lists the days you skipped; untick one to bring it back.';
  }

  @override
  String get calendarGuideKindsOneChangeTitle => 'One change, every day';

  @override
  String get calendarGuideKindsOneChangeBody =>
      'Editing a repeating event changes all of its days: a new time moves every session. To change one day, skip it and add a one-time event there.';

  @override
  String get calendarGuideKindsTrickyTitle => 'Where repeating gets tricky';

  @override
  String calendarGuideKindsTrickyBody(String ends, String repeat) {
    return 'A monthly event on the 31st skips the months without one; a yearly one on 29 February shows only in leap years. “$ends” inside “$repeat” stops a rule after a date.';
  }

  @override
  String get calendarGuideKindsBirthdayTitle => 'Birthdays';

  @override
  String calendarGuideKindsBirthdayBody(String birthday) {
    return 'The “$birthday” category makes a new event yearly and counts from 0: set the real birth date and the event reads the person\'s age.';
  }

  @override
  String get calendarGuideCatChangeTitle => 'Change one';

  @override
  String get calendarGuideCatChangeBody =>
      'Tap a category in the list to change its icon or colour. The built-in ones keep their names; your own can be renamed.';

  @override
  String get calendarGuideCatAlertsTitle => 'An alert for a whole category';

  @override
  String calendarGuideCatAlertsBody(String addAlert, String categoryAlerts) {
    return 'Inside a category, “$addAlert” sets an alert every event in it gets automatically. An event can switch it off for itself with “$categoryAlerts”.';
  }

  @override
  String calendarGuideWouldOpen(String what) {
    return 'In the real calendar this would open “$what”.';
  }

  @override
  String get calendarGuideWouldShare =>
      'In the real calendar this would share a file with every event.';

  @override
  String get calendarGuideYouAreHere =>
      'That is this guide — you are already in it.';

  @override
  String calendarGuideDemoSkipped(String date, String title) {
    return 'Skipped $date for “$title”; the other days stay.';
  }

  @override
  String get calendarGuideDemoReset => 'Start over';

  @override
  String get calendarGuideShowAlarm => 'Show me the alarm screen';

  @override
  String calendarGuideDemoHereOnly(String message) {
    return '$message — here only.';
  }

  @override
  String calendarGuideDemoHolidays(int count, String year) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count public holidays in $year',
      one: 'One public holiday in $year',
    );
    return '$_temp0';
  }

  @override
  String calendarGuideOpenPermissions(String permissions) {
    return 'Open “$permissions”';
  }

  @override
  String calendarGuideOpenSettings(String settingsRow) {
    return 'Open “$settingsRow”';
  }

  @override
  String get calendarGuidePracticeBanner => 'Nothing here is saved.';

  @override
  String get calendarGuideCoachDone =>
      'Done. Nothing here was real. Try anything, or go on.';

  @override
  String get calendarGuideSkipStep => 'Skip this step';

  @override
  String get calendarGuideStepBack => 'Previous step';

  @override
  String get calendarGuideStepForward => 'Next step';

  @override
  String get calendarGuideStepDone => 'Done';

  @override
  String get calendarGuideCoachScreenMore =>
      'Now tap the three dots at the top right: the calendar\'s menu.';

  @override
  String calendarGuideCoachScreenPanel(
    String day,
    String timeline,
    String upcoming,
  ) {
    return 'Switch the panel at the bottom: “$day”, “$timeline”, “$upcoming”.';
  }

  @override
  String calendarGuideCoachScreenOverview(String overview) {
    return 'Tap the title at the top and choose “$overview”: the title is a menu of views.';
  }

  @override
  String calendarGuideCoachScreenReport(String report) {
    return 'Tap the title at the top and choose “$report”: it counts what happened.';
  }

  @override
  String calendarGuideCoachOverviewMode(
    String overview,
    String year,
    String month,
    String list,
  ) {
    return 'In “$overview”, tap “$year”, “$month” or “$list”: three ways to see the same events.';
  }

  @override
  String calendarGuideCoachOverviewPeriod(String overview) {
    return 'In “$overview”, the arrows step back and forward; the button between them returns to today.';
  }

  @override
  String calendarGuideCoachEventsAdd(String save) {
    return 'Tap + to add an event. Give it a name, then tap “$save”.';
  }

  @override
  String calendarGuideCoachEventsChange(String edit, String save) {
    return 'Tap the event below, then “$edit” at the top right, change the name, then “$save”.';
  }

  @override
  String calendarGuideCoachEventsDelete(String edit, String deleteEvent) {
    return 'To delete it: open it, “$edit”, then “$deleteEvent” at the bottom.';
  }

  @override
  String calendarGuideCoachKindsRepeat(
    String repeat,
    String weekly,
    String done,
  ) {
    return 'Tap “$repeat”, choose “$weekly”, then “$done”.';
  }

  @override
  String calendarGuideCoachKindsSkip(String skip) {
    return 'Tap a day with a dot, then “$skip”.';
  }

  @override
  String calendarGuideCoachKindsOnce(String repeat, String doesNotRepeat) {
    return 'Tap “$repeat” again and choose “$doesNotRepeat”.';
  }

  @override
  String calendarGuideCoachKindsAddDate(String addDate) {
    return '“$addDate” gives a one-time event a second day. Try it.';
  }

  @override
  String calendarGuideCoachAlertsAdd(String addAlert, String done) {
    return 'Tap “$addAlert”, choose when it should go off, then “$done”.';
  }

  @override
  String calendarGuideCoachAlertsShow(String showAlarm) {
    return 'Now tap “$showAlarm” to see how an alarm looks.';
  }

  @override
  String get calendarGuideCoachAttendanceMark =>
      'Tap a day below to mark it missed; tap it again for present.';

  @override
  String calendarGuideCoachAttendanceCount(String countOccurrences) {
    return 'Turn on “$countOccurrences”, then pick how to count.';
  }

  @override
  String calendarGuideCoachCategoriesCreate(
    String createCategory,
    String save,
  ) {
    return 'Tap “$createCategory”: a name, an icon, a colour, then “$save”.';
  }

  @override
  String calendarGuideCoachCategoriesHide(String archive) {
    return 'Tap the three dots on a category, then “$archive”: it leaves the pickers; its events and alerts stay.';
  }

  @override
  String calendarGuideCoachCategoriesDelete(String delete, String other) {
    return 'Tap the three dots on your category, then “$delete”: its events go to “$other” — or choose where they go.';
  }

  @override
  String get calendarGuideCoachFindingSearch =>
      'Type a word, a category or a date: the list keeps only the matches.';

  @override
  String calendarGuideCoachFindingFilter(String apply) {
    return 'Tap the funnel, hide a category, then “$apply”.';
  }

  @override
  String calendarGuideCoachSetupHolidays(String holidaySet) {
    return 'Tap “$holidaySet” and pick your country.';
  }

  @override
  String calendarGuideCoachSetupWeek(String weekStart) {
    return 'Pick a day under “$weekStart”.';
  }

  @override
  String get calendarGuideTourPick => 'Tap a day with a bar under it.';

  @override
  String calendarGuideTourEdit(String edit, String save) {
    return 'Tap the event below, then “$edit”, change it, then “$save”.';
  }

  @override
  String get calendarGuideTourAdd => 'Tap + to add an event on the picked day.';

  @override
  String calendarGuideTourFilter(String apply) {
    return 'The funnel at the top hides categories. Try it, then “$apply”.';
  }

  @override
  String get calendarGuideTourDone =>
      'That is the whole calendar. Nothing you did here was saved.';

  @override
  String get calendarGuideDemoEventDentist => 'Dentist';

  @override
  String get calendarGuideDemoEventYoga => 'Yoga';

  @override
  String get calendarGuideDemoEventRent => 'Rent';

  @override
  String get calendarGuideDemoEventBirthday => 'Mum\'s birthday';

  @override
  String get calendarGuideDemoEventBookClub => 'Book club';

  @override
  String get calendarGuideDemoEventFlight => 'Flight';

  @override
  String get calendarGuideDemoEventFlightNote => 'Gate opens two hours before.';

  @override
  String calendarGuideTourFilterCategory(String categories, String apply) {
    return 'Tap the funnel, then “$categories”, untick one, then “$apply”.';
  }

  @override
  String calendarGuideTourFilterTrait(String onlyShow, String apply) {
    return 'Open the funnel again: try “$onlyShow”, then “$apply”.';
  }

  @override
  String calendarGuideTourFilterReset(String reset, String apply) {
    return 'In the funnel, tap “$reset”, then “$apply”.';
  }

  @override
  String get calendarGuideTourFilterDone =>
      'Everything is back. A filter only hides, it never deletes.';

  @override
  String get calendarGuideDemoEventPilates => 'Pilates';

  @override
  String get calendarGuideDemoEventPiano => 'Piano lesson';

  @override
  String get calendarGuideDemoEventInsurance => 'Car insurance';

  @override
  String get calendarGuideDemoEventTax => 'Tax return';

  @override
  String get calendarGuideDemoEventTaxNote => 'Papers are in the blue folder.';

  @override
  String get calendarGuideDemoEventLunch => 'Team lunch';

  @override
  String get calendarGuideDemoEventPlants => 'Water the plants';

  @override
  String get calendarGuidePageFasting => 'Fasting days';

  @override
  String get calendarGuidePageFastingCaption =>
      'Orthodox, Catholic, Muslim or Jewish fasts on the grid and in the day panel';

  @override
  String get calendarGuideFastingLead =>
      'The calendar can mark the fast days of your tradition, with each day\'s rule.';

  @override
  String get calendarGuideCoachFastingTradition =>
      'Pick a tradition under the grid: its fast days get a tint.';

  @override
  String calendarGuideCoachFastingStyle(String appearance) {
    return 'Tap “$appearance” to show them as a tint, a bar or a bold day number.';
  }

  @override
  String calendarGuideCoachFastingPractice(String myPractice) {
    return 'Tap “$myPractice” to keep only the weekdays you fast on.';
  }

  @override
  String get calendarGuideFastingWhereTitle => 'Where it is switched on';

  @override
  String calendarGuideFastingWhereBody(
    String calendarSettings,
    String fastingSection,
  ) {
    return '“$calendarSettings” → “$fastingSection”, one switch per tradition. Several can be on at once, each with its own look.';
  }

  @override
  String get calendarGuideFastingRulesTitle => 'What the row says';

  @override
  String get calendarGuideFastingRulesBody =>
      'The row names the fast and the day\'s rule: strict, wine and oil, fish, dairy, or dawn to sunset. The dates follow the common printed calendars; Muslim dates can differ by a day from the moon sighting.';

  @override
  String get calendarGuideFastingPracticeTitle => 'Your own practice';

  @override
  String calendarGuideFastingPracticeBody(
    String myPractice,
    String applyTo,
    String allFasts,
  ) {
    return '“$myPractice” keeps only the weekdays you fast on, turns whole months off, and skips or adds single days. The long fasts still mark every one of their days unless “$applyTo” is set to “$allFasts”.';
  }

  @override
  String get calendarGuideFastingHideTitle => 'Hiding them for a while';

  @override
  String calendarGuideFastingHideBody(String fasting, String apply) {
    return 'In the funnel, turn off “$fasting” and tap “$apply”: the fast days leave the grid and the panel until you turn it on again.';
  }

  @override
  String get reportTitle => 'Report';

  @override
  String get reportSectionTotals => 'Totals';

  @override
  String get reportSectionCategories => 'Categories';

  @override
  String get reportSectionOverTime => 'Over time';

  @override
  String get reportSectionMissed => 'Missed';

  @override
  String get reportSectionAhead => 'Ahead';

  @override
  String get reportTileEvents => 'Events';

  @override
  String get reportTileAttended => 'Attended';

  @override
  String get reportTileMissed => 'Missed';

  @override
  String get reportTileHours => 'Hours';

  @override
  String get reportTileTasks => 'Tasks';

  @override
  String get reportTilePlanned => 'Planned';

  @override
  String reportOfTotal(String value, String total) {
    return '$value of $total';
  }

  @override
  String reportTasksOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open',
      one: '1 open',
    );
    return '$_temp0';
  }

  @override
  String reportPercent(String percent) {
    return '$percent %';
  }

  @override
  String reportPercentSpoken(String percent) {
    return '$percent percent';
  }

  @override
  String reportHours(String hours) {
    return '$hours h';
  }

  @override
  String reportCaptionTo(String date) {
    return 'To $date';
  }

  @override
  String reportCaptionAgainst(String period) {
    return 'against $period';
  }

  @override
  String reportSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count skipped',
      one: '1 skipped',
    );
    return '$_temp0';
  }

  @override
  String reportAheadCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ahead',
      one: '1 ahead',
    );
    return '$_temp0';
  }

  @override
  String reportEventCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString events',
      one: '1 event',
    );
    return '$_temp0';
  }

  @override
  String reportPlannedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString planned',
      one: '1 planned',
    );
    return '$_temp0';
  }

  @override
  String get reportCaptionNothing => 'Nothing happened';

  @override
  String reportDeltaMore(String delta, String period) {
    return '$delta more than $period';
  }

  @override
  String reportDeltaLess(String delta, String period) {
    return '$delta less than $period';
  }

  @override
  String reportDeltaMoreCount(int delta, String period) {
    final intl.NumberFormat deltaNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String deltaString = deltaNumberFormat.format(delta);

    String _temp0 = intl.Intl.pluralLogic(
      delta,
      locale: localeName,
      other: '$deltaString more than $period',
      one: '$deltaString more than $period',
    );
    return '$_temp0';
  }

  @override
  String reportDeltaFewerCount(int delta, String period) {
    final intl.NumberFormat deltaNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String deltaString = deltaNumberFormat.format(delta);

    String _temp0 = intl.Intl.pluralLogic(
      delta,
      locale: localeName,
      other: '$deltaString fewer than $period',
      one: '$deltaString fewer than $period',
    );
    return '$_temp0';
  }

  @override
  String reportDeltaSame(String period) {
    return 'same as $period';
  }

  @override
  String get reportTileNone => 'none';

  @override
  String get reportPeriodLastWeek => 'Last week';

  @override
  String get reportPeriodNextWeek => 'Next week';

  @override
  String get reportPeriodLastMonth => 'Last month';

  @override
  String get reportPeriodNextMonth => 'Next month';

  @override
  String get reportShowAsList => 'Show as list';

  @override
  String get reportShare => 'Share report';

  @override
  String get exportingReport => 'Exporting report...';

  @override
  String get reportExported => 'Report exported';

  @override
  String get reportExportError => 'Could not export the report';

  @override
  String get reportSendWeekly => 'Send me this report weekly';

  @override
  String get reportSendMonthly => 'Send me this report monthly';

  @override
  String get reportLegendHappened => 'Happened';

  @override
  String reportTrendBusiest(String weekday) {
    return 'Most on $weekday';
  }

  @override
  String reportTrendUsual(String from, String to) {
    return 'usually $from – $to';
  }

  @override
  String reportTrendUsualAt(String time) {
    return 'usually at $time';
  }

  @override
  String reportTrendPeak(String peak, String date) {
    return 'Peak $peak on $date';
  }

  @override
  String reportTrendSpoken(String summary) {
    return 'Over time. $summary';
  }

  @override
  String reportTrendPeakWeek(String peak, String date) {
    return 'Peak $peak in the week of $date';
  }

  @override
  String reportTrendPeakMonth(String peak, String month) {
    return 'Peak $peak in $month';
  }

  @override
  String reportOfTotalOnly(String total) {
    return 'of $total';
  }

  @override
  String reportGroupMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString more',
      one: '1 more',
    );
    return '$_temp0';
  }

  @override
  String reportMoreCategories(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString more categories',
      one: '1 more category',
    );
    return '$_temp0';
  }

  @override
  String get reportMoreCategoriesTitle => 'More categories';

  @override
  String reportGroupMoreSpoken(int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more in $category',
      one: '1 more in $category',
    );
    return '$_temp0';
  }

  @override
  String get reportGroupLess => 'Show less';

  @override
  String reportGroupLessSpoken(String category) {
    return 'Show less of $category';
  }

  @override
  String reportAttendedOf(int total, int attended) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);
    final intl.NumberFormat attendedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String attendedString = attendedNumberFormat.format(attended);

    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$attendedString of $totalString attended',
      one: '$attendedString of 1 attended',
    );
    return '$_temp0';
  }

  @override
  String reportTasksOf(int total, int ticked) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);
    final intl.NumberFormat tickedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String tickedString = tickedNumberFormat.format(ticked);

    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$tickedString of $totalString tasks',
      one: '$tickedString of 1 task',
    );
    return '$_temp0';
  }

  @override
  String reportHoursSpoken(String hours) {
    return '$hours hours';
  }

  @override
  String reportWholeHoursSpoken(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String reportMinutesSpoken(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String reportRowDay(String weekday, String day) {
    return '$weekday $day';
  }

  @override
  String reportRowDayMonth(String weekday, String day, String month) {
    return '$weekday $day $month';
  }

  @override
  String reportGroupListSpoken(String category) {
    return 'Show $category as a list';
  }

  @override
  String get calendarGuidePageReport => 'See what happened';

  @override
  String get calendarGuidePageReportCaption =>
      'Totals, missed days and what is ahead';

  @override
  String calendarGuideReportLead(String report) {
    return '“$report” counts a week, a month or a year, category by category.';
  }

  @override
  String get calendarGuideReportOpenTitle => 'Opening it';

  @override
  String calendarGuideReportOpenBody(
    String calendar,
    String overview,
    String report,
    String thisWeek,
    String lastMonth,
    String custom,
  ) {
    return 'Open it from the title: “$calendar” · “$overview” · “$report”. The title between the arrows picks the period — “$thisWeek”, “$lastMonth”, “$custom”; the arrows step by the period\'s own length.';
  }

  @override
  String get calendarGuideReportCategoriesTitle => 'Which categories';

  @override
  String calendarGuideReportCategoriesBody(
    String categories,
    int max,
    String moreCategories,
    int rows,
    String more,
  ) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);
    final intl.NumberFormat rowsNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String rowsString = rowsNumberFormat.format(rows);

    return 'The “$categories” button narrows the page to the ones you choose; below, one group per category, with a meter against the biggest — past $maxString categories the rest sit behind “$moreCategories”, which opens a sheet. A group opens at $rowsString rows; “$more” shows the rest in place, a tap on its header folds it.';
  }

  @override
  String get calendarGuideReportMissedTitle => 'What you missed';

  @override
  String calendarGuideReportMissedBody(String missed, String markPresent) {
    return '“$missed” lists the sessions you marked or assumed absent; tap “$markPresent” beside a row and the numbers update.';
  }

  @override
  String get calendarGuideReportDigestTitle => 'Every week or month by itself';

  @override
  String calendarGuideReportDigestBody(
    String weekly,
    String monthly,
    String shows,
    String weekReport,
    String monthReport,
    String share,
  ) {
    return 'On a week “$weekly”, on a month “$monthly”, opens a digest of the period just ended — save it and it arrives on the first day of the next week or month: a digest with “$shows” set to “$weekReport” or “$monthReport”. “$share” writes the page as Markdown.';
  }

  @override
  String get calendarGuidePageChecks => 'Check your targets';

  @override
  String get calendarGuidePageChecksCaption =>
      'Rules for a day, a week, a month or a year, streaks, numbers in the text, notices';

  @override
  String calendarGuideChecksLead(String checks) {
    return '“$checks” asks the same question of every period — did you do what you set out to do? — and answers it from your events.';
  }

  @override
  String get calendarGuideChecksOpenTitle => 'Opening it';

  @override
  String calendarGuideChecksOpenBody(
    String calendar,
    String overview,
    String report,
    String checks,
  ) {
    return 'Open it from the title: “$calendar” · “$overview” · “$report” · “$checks”. The list shows every check for the period on screen; the arrows step back and forward, and the title between them switches between weeks, months and years.';
  }

  @override
  String get calendarGuideChecksRulesTitle => 'What a check asks';

  @override
  String calendarGuideChecksRulesBody(
    String add,
    int maxRules,
    String atLeast,
    String atMost,
    String every,
    String keptWhen,
  ) {
    final intl.NumberFormat maxRulesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String maxRulesString = maxRulesNumberFormat.format(maxRules);

    return '“$add” opens the form. A check holds up to $maxRulesString rules; each counts something in the categories you pick — times, days, hours, minutes, sessions missed, tasks ticked or a number written in the description — and asks for “$atLeast” or “$atMost” a target. “$every” sets how often it is judged; with several rules, “$keptWhen” says whether all of them or any one keeps it.';
  }

  @override
  String get calendarGuideChecksNumberTitle => 'A number in the text';

  @override
  String calendarGuideChecksNumberBody(
    String numberItem,
    String customPattern,
  ) {
    return 'A rule that counts “$numberItem” reads numbers from your descriptions. Give the word that stands with them — “minutes” reads “minutes: 35” and “35 minutes” — or switch on “$customPattern” and write a pattern of your own; the sheet shows what it finds in your events before you save.';
  }

  @override
  String get calendarGuideChecksHistoryTitle => 'How it went';

  @override
  String calendarGuideChecksHistoryBody(String leaveOut) {
    return 'Tap a check for its page: where the running period stands, the streak, how often you kept it and every period of the year. A period opens what counted in it; “$leaveOut” takes it out of the count — a week you were away.';
  }

  @override
  String get calendarGuideChecksNoticesTitle => 'Being told';

  @override
  String calendarGuideChecksNoticesBody(String result, String reminder) {
    return 'In the form, “$result” tells you how a period ended and “$reminder” warns you before it ends, while something is still to do. Both stay off until you switch them on.';
  }

  @override
  String get calendarGuideChecksGoalsTitle => 'Checks and goals';

  @override
  String calendarGuideChecksGoalsBody(String goal, String report) {
    return 'A category\'s “$goal” belongs to that one category and shows in “$report”. A check stands by itself: it can take in several categories and several rules, and it keeps its own history.';
  }

  @override
  String get calendarGuideChecksTimeframeTitle => 'A period of your own';

  @override
  String calendarGuideChecksTimeframeBody(
    String repeats,
    String custom,
    String until,
    String once,
  ) {
    return 'In the form, “$repeats” sets how long a period is: “$custom” makes it 2 weeks, 10 days or any length of your own. “$until” gives a check a last day; after it the check has ended and keeps its history. “$once” judges one timeframe as a whole — at least 60 times in the next 3 months.';
  }

  @override
  String get markVerbDone => 'Done';

  @override
  String get markVerbAttended => 'Attended';

  @override
  String get markVerbTaken => 'Taken';

  @override
  String get markVerbPaid => 'Paid';

  @override
  String get markVerbReceived => 'Received';

  @override
  String get markVerbMet => 'Met';

  @override
  String get markVerbRenewed => 'Renewed';

  @override
  String get eventMarkDone => 'Mark as done';

  @override
  String get eventMarkAttended => 'Mark as attended';

  @override
  String get eventMarkTaken => 'Mark as taken';

  @override
  String get eventMarkPaid => 'Mark as paid';

  @override
  String get eventMarkReceived => 'Mark as received';

  @override
  String get eventMarkMet => 'Mark as met';

  @override
  String get eventMarkRenewed => 'Mark as renewed';

  @override
  String eventMarkAsVerb(String verb) {
    return 'Mark as $verb';
  }

  @override
  String get eventCancelEvent => 'Cancel this event';

  @override
  String get eventCancelledState => 'Cancelled';

  @override
  String get eventRestoreEvent => 'Restore';

  @override
  String get eventCancelled => 'Event cancelled';

  @override
  String get categoryReportSection => 'Report';

  @override
  String get categoryMeasureGoalSection => 'Measure & goal';

  @override
  String get categoryKindLabel => 'Kind';

  @override
  String get categoryKindRoutine => 'Routine';

  @override
  String get categoryKindWorkout => 'Workout';

  @override
  String get categoryKindMedication => 'Medication';

  @override
  String get categoryKindSleep => 'Sleep';

  @override
  String get categoryKindEpisode => 'Episode';

  @override
  String get categoryKindAppointment => 'Appointment';

  @override
  String get categoryKindWork => 'Work';

  @override
  String get categoryKindMeeting => 'Meeting';

  @override
  String get categoryKindTask => 'Task';

  @override
  String get categoryKindDeadline => 'Deadline';

  @override
  String get categoryKindStudy => 'Study';

  @override
  String get categoryKindBill => 'Bill';

  @override
  String get categoryKindIncome => 'Income';

  @override
  String get categoryKindSocial => 'Social';

  @override
  String get categoryKindAnniversary => 'Anniversary';

  @override
  String get categoryKindChore => 'Chore';

  @override
  String get categoryKindMaintenance => 'Maintenance';

  @override
  String get categoryKindExpiry => 'Expiry';

  @override
  String get categoryKindTrip => 'Trip';

  @override
  String get categoryKindLeave => 'Leave';

  @override
  String get categoryKindCustom => 'Custom';

  @override
  String get categoryKindExampleRoutine => 'Stretching, journaling';

  @override
  String get categoryKindExampleWorkout => 'Gym, run, swim, class';

  @override
  String get categoryKindExampleMedication => 'Pills, supplements';

  @override
  String get categoryKindExampleSleep => 'The night and its length';

  @override
  String get categoryKindExampleEpisode => 'Illness, migraine, cycle';

  @override
  String get categoryKindExampleAppointment => 'Doctor, dentist, vet';

  @override
  String get categoryKindExampleWork => 'Shifts, working days';

  @override
  String get categoryKindExampleMeeting => 'Calls, stand-ups, reviews';

  @override
  String get categoryKindExampleTask => 'To-dos, errands';

  @override
  String get categoryKindExampleDeadline => 'Submissions, filings';

  @override
  String get categoryKindExampleStudy => 'Courses, practice, reading';

  @override
  String get categoryKindExampleBill => 'Rent, bills, subscriptions';

  @override
  String get categoryKindExampleIncome => 'Salary, paid invoices';

  @override
  String get categoryKindExampleSocial => 'Dinners, visits, dates';

  @override
  String get categoryKindExampleAnniversary => 'Birthdays, name days';

  @override
  String get categoryKindExampleChore => 'Cleaning, laundry, groceries';

  @override
  String get categoryKindExampleMaintenance => 'Car service, boiler';

  @override
  String get categoryKindExampleExpiry => 'Passport, ID, warranty';

  @override
  String get categoryKindExampleTrip => 'Travel, weekends away';

  @override
  String get categoryKindExampleLeave => 'Vacation, days off';

  @override
  String get categoryKindExampleCustom => 'Anything else';

  @override
  String get lifeAreaHealth => 'Health';

  @override
  String get lifeAreaWork => 'Work';

  @override
  String get lifeAreaMoney => 'Money';

  @override
  String get lifeAreaPeople => 'People';

  @override
  String get lifeAreaHome => 'Home';

  @override
  String get lifeAreaLeisure => 'Leisure';

  @override
  String get lifeAreaOther => 'Other';

  @override
  String get categoryMarkLabel => 'Mark';

  @override
  String get categoryMarkOff => 'Off';

  @override
  String get categoryMarkOwn => 'Own word…';

  @override
  String get categoryMarkOwnTitle => 'Mark word';

  @override
  String get categoryMarkOwnHint => 'e.g. Walked';

  @override
  String get categoryAreaLabel => 'Area';

  @override
  String get categoryMeasureLabel => 'Measure';

  @override
  String get categoryMeasureAuto => 'Auto';

  @override
  String categoryMeasureAutoIs(String measure) {
    return 'Auto is $measure';
  }

  @override
  String get categoryMeasureAutoPerPeriod => 'Auto picks per period';

  @override
  String categoryMeasureAutoWith(String measure) {
    return 'Auto · $measure';
  }

  @override
  String get categoryMeasureCount => 'Count';

  @override
  String get categoryMeasureEvents => 'Events';

  @override
  String get categoryMeasureHours => 'Hours';

  @override
  String get categoryMeasureAttendance => 'Attendance';

  @override
  String get categoryMeasureTasks => 'Tasks';

  @override
  String get categoryMeasureMoney => 'Money';

  @override
  String get categoryMeasureLastSeen => 'Last seen';

  @override
  String get categoryMeasureDaysUntil => 'Days until';

  @override
  String get categoryMeasureCancelled => 'Cancelled';

  @override
  String get categoryMeasureLeadTime => 'Lead time';

  @override
  String get categoryMeasureTiming => 'Timing';

  @override
  String get categoryCountsAsLabel => 'Counts as';

  @override
  String get categoryCountsAsOff => 'Off';

  @override
  String categoryCountsAsSuggested(String duration) {
    return 'Suggested: $duration';
  }

  @override
  String categoryCountsAsSuggestedItem(String duration) {
    return '$duration · suggested';
  }

  @override
  String get categoryCountsAsScope => 'For untimed events';

  @override
  String get categoryCountsAsSleep => 'Sleep keeps its own hours';

  @override
  String get categoryCountsAsRepeats => 'Repeats earn no counted hours';

  @override
  String get categoryGoalLabel => 'Goal';

  @override
  String get categoryGoalNone => 'No goal';

  @override
  String get categoryGoalNeedsMeasure => 'Pick a measure first';

  @override
  String categoryGoalNotFor(String measure) {
    return 'No goal for $measure';
  }

  @override
  String get categoryGoalTitle => 'Goal';

  @override
  String get categoryGoalTypeSection => 'Type';

  @override
  String get categoryGoalTargetSection => 'Target';

  @override
  String get categoryGoalTypeAtLeast => 'At least';

  @override
  String get categoryGoalTypeAtMost => 'At most';

  @override
  String get categoryGoalTypeBudget => 'Budget';

  @override
  String get categoryGoalTypeMaxGap => 'Days between';

  @override
  String get categoryGoalTypeNotForMeasure => 'Not for this measure';

  @override
  String get categoryGoalUnitCount => 'Count';

  @override
  String get categoryGoalUnitHours => 'Hours';

  @override
  String get categoryGoalUnitTasks => 'Tasks';

  @override
  String get categoryGoalUnitAmount => 'Amount';

  @override
  String get categoryGoalUnitDays => 'Days';

  @override
  String categoryGoalHours(String hours) {
    return '$hours h';
  }

  @override
  String categoryGoalTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$_temp0';
  }

  @override
  String get categoryGoalLess => 'Less';

  @override
  String get categoryGoalMore => 'More';

  @override
  String get categoryGoalPeriodDay => 'Day';

  @override
  String get categoryGoalPeriodWeek => 'Week';

  @override
  String get categoryGoalPeriodMonth => 'Month';

  @override
  String get categoryGoalPeriodYear => 'Year';

  @override
  String categoryGoalAtLeast(String amount, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'a day',
      'week': 'a week',
      'month': 'a month',
      'year': 'a year',
      'other': '',
    });
    return 'At least $amount $_temp0';
  }

  @override
  String categoryGoalAtMost(String amount, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'a day',
      'week': 'a week',
      'month': 'a month',
      'year': 'a year',
      'other': '',
    });
    return 'At most $amount $_temp0';
  }

  @override
  String categoryGoalBudget(String amount, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'a day',
      'week': 'a week',
      'month': 'a month',
      'year': 'a year',
      'other': '',
    });
    return 'Budget $amount $_temp0';
  }

  @override
  String categoryGoalGap(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'At most $days days between',
      one: 'At most 1 day between',
    );
    return '$_temp0';
  }

  @override
  String get categoryGoalRemove => 'Remove goal';

  @override
  String get reportSectionGoals => 'Goals';

  @override
  String get reportSectionInsights => 'Insights';

  @override
  String get reportSectionDueSoon => 'Due soon';

  @override
  String reportGoalMoreBy(int count, String day) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more by $day',
      one: 'one more by $day',
    );
    return '$_temp0';
  }

  @override
  String reportGoalMoreToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more today',
      one: 'one more today',
    );
    return '$_temp0';
  }

  @override
  String reportGoalAmountMoreBy(String amount, String day) {
    return '$amount more by $day';
  }

  @override
  String reportGoalAmountMoreToday(String amount) {
    return '$amount more today';
  }

  @override
  String reportGoalDone(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'done for today',
      'week': 'done for the week',
      'month': 'done for the month',
      'year': 'done for the year',
      'other': 'done',
    });
    return '$_temp0';
  }

  @override
  String reportGoalLeft(String amount) {
    return '$amount left';
  }

  @override
  String reportGoalLeftIn(String amount, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'today',
      'week': 'this week',
      'month': 'this month',
      'year': 'this year',
      'other': '',
    });
    return '$amount left $_temp0';
  }

  @override
  String reportGoalOver(String amount) {
    return '$amount over';
  }

  @override
  String get reportGoalMet => 'Met';

  @override
  String get reportGoalMissed => 'Missed';

  @override
  String get reportGoalWithin => 'Within';

  @override
  String get reportGoalOverWord => 'Over';

  @override
  String reportGoalPeriodsMet(int met, int total, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$met of $total $_temp0 met',
      one: '$met of 1 $_temp1 met',
    );
    return '$_temp2';
  }

  @override
  String reportGoalPlanned(String value, String target) {
    return '$value of $target planned';
  }

  @override
  String reportGoalGapDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get reportGoalGapNone => 'None yet';

  @override
  String get reportGoalGapLong => 'Over a year';

  @override
  String reportGoalLimit(int limit) {
    return 'limit $limit';
  }

  @override
  String reportGoalStreak(int count) {
    return '$count in a row';
  }

  @override
  String reportGoalStreakSpoken(int count, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': 'periods',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $_temp0 in a row',
      one: '1 $_temp1 in a row',
    );
    return '$_temp2';
  }

  @override
  String get reportGoalStateMet => 'met';

  @override
  String get reportGoalStateOnPace => 'on pace';

  @override
  String get reportGoalStateBehind => 'behind';

  @override
  String get reportGoalStateOver => 'over';

  @override
  String get reportGoalStateMissed => 'missed';

  @override
  String get reportGoalStateNotStarted => 'not started';

  @override
  String get reportGoalStatePlanned => 'planned';

  @override
  String get reportGoalStateWithin => 'within the limit';

  @override
  String get reportGoalStateDueSoon => 'due soon';

  @override
  String get reportGoalStatePastLimit => 'past the limit';

  @override
  String reportGoalsOnPace(int onPace, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total goals',
      one: '1 goal',
    );
    return '$onPace of $_temp0 on pace';
  }

  @override
  String reportGoalsMet(int met, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total goals',
      one: '1 goal',
    );
    return '$met of $_temp0 met';
  }

  @override
  String get reportInsightAttention => 'Needs attention';

  @override
  String get reportInsightNotable => 'Worth a look';

  @override
  String get reportInsightObservation => 'Worth knowing';

  @override
  String get reportInsightInfo => 'For information';

  @override
  String get reportInsightBills => 'Bills';

  @override
  String get reportInsightNextTrip => 'Next trip';

  @override
  String reportInsightBehind(String progress, String more) {
    return '$progress, $more';
  }

  @override
  String reportInsightOver(String progress, String period, String over) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'today',
      'week': 'this week',
      'month': 'this month',
      'year': 'this year',
      'other': '',
    });
    return '$progress $_temp0, $over';
  }

  @override
  String reportInsightDone(String progress, String done) {
    return '$progress, $done';
  }

  @override
  String reportInsightStreakEnded(int count, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': 'period',
    });
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'the $count-$_temp0 streak ended',
      one: 'the 1-$_temp1 streak ended',
    );
    return '$_temp2';
  }

  @override
  String reportInsightAllowance(String left, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$left of $total days left',
      one: '$left of 1 day left',
    );
    return '$_temp0';
  }

  @override
  String reportInsightMonthsToGo(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months to go',
      one: '1 month to go',
    );
    return '$_temp0';
  }

  @override
  String reportInsightAllowanceUnused(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days unused',
      one: '1 day unused',
    );
    return '$_temp0';
  }

  @override
  String reportInsightDaysLeftInYear(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left in the year',
      one: '1 day left in the year',
    );
    return '$_temp0';
  }

  @override
  String reportInsightGapOverdue(int days, int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days since the last',
      one: '1 day since the last',
    );
    return '$_temp0, the limit is $limit';
  }

  @override
  String reportInsightGapOverdueLong(int limit) {
    return 'over a year since the last, the limit is $limit';
  }

  @override
  String reportInsightGapDue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'due in $days days',
      one: 'due in 1 day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightExpires(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'expires in $days days',
      one: 'expires in 1 day',
      zero: 'expires today',
    );
    return '$_temp0';
  }

  @override
  String reportInsightExpired(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'expired $days days ago',
      one: 'expired 1 day ago',
      zero: 'expired today',
    );
    return '$_temp0';
  }

  @override
  String reportInsightUnmarked(String day, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days not marked, the latest $day',
      one: 'not marked on $day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightEpisodeNext(String day) {
    return 'the usual gap puts the next around $day';
  }

  @override
  String reportInsightWeekdays(
    String best,
    String bestPercent,
    String worst,
    String worstPercent,
  ) {
    return '$best $bestPercent %, $worst $worstPercent %';
  }

  @override
  String reportInsightLateEvenings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count late evenings',
      one: '1 late evening',
    );
    return '$_temp0 in one week';
  }

  @override
  String reportInsightWeekend(String hours) {
    return '$hours on the weekend';
  }

  @override
  String reportInsightShortNights(int count, String hours) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nights',
      one: '1 night',
    );
    return '$_temp0 under $hours in one week';
  }

  @override
  String reportInsightBedtimeSpread(String spread) {
    return 'bedtimes vary by $spread';
  }

  @override
  String reportInsightMeetingShare(String hours, String percent) {
    return '$hours, $percent % of your work hours';
  }

  @override
  String reportInsightCancelled(int cancelled, int planned) {
    String _temp0 = intl.Intl.pluralLogic(
      planned,
      locale: localeName,
      other: '$cancelled of $planned cancelled',
      one: '$cancelled of 1 cancelled',
    );
    return '$_temp0';
  }

  @override
  String reportInsightRestGap(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'a break of $days days',
      one: 'a break of 1 day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightBillsAhead(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$amount due in the next $days days',
      one: '$amount due in the next day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightBillsYear(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$amount a year across $count bills',
      one: '$amount a year across 1 bill',
    );
    return '$_temp0';
  }

  @override
  String reportInsightTagGapLong(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days since the last, longer than usual',
      one: '1 day since the last, longer than usual',
    );
    return '$_temp0';
  }

  @override
  String reportInsightTagTop(String category, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'the most seen in $category, on $days days',
      one: 'the most seen in $category, on 1 day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightLeadTime(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'usually booked $days days ahead',
      one: 'usually booked a day ahead',
      zero: 'usually booked the same day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightOpenPast(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open past their day',
      one: '1 open past its day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightAhead(int count, String day) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ahead by $day',
      one: '1 ahead by $day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightTrip(String title, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$title in $days days',
      one: '$title tomorrow',
      zero: '$title today',
    );
    return '$_temp0';
  }

  @override
  String reportInsightUpOn(String value, String percent, String period) {
    return '$value, up $percent % on $period';
  }

  @override
  String reportInsightDownOn(String value, String percent, String period) {
    return '$value, down $percent % on $period';
  }

  @override
  String reportDueOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Overdue $count days',
      one: 'Overdue 1 day',
      zero: 'Overdue today',
    );
    return '$_temp0';
  }

  @override
  String reportDueIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Due in $count days',
      one: 'Due in 1 day',
      zero: 'Due today',
    );
    return '$_temp0';
  }

  @override
  String reportDueExpires(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Expires in $count days',
      one: 'Expires in 1 day',
      zero: 'Expires today',
    );
    return '$_temp0';
  }

  @override
  String reportDueExpired(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Expired $count days ago',
      one: 'Expired 1 day ago',
      zero: 'Expired today',
    );
    return '$_temp0';
  }

  @override
  String get reportDueNotMarked => 'not marked';

  @override
  String get reportDueLong => 'Over a year ago';

  @override
  String reportLastSeenAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: 'yesterday',
      zero: 'today',
    );
    return '$_temp0';
  }

  @override
  String reportCancelledCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cancelled',
      one: '1 cancelled',
    );
    return '$_temp0';
  }

  @override
  String reportLeadTime(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'booked $count days ahead',
      one: 'booked 1 day ahead',
      zero: 'booked the same day',
    );
    return '$_temp0';
  }

  @override
  String reportDaysUntil(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'in $count days',
      one: 'tomorrow',
      zero: 'today',
    );
    return '$_temp0';
  }

  @override
  String reportWorkingDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count working days',
      one: '1 working day',
    );
    return '$_temp0';
  }

  @override
  String reportPublicHolidays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count public holidays',
      one: '1 public holiday',
    );
    return '$_temp0';
  }

  @override
  String reportCaptionCountedAs(String hours) {
    return 'Hours incl. $hours counted as';
  }

  @override
  String reportCountedAsSpoken(String hours) {
    return 'including $hours counted as';
  }

  @override
  String get reportSectionTags => 'By tag';

  @override
  String get reportSectionWhen => 'When';

  @override
  String get reportSectionBalance => 'Balance';

  @override
  String reportTagCount(String kind, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count evenings',
      one: '1 evening',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trips',
      one: '1 trip',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count services',
      one: '1 service',
    );
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    String _temp4 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: 'once',
    );
    String _temp5 = intl.Intl.selectLogic(kind, {
      'social': '$_temp0',
      'trip': '$_temp1',
      'maintenance': '$_temp2',
      'workout': '$_temp3',
      'other': '$_temp4',
    });
    return '$_temp5';
  }

  @override
  String reportTagDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String reportTagLastSeen(String when, String day) {
    String _temp0 = intl.Intl.selectLogic(when, {
      'today': 'today',
      'yesterday': 'yesterday',
      'other': 'last $day',
    });
    return '$_temp0';
  }

  @override
  String reportTagSpoken(String name, String facts) {
    return 'tag $name, $facts';
  }

  @override
  String reportTagName(String name) {
    return 'tag $name';
  }

  @override
  String reportTagsMoreSpoken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more tags',
      one: '1 more tag',
    );
    return '$_temp0';
  }

  @override
  String get reportTagsLessSpoken => 'Show fewer tags';

  @override
  String reportWhenBusiest(String weekday, String hours) {
    return 'Busiest: $weekday · $hours';
  }

  @override
  String reportHourReading(String weekday, String hours, String count) {
    return '$weekday · $hours · $count';
  }

  @override
  String reportWhenSpoken(String weekday, String from, String to, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count timed days',
      one: '1 timed day',
    );
    return 'When. Busiest day $weekday, busiest hour $from to $to, over $_temp0.';
  }

  @override
  String reportBalanceSpoken(String area, String hours, String percent) {
    return '$area, $hours, $percent of the hours';
  }

  @override
  String get reportCompareWith => 'Compare with';

  @override
  String get reportComparePrevious => 'Previous period';

  @override
  String get reportCompareLastYear => 'Same period last year';

  @override
  String get reportCompareNoViews => 'No saved views';

  @override
  String reportCaptionBeside(String view) {
    return 'beside $view';
  }

  @override
  String get reportLegendLastYear => 'Last year';

  @override
  String reportTrendLastYearSpoken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events',
      one: '1 event',
    );
    return 'same period last year, $_temp0';
  }

  @override
  String get reportPeriodLastYear => 'Last year';

  @override
  String get reportSectionRecords => 'Records';

  @override
  String get reportSectionMonths => 'Months';

  @override
  String get reportDetailOpensHint => 'Opens details';

  @override
  String reportDetailOverTimeOf(String name) {
    return '$name over time';
  }

  @override
  String get calendarSettingsReportTitle => 'Report cards';

  @override
  String get calendarSettingsReportDescription =>
      'Which cards the report shows, and in which order';

  @override
  String get reportCardsSectionTitle => 'Cards';

  @override
  String get reportCardsReset => 'Reset to default';

  @override
  String get reportCardsResetDone => 'Order and cards reset';

  @override
  String get reportRecordBusiestMonth => 'Busiest month';

  @override
  String get reportRecordBusiestWeek => 'Busiest week';

  @override
  String get reportRecordSocialMonth => 'Most social month';

  @override
  String get reportRecordMoneyMonth => 'Biggest spend';

  @override
  String get reportRecordLongestTrip => 'Longest trip';

  @override
  String get reportRecordLongestStreak => 'Longest streak';

  @override
  String get reportRecordLongestGap => 'Longest gap';

  @override
  String reportRecordCaption(String subject, String value) {
    return '$subject · $value';
  }

  @override
  String reportRecordSpoken(String record, String subject, String value) {
    return '$record: $subject, $value';
  }

  @override
  String reportYearSpan(String first, String last) {
    return '$first – $last';
  }

  @override
  String reportDayRangeSameMonth(String month, String first, String last) {
    return '$month $first – $last';
  }

  @override
  String reportYearSpanSpoken(String first, String last) {
    return 'from $first to $last';
  }

  @override
  String reportYearDaySpoken(String day) {
    return 'on $day';
  }

  @override
  String reportYearMonthsSpoken(String category, String span, String months) {
    return '$category, $span. By month: $months.';
  }

  @override
  String reportYearMonthValue(String month, String value) {
    return '$month $value';
  }

  @override
  String reportGoalLongestStreak(int count) {
    return 'longest streak $count';
  }

  @override
  String reportGoalLongestStreakSpoken(String period, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    String _temp3 = intl.Intl.selectLogic(period, {
      'day': 'longest streak $_temp0',
      'week': 'longest streak $_temp1',
      'month': 'longest streak $_temp2',
      'other': 'longest streak $count',
    });
    return '$_temp3';
  }

  @override
  String reportBalanceLastYear(String hours) {
    return 'last year $hours';
  }

  @override
  String reportBalanceLastYearSpoken(
    String area,
    String hours,
    String lastHours,
  ) {
    return '$area, $hours, last year $lastHours';
  }

  @override
  String get howToUseAntaDesc => 'Calendar, notes, backup and settings';

  @override
  String get guideHubIntro =>
      'Four short guides. Search here to look through all of them at once.';

  @override
  String get guideHubSectionGuides => 'Guides';

  @override
  String get guideBookCalendarCaption =>
      'The screen, events, alerts, attendance, the overview, a practice calendar';

  @override
  String get guideBookNotesTitle => 'Notes and the editor';

  @override
  String get guideBookNotesCaption =>
      'Folders, writing, markdown, lists, your own shortcuts, the money ledger, autocomplete, counters';

  @override
  String get guideBookSyncTitle => 'Sync and sharing';

  @override
  String get guideBookSyncCaption =>
      'Your phones in step, pairing, sharing events, categories and folders, stopping';

  @override
  String get syncGuideIntro =>
      'Keep your phones in step, and share what you choose with one person.';

  @override
  String get guideBookAppTitle => 'Backup and settings';

  @override
  String get guideBookAppCaption =>
      'The main menu, keeping a copy of your notes, the settings';

  @override
  String get notesGuideIntro =>
      'Tap a page. Each example shows what you type and what you get.';

  @override
  String get appGuideIntro => 'Tap a page. Nothing here changes a setting.';

  @override
  String get guideExampleTyped => 'You type';

  @override
  String get guideExampleShown => 'You get';

  @override
  String get notesGuidePageBasics => 'Folders and notes';

  @override
  String get notesGuidePageBasicsCaption =>
      'Making a note, finding it again, moving, labelling, deleting';

  @override
  String get notesGuideBasicsLead =>
      'ANTA keeps notes in folders, like pages in binders. The first screen holds your folders: make one there, and your notes go inside it.';

  @override
  String get notesGuideBasicsCreateTitle => 'Making a note';

  @override
  String notesGuideBasicsCreateBody(String newNote) {
    return 'Open a folder and tap “$newNote” at the bottom. The note opens at once and is kept from the first letter. A title can come later: tap the title at the top to set it.';
  }

  @override
  String get notesGuideBasicsFoldersTitle => 'Folders inside folders';

  @override
  String notesGuideBasicsFoldersBody(String newFolder) {
    return '“$newFolder” makes a folder where you are. Folders can hold folders, so a binder can have sections. Tap a folder to go in; the arrow at the top takes you back out.';
  }

  @override
  String get notesGuideBasicsSavedTitle => 'There is no Save button';

  @override
  String notesGuideBasicsSavedBody(String saveStatusSaved) {
    return 'A note is saved on its own a few seconds after you stop typing, and again when you leave it. The word at the top of a note says “$saveStatusSaved” when it is done.';
  }

  @override
  String get notesGuideBasicsReopenTitle => 'ANTA opens where you left it';

  @override
  String get notesGuideBasicsReopenBody =>
      'Close the app in the middle of a note and it comes back to that note, on the same line. Folders remember their place too.';

  @override
  String get notesGuideBasicsMenuTitle => 'A folder\'s ⋮ menu';

  @override
  String notesGuideBasicsMenuBody(
    String renameFolder,
    String moveToFolder,
    String sortBy,
    String shareFolder,
    String importNoteOrFolder,
    String select,
  ) {
    return '“$renameFolder”, “$moveToFolder”, “$sortBy”, “$shareFolder” and “$importNoteOrFolder” are in the ⋮ at the top of a folder; the first screen\'s ⋮ has only “$sortBy”, “$select” and “$importNoteOrFolder”. “$select” starts picking several notes at once.';
  }

  @override
  String get notesGuideBasicsHoldTitle => 'Hold to select several';

  @override
  String notesGuideBasicsHoldBody(
    String moveSelected,
    String labelSelected,
    String shareSelected,
    String deleteSelected,
  ) {
    return 'Hold a note or a folder to select it, then tap others to add them. A bar appears with “$moveSelected”, “$labelSelected”, “$shareSelected” and “$deleteSelected” for the whole selection.';
  }

  @override
  String get notesGuideBasicsSortTitle => 'Sorting and arranging';

  @override
  String notesGuideBasicsSortBody(String sortNotes, String sortByCustom) {
    return '“$sortNotes” orders a folder by title, by date or by colour label. Choose “$sortByCustom” to arrange notes and folders yourself, by dragging them.';
  }

  @override
  String get notesGuideBasicsLabelsTitle => 'Colour labels';

  @override
  String notesGuideBasicsLabelsBody(String labelAction, String sortByLabel) {
    return '“$labelAction” gives a note or a folder a colour, drawn as a stripe along its edge. Sorting by “$sortByLabel” groups them by colour.';
  }

  @override
  String get notesGuideBasicsDeleteTitle => 'Deleting';

  @override
  String notesGuideBasicsDeleteBody(String guideBookAppTitle) {
    return 'Deleting asks first, and then it is final: there is no bin to take a note back from. A deleted folder takes its notes with it. The way back is a backup — the “$guideBookAppTitle” guide shows how to keep one.';
  }

  @override
  String get notesGuideBasicsSearchTitle => 'Finding a note';

  @override
  String get notesGuideBasicsSearchBody =>
      'The magnifier at the top searches every folder: titles and the text inside notes. Tap a result to open the note.';

  @override
  String get notesGuideBasicsAllTitle => 'All notes, recent notes';

  @override
  String notesGuideBasicsAllBody(String allNotes, String recent) {
    return 'The first folder has two rows that are not folders: “$allNotes” lists every note in one place and “$recent” the ones you touched last.';
  }

  @override
  String get notesGuidePageEditor => 'Writing a note';

  @override
  String get notesGuidePageEditorCaption =>
      'The screen, the bar above the keyboard, the ⋮ menu, undo, find';

  @override
  String get notesGuideEditorLead =>
      'A note is a page of text. A few symbols shape it, and the bar above the keyboard types them for you.';

  @override
  String get notesGuideEditorLiveTitle => 'You see the result as you type';

  @override
  String get notesGuideEditorLiveBody =>
      'Type **bold** and the stars disappear, leaving bold text. The symbols show again only on the line you are on, so you can change them; move away and they hide.';

  @override
  String get notesGuideEditorBarTitle => 'The bar above the keyboard';

  @override
  String notesGuideEditorBarBody(
    String headers,
    String bulletList,
    String checkbox,
  ) {
    return 'Each button writes a shape for you — “$headers”, “$bulletList”, “$checkbox” — so you never have to remember a symbol. Select text first and the shape wraps it. The bar scrolls sideways; there is more to the right.';
  }

  @override
  String get notesGuideEditorUndoTitle => 'Undo and redo';

  @override
  String get notesGuideEditorUndoBody =>
      'The two arrows on the bar take back or redo your last changes, as many steps as you need.';

  @override
  String get notesGuideEditorTitleTitle => 'The title';

  @override
  String get notesGuideEditorTitleBody =>
      'Tap the title at the top to change it. Two notes in one folder cannot share a title; ANTA tells you when one would.';

  @override
  String get notesGuideEditorMenuTitle => 'The ⋮ menu';

  @override
  String notesGuideEditorMenuBody(
    String shareNote,
    String moveToFolder,
    String labelAction,
    String openFolder,
    String deleteNote,
  ) {
    return '“$shareNote” hands the text to another app, “$moveToFolder” files it elsewhere, “$labelAction” colours it, “$openFolder” shows where it lives and “$deleteNote” removes it — after asking.';
  }

  @override
  String get notesGuideEditorFindTitle => 'Find in this note';

  @override
  String get notesGuideEditorFindBody =>
      'The magnifier at the top searches this note only. The arrows step through the hits, tapping the counter lists them all, and the bar\'s options menu adds a field that replaces.';

  @override
  String get notesGuideEditorFontTitle => 'Bigger or smaller text';

  @override
  String notesGuideEditorFontBody(
    String decreaseFontSize,
    String increaseFontSize,
  ) {
    return '“$decreaseFontSize” and “$increaseFontSize” on the bar change the text size of every note. Your phone\'s own text size applies on top.';
  }

  @override
  String get notesGuideEditorTapTitle => 'Things you can tap';

  @override
  String get notesGuideEditorTapBody =>
      'Tap a checkbox to tick it, a #tag to find every note that has it, a [[note link]] to open that note, a \$\$ total to see what went into it, a web link to open it.';

  @override
  String get notesGuidePageMarkdown => 'Markdown basics';

  @override
  String get notesGuidePageMarkdownCaption =>
      'Headings, bold, lists, checkboxes, quotes, links, tables';

  @override
  String get notesGuideMarkdownLead =>
      'Markdown is a handful of symbols that shape plain text. Type them, or let the bar do it.';

  @override
  String get notesGuideExHeadingSource =>
      '# Leg day\n## Warm-up\nFive minutes on the bike';

  @override
  String get notesGuideExHeadingCaption =>
      'A # and a space start a heading. Two make a smaller one.';

  @override
  String get notesGuideExEmphasisSource =>
      '**Heavy** day, *felt good*, ~~skipped~~ the rows, ==new record==';

  @override
  String get notesGuideExEmphasisCaption =>
      'Two stars make bold, one star italic, two tildes cross out, two equals signs highlight.';

  @override
  String get notesGuideExListSource => '- Squat\n- Bench\n- Row';

  @override
  String get notesGuideExListCaption =>
      'A dash and a space make a bullet. Enter at the end of an item starts the next; Enter on an empty item ends the list.';

  @override
  String get notesGuideExNumberedSource =>
      '1. Warm up\n2. Work sets\n3. Stretch';

  @override
  String get notesGuideExNumberedCaption =>
      'A number and a dot make a numbered list. Enter continues the count for you.';

  @override
  String get notesGuideExTaskSource => '- [ ] Water\n- [x] Protein';

  @override
  String notesGuideExTaskCaption(String checkbox) {
    return 'A dash, a space and [ ] make a checkbox. Tap it to tick it; the bar\'s “$checkbox” button starts one.';
  }

  @override
  String get notesGuideExQuoteSource => '> Form before weight';

  @override
  String get notesGuideExQuoteCaption =>
      'A > sets a line apart as a quote, with a bar at its left.';

  @override
  String get notesGuideExLinkSource => '[Program](https://example.com)';

  @override
  String get notesGuideExLinkCaption =>
      'Text in square brackets, the address in round ones. Tap the text to open the address.';

  @override
  String get notesGuideMarkdownTableTitle => 'Tables, lightly';

  @override
  String notesGuideMarkdownTableBody(String shortcutTable) {
    return 'Cells between vertical bars make a table row. ANTA keeps such a row in a fixed-width font so the columns line up; the bar\'s “$shortcutTable” button writes an empty one.';
  }

  @override
  String get notesGuidePageLists => 'Lists and nesting';

  @override
  String get notesGuidePageListsCaption =>
      'Continuing a list, nesting items, pulling them back, checkboxes';

  @override
  String get notesGuideListsLead =>
      'Most notes are lists: exercises, sets, groceries. ANTA keeps them tidy while you type.';

  @override
  String get notesGuideExNestedSource =>
      '- Legs\n  - Squat 5×5\n  - Lunges\n- Back\n  - Deadlift';

  @override
  String get notesGuideExNestedCaption =>
      'An item pushed in under another is nested. It gets a hollow bullet; a third level gets a square.';

  @override
  String get notesGuideListsEnterTitle => 'Enter continues the list';

  @override
  String get notesGuideListsEnterBody =>
      'Enter at the end of an item starts the next at the same depth — a checkbox item starts another empty box, a numbered item the next number. Enter on an empty item moves it out one level; on an outermost item it ends the list and leaves a plain line.';

  @override
  String get notesGuideListsNestTitle => 'Three ways to nest';

  @override
  String get notesGuideListsNestBody =>
      'On an empty item, press Space once to push it under the item above. Or swipe the line you are on to the right. Or tap the bar\'s indent arrow. Swipe left, tap the outdent arrow, or press Enter on an empty item to pull it back out.';

  @override
  String get notesGuideListsCapTitle => 'One step at a time';

  @override
  String get notesGuideListsCapBody =>
      'An item can sit one level deeper than the item above it, never more, so a list cannot wander off the screen.';

  @override
  String get notesGuideListsTaskTitle => 'Ticking off';

  @override
  String get notesGuideListsTaskBody =>
      'Tap a checkbox to tick it and tap it again to clear it. The keyboard stays where it is, so a list of sets can be ticked off mid-workout.';

  @override
  String get notesGuidePageOwn => 'ANTA\'s own markdown';

  @override
  String get notesGuidePageOwnCaption =>
      'Tags, callouts, colours, placeholders, links between notes, today\'s date';

  @override
  String get notesGuideOwnLead =>
      'A few shapes are ANTA\'s own. Each has a button on the bar too.';

  @override
  String get notesGuideExTagSource => 'Deadlift 140 kg #pr #legday';

  @override
  String get notesGuideExTagCaption =>
      'A word after # is a tag. Tap it to find every note that carries it.';

  @override
  String get notesGuideExCalloutSource =>
      '> [!TIP]\n> Warm up before the heavy sets';

  @override
  String get notesGuideExCalloutCaption =>
      'A quote that starts with [!TIP] becomes a coloured box with an icon. NOTE, WARNING, IMPORTANT, SUCCESS and QUESTION work the same way in place of TIP.';

  @override
  String notesGuideExColourSource(String open, String close) {
    return '${open}red:Max effort$close and ==green:done==';
  }

  @override
  String notesGuideExColourCaption(String markdownColorsTitle) {
    return 'A colour name before the text colours it; inside two equals signs it colours the highlight. The names are red, orange, yellow, green, teal, blue, purple, pink and gray — or your own, from “$markdownColorsTitle”.';
  }

  @override
  String notesGuideExGhostSource(String open, String close) {
    return 'Squat $open${open}weight$close$close kg × $open${open}reps$close$close';
  }

  @override
  String notesGuideExGhostCaption(String shortcutGhostText) {
    return 'Text in double braces is a placeholder, shown dimmed. Tap it and type to fill it in — a template for a workout you repeat. The bar\'s “$shortcutGhostText” button makes one.';
  }

  @override
  String get notesGuideExWikiSource => 'Same warm-up as [[Leg day]]';

  @override
  String get notesGuideExWikiCaption =>
      'A note\'s title in double brackets links to that note. Tap it to open the note; if no note has that title, ANTA says so.';

  @override
  String get notesGuideOwnDateTitle => 'Today\'s date';

  @override
  String notesGuideOwnDateBody(String currentDate) {
    return 'The bar\'s “$currentDate” button types today\'s date, so a log line starts itself.';
  }

  @override
  String get notesGuidePageMoney => 'The money ledger';

  @override
  String get notesGuidePageMoneyCaption => 'Lines that start with \$ add up';

  @override
  String notesGuideMoneyLead(
    String moneyLedgerEnabledLabel,
    String settingsRowEditor,
    String moneySection,
  ) {
    return 'Any note can keep a running total. Switch on “$moneyLedgerEnabledLabel” in “$settingsRowEditor” › “$moneySection” first; then lines that start with \$ are the ledger and everything else stays ordinary text.';
  }

  @override
  String get notesGuideExMoneyBasicSource =>
      '\$= 500 budget\n\$- 40 gym\n\$+ 25 refund\n\$\$ left';

  @override
  String get notesGuideExMoneyBasicCaption =>
      '\$= sets the starting amount, \$- spends, \$+ adds — each shows the balance after it in grey. \$\$ shows the total so far as a coloured chip.';

  @override
  String get notesGuideExMoneyMonthsSource =>
      '## March\n\$= 500\n\$- 120 shoes\n\$? March';

  @override
  String get notesGuideExMoneyMonthsCaption =>
      '\$? shows how much changed since the last \$=. One \$= under each month\'s heading makes a monthly ledger.';

  @override
  String get notesGuideExMoneyTargetSource =>
      '\$= 500\n\$! 300 groceries\n\$- 120 groceries\n\$!';

  @override
  String get notesGuideExMoneyTargetCaption =>
      '\$! with an amount sets a target. A \$! on its own shows what is left of it after the spending since then — green while under, red when over. Neither changes the balance.';

  @override
  String get notesGuideMoneyTapTitle => 'Tap a total';

  @override
  String get notesGuideMoneyTapBody =>
      'Tap a \$\$ or \$? value to see every line that went into it.';

  @override
  String get notesGuideMoneyMoreTitle => 'Multiply and divide';

  @override
  String get notesGuideMoneyMoreBody =>
      '\$* 1.19 multiplies the balance, for a tax; \$/ 2 divides it, for a bill split in two.';

  @override
  String get notesGuideMoneySettingsTitle => 'Currency and start balance';

  @override
  String notesGuideMoneySettingsBody(
    String settingsRowEditor,
    String moneySection,
    String moneyLedgerEnabledLabel,
  ) {
    return '“$settingsRowEditor” › “$moneySection” also sets the symbol, where it goes and a start balance every note begins from; a single note can have its own currency. If \$ lines show as plain text, “$moneyLedgerEnabledLabel” is still off there.';
  }

  @override
  String get notesGuideMoneyCalendarTitle => 'On the calendar';

  @override
  String get notesGuideMoneyCalendarBody =>
      'An event\'s linked note shows its money on the calendar: a bar under the day and the month\'s total in the header.';

  @override
  String get notesGuideMoneyButtonsTitle => 'On the bar';

  @override
  String notesGuideMoneyButtonsBody(
    String shortcutMoneyAdd,
    String shortcutMoneySubtract,
    String shortcutMoneyStart,
    String shortcutMoneyTotal,
    String shortcutMoneyChange,
    String shortcutMoneyTarget,
  ) {
    return 'Each ledger line has a button: “$shortcutMoneyAdd”, “$shortcutMoneySubtract”, “$shortcutMoneyStart”, “$shortcutMoneyTotal”, “$shortcutMoneyChange”, “$shortcutMoneyTarget”.';
  }

  @override
  String get notesGuidePageBar => 'The bar';

  @override
  String get notesGuidePageBarCaption =>
      'Rearranging buttons, your own shortcuts, several bars';

  @override
  String notesGuideBarLead(String settingsRowEditor) {
    return 'The bar above the keyboard is yours to arrange. Everything about it lives in “$settingsRowEditor”.';
  }

  @override
  String get notesGuideBarShortcutsTitle => 'Shortcuts';

  @override
  String notesGuideBarShortcutsBody(String shortcuts) {
    return 'Each button is a shortcut: text it writes, or wraps around what you selected. Under “$shortcuts”, drag them into a new order and hide the ones you never use.';
  }

  @override
  String get notesGuideBarOwnTitle => 'Your own shortcut';

  @override
  String notesGuideBarOwnBody(String shortcuts, String page) {
    return 'Tap + on the “$shortcuts” page to make one: a line you write often — a set format, the heading you start every day with — becomes a button. “$page” in this guide walks through it.';
  }

  @override
  String get notesGuideBarUtilityTitle => 'Utility buttons';

  @override
  String notesGuideBarUtilityBody(String utilityButtons) {
    return 'Undo, redo, indent, paste, text size, share, counters, jump to the top or the bottom: “$utilityButtons” chooses which of them show, and in what order.';
  }

  @override
  String get notesGuideBarReorderTitle => 'Rearrange from the note';

  @override
  String notesGuideBarReorderBody(String reorderShortcuts) {
    return 'The bar\'s “$reorderShortcuts” button turns the buttons into chips you can drag, right there in the note.';
  }

  @override
  String get notesGuideBarProfilesTitle => 'Several bars';

  @override
  String notesGuideBarProfilesBody(
    String manageBarProfiles,
    String switchBar,
    String perNoteBarAssignment,
  ) {
    return '“$manageBarProfiles” keeps more than one bar — one for workouts, one for money. With two or more, the bar\'s “$switchBar” button changes the bar for the note you are in, and “$perNoteBarAssignment” lists those choices.';
  }

  @override
  String get notesGuideBarLayoutTitle => 'Two strips or one';

  @override
  String notesGuideBarLayoutBody(String splitToolbar, String pinUndoRedo) {
    return '“$splitToolbar” keeps the utility buttons in a strip of their own at the right, scrolling apart from your shortcuts; “$pinUndoRedo” keeps undo and redo in view while the rest of the bar scrolls.';
  }

  @override
  String get notesGuidePageAutocomplete => 'Autocomplete';

  @override
  String get notesGuidePageAutocompleteCaption =>
      'Your own word lists, offered while you type';

  @override
  String get notesGuideAutocompleteLead =>
      'Give ANTA your lists — exercises, meals, clients — and it offers them as you type, so a long name is one tap.';

  @override
  String get notesGuideAutoListsTitle => 'Make a list';

  @override
  String notesGuideAutoListsBody(
    String settingsRowEditor,
    String vocabularySection,
    String vocabularyOptions,
    String vocabularies,
    String vocabularyEditAs,
    String vocabularyViewText,
  ) {
    return '“$settingsRowEditor” › “$vocabularySection” › “$vocabularyOptions” › “$vocabularies”. Add terms row by row, or set “$vocabularyEditAs” to “$vocabularyViewText” and type one entry per line — both are the same list.';
  }

  @override
  String get notesGuideAutoTriggerTitle => 'Type @ and a few letters';

  @override
  String notesGuideAutoTriggerBody(String vocabularyTriggerLabel) {
    return 'After a space, type the trigger (“$vocabularyTriggerLabel”, @ unless you change it) and a few letters: @ben offers Bench press — and so do @bp, @pr ben and a slip like @bnech. Tap the suggestion and it is typed for you, as plain text.';
  }

  @override
  String get notesGuideAutoKeywordsTitle => 'Other names for a term';

  @override
  String get notesGuideAutoKeywordsBody =>
      'After a term, add ;; and the words you would also type for it: Bench press ;; bp, flat bench. They find the term and are never written into your note.';

  @override
  String get notesGuideAutoSectionsTitle => 'Sections';

  @override
  String get notesGuideAutoSectionsBody =>
      'A line starting with ;; is a heading, and the terms under it are its section. Switch a section off and its terms stay in the list but are no longer offered.';

  @override
  String get notesGuideAutoScopeTitle => 'One list, or one section';

  @override
  String get notesGuideAutoScopeBody =>
      'Name a list before a colon — @exercises:ben — and only that list is searched. A section\'s name works the same way, and @exercises/legs: names a section of one list. Two names with a comma between them search both.';

  @override
  String get notesGuideAutoGhostTitle => 'Placeholders know your lists';

  @override
  String notesGuideAutoGhostBody(String open, String close) {
    return 'Tap a placeholder whose name matches one of your lists or sections — $open${open}exercise$close$close for a list called Exercises — and it is offered. A template fills itself in two taps.';
  }

  @override
  String get notesGuideAutoLearnedTitle => 'What you pick comes first';

  @override
  String notesGuideAutoLearnedBody(
    String vocabularyOrder,
    String vocabularyOrderListed,
    String vocabularyForgetUsage,
  ) {
    return 'ANTA remembers the terms you pick and offers them first; the one you chose for a few letters leads the next time you type those letters. “$vocabularyOrder” set to “$vocabularyOrderListed” keeps your lists\' own order, and “$vocabularyForgetUsage” starts over.';
  }

  @override
  String get notesGuideAutoByNameTitle => 'A list only when you ask';

  @override
  String notesGuideAutoByNameBody(String vocabularyByNameOnly) {
    return 'Mark a list “$vocabularyByNameOnly” and its terms stay out of the way until you name it: @people: or a placeholder called People.';
  }

  @override
  String get notesGuideAutoPlainTitle => 'Without the trigger';

  @override
  String notesGuideAutoPlainBody(String vocabularySuggestWithoutTrigger) {
    return '“$vocabularySuggestWithoutTrigger” offers a term as soon as a word starts like it, three letters in. It is off until you switch it on.';
  }

  @override
  String get notesGuideAutoIgnoreTitle => 'Ignoring it costs nothing';

  @override
  String notesGuideAutoIgnoreBody(String vocabularySuggestTerms) {
    return 'Keep typing and the suggestions close; what you typed stays exactly as it is. “$vocabularySuggestTerms” turns the feature off altogether.';
  }

  @override
  String get notesGuidePageCounters => 'Counters';

  @override
  String get notesGuidePageCountersCaption =>
      'Numbers you tap up: sets, glasses of water, days in a row';

  @override
  String get notesGuideCountersLead =>
      'A counter is a number with its own + button. Keep one across the app, or one per note.';

  @override
  String get notesGuideCountersMakeTitle => 'Make one';

  @override
  String notesGuideCountersMakeBody(String counterSettings, String addCounter) {
    return '“$counterSettings” in the main menu lists your counters. “$addCounter” makes a new one: give it a name, a start value and a step.';
  }

  @override
  String get notesGuideCountersNoteTitle => 'From inside a note';

  @override
  String notesGuideCountersNoteBody(String counterInsertTooltip) {
    return 'The bar\'s “$counterInsertTooltip” button lists your counters. Pick one: it goes up by one step and the new number is typed where you are.';
  }

  @override
  String get notesGuideCountersScopeTitle => 'Across the app, or per note';

  @override
  String notesGuideCountersScopeBody(
    String counterScope,
    String counterScopeGlobalDesc,
    String counterScopePerNoteDesc,
  ) {
    return '“$counterScope” decides: “$counterScopeGlobalDesc”, or “$counterScopePerNoteDesc” — a tally that belongs to that note alone.';
  }

  @override
  String get notesGuideCountersPinTitle => 'Pinning';

  @override
  String notesGuideCountersPinBody(String pinCounter) {
    return '“$pinCounter” keeps a counter at the top of the list, so the ones you use every day come first.';
  }

  @override
  String get notesGuideCountersShortcutTitle => 'A button that counts';

  @override
  String notesGuideCountersShortcutBody(
    String shortcuts,
    String counterBindingsTitle,
  ) {
    return 'In “$shortcuts”, a shortcut can be bound to a counter (“$counterBindingsTitle”): each tap can count it up and type its number — one button per set.';
  }

  @override
  String get notesGuidePageSettings => 'Where the settings are';

  @override
  String get notesGuidePageSettingsCaption => 'Which page holds what';

  @override
  String notesGuideSettingsLead(String settingsHubTitle) {
    return '“$settingsHubTitle” in the main menu lists every settings page with a line on what it holds; its search finds the page that holds a section by the section\'s name.';
  }

  @override
  String notesGuideSettingsGeneralTitle(String settingsRowGeneral) {
    return '“$settingsRowGeneral”';
  }

  @override
  String notesGuideSettingsGeneralBody(String settingsRowGeneralDesc) {
    return '$settingsRowGeneralDesc: what opens at launch, how a folder shows its notes, the editor\'s line wrapping and line numbers.';
  }

  @override
  String notesGuideSettingsEditorTitle(String settingsRowEditor) {
    return '“$settingsRowEditor”';
  }

  @override
  String get notesGuideSettingsEditorBody =>
      'Shortcuts and bars, utility buttons, text colours, the money ledger, autocomplete — each a section you can fold away.';

  @override
  String notesGuideSettingsCountersTitle(String counterSettings) {
    return '“$counterSettings”';
  }

  @override
  String get notesGuideSettingsCountersBody =>
      'Your counters, their pins, and which of them vary per note.';

  @override
  String notesGuideSettingsLookTitle(
    String settingsRowTheme,
    String languageSettings,
  ) {
    return '“$settingsRowTheme” and “$languageSettings”';
  }

  @override
  String notesGuideSettingsLookBody(String themeSettingsDesc) {
    return '$themeSettingsDesc; English, German or Romanian. Text size follows your phone\'s setting.';
  }

  @override
  String get notesGuideSettingsPerNoteTitle => 'What a single note can have';

  @override
  String get notesGuideSettingsPerNoteBody =>
      'Its own bar, its own currency and its own counter values. Everything else is shared by all notes.';

  @override
  String get notesGuidePageSafe => 'Nothing gets lost';

  @override
  String get notesGuidePageSafeCaption =>
      'Auto-save, the word at the top, the way back';

  @override
  String get notesGuideSafeLead =>
      'ANTA is built so a note survives anything short of losing the phone.';

  @override
  String get notesGuideSafeAutosaveTitle => 'Saved as you go';

  @override
  String get notesGuideSafeAutosaveBody =>
      'Text is saved a few seconds after you stop typing and every half minute while you keep going; a save that fails is retried. The most you could lose is the last moment.';

  @override
  String get notesGuideSafeStatusTitle => 'The word at the top';

  @override
  String notesGuideSafeStatusBody(
    String saveStatusSaved,
    String saveStatusSaving,
    String saveStatusUnsaved,
    String saveStatusError,
  ) {
    return '“$saveStatusSaved”, “$saveStatusSaving” or “$saveStatusUnsaved” — a glance says where things stand. “$saveStatusError” means the phone refused the write; keep going, ANTA tries again.';
  }

  @override
  String get notesGuideSafeEventTitle => 'A note on an event';

  @override
  String notesGuideSafeEventBody(String eventLinkedNote) {
    return 'A calendar event can point to a note (“$eventLinkedNote”): the plan for a session, what it cost. Open the note from the event.';
  }

  @override
  String get notesGuideSafeBackupTitle => 'The way back';

  @override
  String notesGuideSafeBackupBody(
    String guideBookAppTitle,
    String guideBookSyncTitle,
  ) {
    return 'Deleting is final, and this phone holds the only copy until you keep another. The “$guideBookAppTitle” guide shows how to back up, and “$guideBookSyncTitle” how to sync.';
  }

  @override
  String get notesGuideSafeShareTitle => 'Getting text out';

  @override
  String notesGuideSafeShareBody(String shareNote) {
    return '“$shareNote” hands a note to any other app — a message, mail, a drive — as a file in the format you pick.';
  }

  @override
  String get appGuidePageMenu => 'The main menu';

  @override
  String get appGuidePageMenuCaption => 'What the ☰ at the top left holds';

  @override
  String get appGuideMenuLead =>
      'The ☰ at the top left opens the main menu. It lists places, not settings: every row is somewhere you go.';

  @override
  String get appGuideMenuAccountTitle => 'The top row';

  @override
  String appGuideMenuAccountBody(
    String drawerAccountNotSyncing,
    String sharingSettings,
  ) {
    return 'Once you are signed in, the top row shows who it is and when the notes last synced — or “$drawerAccountNotSyncing” while sync is off. Tap it to open “$sharingSettings”.';
  }

  @override
  String appGuideMenuCalendarTitle(String calendar) {
    return '“$calendar”';
  }

  @override
  String appGuideMenuCalendarBody(
    String calendar,
    String calendarOverview,
    String reportTitle,
    String checks,
    String calendarCategories,
    String alertsTitle,
    String calendarGuideTitle,
    String howToUseAnta,
  ) {
    return '“$calendar” is the month; “$calendarOverview” lists what is coming; “$reportTitle” counts what you did; “$checks” tells whether you kept to what you set out to do; “$calendarCategories” and “$alertsTitle” manage colours and alerts. The “$calendarGuideTitle” guide, under “$howToUseAnta”, explains them all.';
  }

  @override
  String appGuideMenuNotesTitle(String notes) {
    return '“$notes”';
  }

  @override
  String appGuideMenuNotesBody(String counterSettings) {
    return '“$counterSettings”: your counters and their pins. The notes themselves are not in the menu: they are the folders ANTA opens on.';
  }

  @override
  String appGuideMenuAppTitle(String appGroupLabel) {
    return '“$appGroupLabel”';
  }

  @override
  String appGuideMenuAppBody(
    String settingsHubTitle,
    String howToUseAnta,
    String about,
  ) {
    return '“$settingsHubTitle” holds every setting; “$howToUseAnta” is this guide; “$about” shows the version.';
  }

  @override
  String get appGuideMenuBackTitle => 'Going back';

  @override
  String get appGuideMenuBackBody =>
      'The arrow at the top left, or your phone\'s back gesture, returns to where you came from — in the end, to your folders.';

  @override
  String get appGuidePageSettings => 'Settings worth knowing';

  @override
  String get appGuidePageSettingsCaption =>
      'Dark mode, language, permissions, where ANTA opens';

  @override
  String appGuideSettingsLead(String settingsHubTitle) {
    return 'Everything is in “$settingsHubTitle”. These are the settings a newcomer meets first.';
  }

  @override
  String appGuideSettingsThemeTitle(String settingsRowTheme) {
    return '“$settingsRowTheme”';
  }

  @override
  String appGuideSettingsThemeBody(String themeSettingsDesc) {
    return '$themeSettingsDesc. Text size follows your phone\'s own setting.';
  }

  @override
  String appGuideSettingsLanguageTitle(String languageSettings) {
    return '“$languageSettings”';
  }

  @override
  String get appGuideSettingsLanguageBody =>
      'English, German or Romanian, for the whole app.';

  @override
  String appGuideSettingsPermissionsTitle(String permissionsTitle) {
    return '“$permissionsTitle”';
  }

  @override
  String appGuideSettingsPermissionsBody(String settingsHubTitle) {
    return 'What the phone lets ANTA do: ring an alarm, show a notification, and so on. When something needed is off, the “$settingsHubTitle” row in the main menu says so in red.';
  }

  @override
  String get appGuideSettingsStartupTitle => 'Where ANTA opens';

  @override
  String appGuideSettingsStartupBody(
    String settingsRowGeneral,
    String startupSection,
    String restoreLocation,
  ) {
    return '“$settingsRowGeneral” › “$startupSection”: “$restoreLocation” chooses what ANTA reopens after a restart — everything, only your folders and notes, or nothing, so it always starts at your folders.';
  }

  @override
  String get appGuideSettingsSearchTitle => 'Finding a setting';

  @override
  String appGuideSettingsSearchBody(
    String settingsHubTitle,
    String autoSaveSection,
    String languageSettings,
  ) {
    return 'The search at the top of “$settingsHubTitle” looks through every page\'s sections: type “$autoSaveSection” or “$languageSettings” and the page that holds it appears.';
  }

  @override
  String get appGuidePageBackup => 'Backup and restore';

  @override
  String get appGuidePageBackupCaption =>
      'Keeping a copy of your notes, and getting it back';

  @override
  String get appGuideBackupLead =>
      'Your notes live on this phone. A copy somewhere else is what makes a lost phone a nuisance instead of a loss.';

  @override
  String get appGuideBackupFolderTitle => 'Share a folder';

  @override
  String appGuideBackupFolderBody(String shareFolder) {
    return '“$shareFolder” in a folder\'s ⋮ menu packs it — notes and subfolders — into one file and hands it to another app: mail it to yourself, or drop it in a drive.';
  }

  @override
  String get appGuideBackupSelectionTitle => 'Share a selection';

  @override
  String appGuideBackupSelectionBody(String shareSelected) {
    return 'Hold to select notes and folders, then “$shareSelected” packs just those.';
  }

  @override
  String get appGuideBackupImportTitle => 'Bring a copy back';

  @override
  String appGuideBackupImportBody(String importNoteOrFolder) {
    return '“$importNoteOrFolder” in a folder\'s ⋮ menu takes such a file — or a single markdown file — and puts its notes in that folder.';
  }

  @override
  String get appGuideBackupDatabaseTitle => 'The whole database';

  @override
  String appGuideBackupDatabaseBody(
    String settingsRowDatabases,
    String settingsHubTitle,
    String shareDatabase,
    String importDatabase,
  ) {
    return '“$settingsRowDatabases” in “$settingsHubTitle” works on everything at once: “$shareDatabase” sends one file with every folder, note, counter and event; “$importDatabase” loads such a file as a new database.';
  }

  @override
  String get appGuideBackupSwitchTitle => 'More than one database';

  @override
  String get appGuideBackupSwitchBody =>
      'You can keep several databases — work and home — and switch between them on the same page. ANTA restarts on the one you pick.';

  @override
  String get appGuideBackupFirstRunTitle => 'On a new phone';

  @override
  String appGuideBackupFirstRunBody(String restoreFromBackup) {
    return 'The first screen offers “$restoreFromBackup”: pick a backup file and everything is back before you have made a single note.';
  }

  @override
  String get syncGuidePageSync => 'Sync between your phones';

  @override
  String get syncGuidePageSyncCaption =>
      'Sign in once, the same notes on every phone';

  @override
  String get syncGuideSyncLead =>
      'One account, the same notes and calendar on every phone you sign in on. It is off until you turn it on.';

  @override
  String get syncGuideSignInTitle => 'Sign in once';

  @override
  String syncGuideSignInBody(
    String sharingSettings,
    String settingsHubTitle,
    String signInWithGoogle,
  ) {
    return '“$sharingSettings” in “$settingsHubTitle”: “$signInWithGoogle”. Your notes stay on the phone; signing in alone sends nothing.';
  }

  @override
  String get syncGuideOnTitle => 'Turn it on per database';

  @override
  String syncGuideOnBody(String syncThisDatabase, String syncThisDatabaseDesc) {
    return '“$syncThisDatabase” on the same page syncs the database you are using; each database has its own switch. $syncThisDatabaseDesc.';
  }

  @override
  String get syncGuideStatusTitle => 'Read the status line';

  @override
  String syncGuideStatusBody(
    String syncUpToDate,
    String syncOffline,
    String syncNow,
  ) {
    return 'The page says “$syncUpToDate”, “$syncOffline” or how many changes are waiting; the main menu\'s top row shows when it last synced. “$syncNow” does not wait.';
  }

  @override
  String get syncGuideCadenceTitle => 'How often';

  @override
  String syncGuideCadenceBody(String syncAutomatic, String syncNow) {
    return '“$syncAutomatic” is on to begin with: a change goes within a few minutes while the app is open, and when you leave it. Turn it off and nothing moves until you tap “$syncNow”.';
  }

  @override
  String get syncGuideOtherTitle => 'A second phone';

  @override
  String syncGuideOtherBody(String syncThisDatabase) {
    return 'Sign in there with the same account and turn “$syncThisDatabase” on. Pick your database from the list and it arrives as a database of its own; after that, only changes travel.';
  }

  @override
  String get syncGuidePagePair => 'Pair with someone';

  @override
  String get syncGuidePagePairCaption => 'One other person, linked by a code';

  @override
  String get syncGuidePairLead =>
      'Sharing is between you and one other person. Pairing is how the two phones find each other.';

  @override
  String get syncGuidePairOneTitle => 'One person at a time';

  @override
  String syncGuidePairOneBody(String unpair) {
    return 'A pair is two accounts. To pair with someone else, “$unpair” first.';
  }

  @override
  String get syncGuidePairCodeTitle => 'The code';

  @override
  String syncGuidePairCodeBody(
    String pairingSection,
    String sharingSettings,
    String createCode,
    String enterCode,
  ) {
    return '“$pairingSection” in “$sharingSettings”: one of you taps “$createCode”, the other types it under “$enterCode”. A code works once, for ten minutes; make a new one if it runs out.';
  }

  @override
  String get syncGuidePairSyncTitle => 'Both of you sync';

  @override
  String syncGuidePairSyncBody(String syncThisDatabase) {
    return 'Each phone needs “$syncThisDatabase” on before it can share or receive: what you share travels with sync.';
  }

  @override
  String get syncGuidePairEmptyTitle => 'Pairing shares nothing';

  @override
  String get syncGuidePairEmptyBody =>
      'A new pair starts empty: the other person sees your name and picture, and nothing else until you share it.';

  @override
  String get syncGuidePageOffline => 'No signal, and two phones at once';

  @override
  String get syncGuidePageOfflineCaption =>
      'Writing offline, and one note changed twice';

  @override
  String get syncGuideOfflineLead =>
      'Nothing waits for the network. What you write is saved on the phone first.';

  @override
  String get syncGuideOfflineNormalTitle => 'Offline is normal';

  @override
  String syncGuideOfflineNormalBody(String syncOffline) {
    return 'Every change is saved on the phone and sent once a connection is back. Meanwhile the page says “$syncOffline”.';
  }

  @override
  String get syncGuideOfflineConflictTitle => 'Two edits of one note';

  @override
  String get syncGuideOfflineConflictBody =>
      'If the same note changes on two phones, the later edit stays in the note and the other is filed beside it as a copy, so no text is lost. Delete whichever you do not need.';

  @override
  String get syncGuideOfflineCloseTitle => 'Closing the app';

  @override
  String get syncGuideOfflineCloseBody =>
      'ANTA sends what is waiting when you leave it. Whatever is still waiting goes the next time the app syncs.';

  @override
  String get syncGuidePageEvent => 'Share one event';

  @override
  String get syncGuidePageEventCaption => 'One switch in the event\'s editor';

  @override
  String get syncGuideEventLead => 'One switch on the event itself.';

  @override
  String get syncGuideEventSwitchTitle => 'Where the switch is';

  @override
  String syncGuideEventSwitchBody(String shareWith) {
    return 'In the event\'s editor: “$shareWith”. It shows once you are paired.';
  }

  @override
  String get syncGuideEventTheirsTitle => 'What they can do';

  @override
  String get syncGuideEventTheirsBody =>
      'See it, open it, copy it and add alerts of their own. They never change it.';

  @override
  String get syncGuideEventFollowTitle => 'It follows your changes';

  @override
  String get syncGuideEventFollowBody =>
      'Move or rename it and what they see follows. Delete it and it leaves their phone.';

  @override
  String get syncGuideEventCopyTitle => 'Their copy is theirs';

  @override
  String syncGuideEventCopyBody(String copy) {
    return '“$copy” gives them an event of their own. Your later changes do not reach that copy, and it stays when you stop sharing.';
  }

  @override
  String get syncGuidePageCategory => 'Share a whole category';

  @override
  String get syncGuidePageCategoryCaption =>
      'Every event in it, the new ones too';

  @override
  String get syncGuideCategoryLead =>
      'Everything in the category, now and later.';

  @override
  String get syncGuideCategoryWhereTitle => 'Where the switch is';

  @override
  String syncGuideCategoryWhereBody(
    String shareWith,
    String calendarCategories,
    String sharingPage,
    String categories,
  ) {
    return '“$shareWith” in a category\'s editor, or in its ⋮ menu on the “$calendarCategories” page. “$sharingPage” › “$categories” ticks several at once.';
  }

  @override
  String get syncGuideCategoryAllTitle => 'Everything in it';

  @override
  String get syncGuideCategoryAllBody =>
      'Every event of the category is shared, and each one you add to it later.';

  @override
  String get syncGuideCategoryOutTitle => 'One event out';

  @override
  String syncGuideCategoryOutBody(String through) {
    return 'An event in a shared category has no switch of its own: it reads “$through”. Move it to another category and its own switch decides again.';
  }

  @override
  String get syncGuideCategoryTheirsTitle => 'On their side';

  @override
  String syncGuideCategoryTheirsBody(String calendarCategories) {
    return 'It appears on their “$calendarCategories” page under your name. They choose whether it shows on their calendar.';
  }

  @override
  String get syncGuidePageFolder => 'Share a folder and its notes';

  @override
  String get syncGuidePageFolderCaption =>
      'Everything inside, read-only for them';

  @override
  String get syncGuideFolderLead => 'A folder shares everything inside it.';

  @override
  String get syncGuideFolderWhereTitle => 'Where the switch is';

  @override
  String syncGuideFolderWhereBody(
    String shareWith,
    String addFolder,
    String sharingPage,
    String folders,
  ) {
    return '“$shareWith” in a folder\'s ⋮ menu, or “$addFolder” under “$sharingPage” › “$folders”.';
  }

  @override
  String get syncGuideFolderInsideTitle => 'What goes with it';

  @override
  String get syncGuideFolderInsideBody =>
      'Its notes, the folders inside it and whatever you move in later. A note you move out is yours alone again.';

  @override
  String get syncGuideFolderReadOnlyTitle => 'Read only for them';

  @override
  String syncGuideFolderReadOnlyBody(String copy) {
    return 'They read its notes and can keep one with “$copy”. They cannot write in your folder.';
  }

  @override
  String get syncGuideFolderNoteTitle => 'A single note';

  @override
  String get syncGuideFolderNoteBody =>
      'A note is shared by the folder it is in. To share one, put it in a shared folder.';

  @override
  String get syncGuidePageLook => 'How shared things look';

  @override
  String get syncGuidePageLookCaption => 'Telling their things from yours';

  @override
  String get syncGuideLookLead =>
      'What your partner shares sits among your own. You choose how it is told apart.';

  @override
  String get syncGuideLookEventsTitle => 'Three looks for events';

  @override
  String syncGuideLookEventsBody(
    String eventLook,
    String sharingPage,
    String outlined,
    String avatar,
    String plain,
  ) {
    return '“$eventLook” on “$sharingPage”: “$outlined”, “$avatar” or “$plain”.';
  }

  @override
  String get syncGuideLookNotesTitle => 'Notes too';

  @override
  String syncGuideLookNotesBody(String noteLook, String avatar, String plain) {
    return '“$noteLook” on the same page: “$avatar” or “$plain”.';
  }

  @override
  String get syncGuideLookMarkBody =>
      'A small sign on your categories, events and folders that your partner can see.';

  @override
  String get syncGuideLookHideTitle => 'Hide what you do not need';

  @override
  String syncGuideLookHideBody(String sharingPage, String categories) {
    return 'On “$sharingPage”, under what they share, “$categories” switches one of theirs off: its events leave your calendar and do not ring. On this phone only; they never see it.';
  }

  @override
  String get syncGuidePageAlerts => 'Alerts on shared things';

  @override
  String get syncGuidePageAlertsCaption => 'What rings on your phone';

  @override
  String get syncGuideAlertsLead =>
      'Their alerts never ring on your phone. Yours ring when you say.';

  @override
  String get syncGuideAlertsChoicesTitle => 'Three choices';

  @override
  String syncGuideAlertsChoicesBody(
    String shareAlerts,
    String sharingPage,
    String off,
    String own,
    String category,
  ) {
    return '“$shareAlerts” on “$sharingPage”: “$off” silences them all, “$own” rings only alerts you add, “$category” lets shared events follow your category alerts too.';
  }

  @override
  String get syncGuideAlertsOwnTitle => 'Add your own';

  @override
  String get syncGuideAlertsOwnBody =>
      'Open a shared event and add an alert from its sheet. It is yours alone: it never rings on their phone.';

  @override
  String get syncGuideAlertsFollowTitle => 'It follows their changes';

  @override
  String get syncGuideAlertsFollowFreshBody =>
      'An alert of yours follows your partner\'s changes to the event, even while ANTA is closed.';

  @override
  String get syncGuideAlertsFollowLastReceivedBody =>
      'An alert of yours follows what this phone last received.';

  @override
  String get syncGuideAlertsFromTitle => 'Who it is from';

  @override
  String get syncGuideAlertsFromBody =>
      'The alert names your partner. You can snooze it, not skip it.';

  @override
  String get syncGuidePageStop => 'Stop sharing';

  @override
  String get syncGuidePageStopCaption => 'One thing, everything, or the pair';

  @override
  String get syncGuideStopLead =>
      'Every way out, from one thing to everything.';

  @override
  String get syncGuideStopOneTitle => 'One thing';

  @override
  String get syncGuideStopOneBody => 'Switch it off where you switched it on.';

  @override
  String get syncGuideStopAllTitle => 'All of it';

  @override
  String syncGuideStopAllBody(String stopAll, String sharingPage) {
    return '“$stopAll” on “$sharingPage” takes everything back and keeps you paired.';
  }

  @override
  String syncGuideStopUnpairBody(String sharingPage) {
    return 'On “$sharingPage”, it ends sharing both ways: each phone drops what the other shared. Your own things stay yours.';
  }

  @override
  String get syncGuideStopWhenTitle => 'When it takes effect';

  @override
  String get syncGuideStopWhenBody =>
      'Your phone sends the change when it next syncs, and it leaves your partner\'s phone when theirs does. Offline, the change waits like any other.';

  @override
  String get syncGuideStopSyncTitle => 'Stop syncing, or leave';

  @override
  String syncGuideStopSyncBody(
    String syncStop,
    String deleteCloud,
    String deleteAccount,
    String sharingSettings,
  ) {
    return '“$syncStop” keeps your own things on this phone; what your partner shares leaves it. Your partner keeps what you share as it is now, so stop sharing first. “$deleteCloud” and “$deleteAccount” on “$sharingSettings” say what they remove.';
  }

  @override
  String get syncGuidePagePrivate => 'What stays private';

  @override
  String get syncGuidePagePrivateCaption =>
      'What is never shared, and where it is kept';

  @override
  String get syncGuidePrivateLead =>
      'Only what you switch on is shared. The rest never leaves your account.';

  @override
  String get syncGuidePrivateNeverTitle => 'Never shared';

  @override
  String get syncGuidePrivateNeverBody =>
      'Your counters, alerts, attendance marks, templates and settings, and every category, event and folder you did not switch on.';

  @override
  String get syncGuidePrivateReadOnlyTitle => 'They cannot change anything';

  @override
  String get syncGuidePrivateReadOnlyBody =>
      'Sharing is read-only both ways, so a list cannot be ticked off by both of you.';

  @override
  String get syncGuidePrivateBackupsTitle => 'Not in your backups';

  @override
  String get syncGuidePrivateBackupsBody =>
      'Your backups and calendar exports leave out what your partner shares, and a notes export that includes something of theirs is refused. Reports, goals and attendance count only your own events.';

  @override
  String syncGuidePrivateDataBody(String dataNotice, String sharingSettings) {
    return 'A database you sync keeps a copy in Google\'s cloud. It is encrypted there, but not end-to-end: the people who run ANTA\'s cloud service can read it. “$dataNotice” on “$sharingSettings” says where it is kept and how to remove it.';
  }

  @override
  String get syncGuideDemoPartner => 'Sam';

  @override
  String get syncGuideDemoYou => 'you';

  @override
  String get syncGuidePhoneYours => 'Your phone';

  @override
  String syncGuidePhoneTheirs(String name) {
    return '$name\'s phone';
  }

  @override
  String get syncGuidePhoneThis => 'This phone';

  @override
  String get syncGuidePhoneOther => 'Your other phone';

  @override
  String syncGuidePhoneChanged(String phone) {
    return '$phone, changed';
  }

  @override
  String syncGuidePhoneSyncing(String phone) {
    return '$phone, syncing';
  }

  @override
  String syncGuidePhoneBar(String phone, String area) {
    return '$phone · $area';
  }

  @override
  String get syncGuideEmptyFromYou => 'Nothing from you yet';

  @override
  String get syncGuideTryEvent => 'Try it: share an event';

  @override
  String syncGuideCoachEventShare(String shareWith) {
    return 'Turn on “$shareWith”.';
  }

  @override
  String syncGuideCoachEventLook(String name) {
    return 'Open $name\'s phone.';
  }

  @override
  String get syncGuideCoachEventOpen =>
      'An outlined picture means it\'s from you. Tap the event there.';

  @override
  String syncGuideCoachEventUnshare(String shareWith) {
    return 'Come back to your phone and turn “$shareWith” off.';
  }

  @override
  String syncGuideReportEventCopy(String name) {
    return 'The copy is $name\'s own event. Yours is still yours.';
  }

  @override
  String syncGuideSharedEventCaption(String name) {
    return '$name can\'t change it. Only you can.';
  }

  @override
  String get syncGuideTryCategory => 'Try it: share a category';

  @override
  String syncGuideCoachCategoryShare(String category, String shareWith) {
    return 'Open ⋮ on $category and choose “$shareWith”.';
  }

  @override
  String syncGuideCoachCategoryAdd(String add) {
    return 'An outlined picture means it\'s from you. Come back to your phone and tap “$add”.';
  }

  @override
  String syncGuideCoachCategoryFollow(String name) {
    return 'Open $name\'s phone again.';
  }

  @override
  String syncGuideAddEventTo(String category) {
    return 'Add an event to $category';
  }

  @override
  String get syncGuideTryFolder => 'Try it: share a folder';

  @override
  String syncGuideCoachFolderShare(String folder, String shareWith) {
    return 'Open ⋮ on $folder and choose “$shareWith”.';
  }

  @override
  String syncGuideCoachFolderOpen(String folder) {
    return 'Tap $folder there.';
  }

  @override
  String syncGuideCoachFolderCopy(String copy) {
    return 'Tap a note there and choose “$copy”.';
  }

  @override
  String get syncGuideDemoFolderTrips => 'Trips';

  @override
  String get syncGuideDemoFolderRecipes => 'Recipes';

  @override
  String get syncGuideDemoFolderIdeas => 'Ideas';

  @override
  String get syncGuideDemoNoteLisbon => 'Lisbon in May';

  @override
  String get syncGuideDemoNotePacking => 'Packing list';

  @override
  String get syncGuideDemoNotePancakes => 'Pancakes';

  @override
  String syncGuideSharedNoteCaption(String name) {
    return '$name can\'t change it. Only you can.';
  }

  @override
  String syncGuideReportFolderCopy(String name, String folder) {
    return 'The copy is in $name\'s “$folder”. Yours is unchanged.';
  }

  @override
  String get syncGuideTryStop => 'Try it: take it back';

  @override
  String syncGuideCoachStopOne(String event) {
    return 'Tap ✕ on $event.';
  }

  @override
  String syncGuideCoachStopAll(String stopAll) {
    return 'Come back to your phone and tap “$stopAll”.';
  }

  @override
  String syncGuideCoachStopUnpair(String unpair) {
    return 'Now tap “$unpair”.';
  }

  @override
  String syncGuideReportStopUnpair(String name) {
    return 'Not paired any more. What $name shared is gone from your phone too; your own things stay yours.';
  }

  @override
  String get syncGuideTryStopNotShared => 'No longer shared';

  @override
  String get syncGuideTryStopFromYou =>
      'An outlined picture marks an event from you.';

  @override
  String syncGuideTryStopCategoryPicker(String categories) {
    return 'In the app, you untick a category under “$categories”.';
  }

  @override
  String syncGuideCoachChooseNext(String choice) {
    return 'Now choose “$choice”.';
  }

  @override
  String get syncGuideTryLook => 'Try it: choose the look';

  @override
  String syncGuideCoachLookAvatar(String setting, String look) {
    return 'Set “$setting” to “$look”.';
  }

  @override
  String syncGuideCoachLookMark(String mark) {
    return 'Turn on “$mark”.';
  }

  @override
  String get syncGuideTryAlerts => 'Try it: choose what rings';

  @override
  String syncGuideCoachAlertsOff(String alerts, String off) {
    return 'Tap “$alerts” and choose “$off”.';
  }

  @override
  String get syncGuideDemoCategoryTravel => 'Travel';

  @override
  String get syncGuideRingsNothing => 'Nothing rings.';

  @override
  String get syncGuideRingsOwn => 'Your alert rings.';

  @override
  String syncGuideRingsBoth(String category) {
    return 'Your alert and $category\'s alarm ring.';
  }

  @override
  String syncGuideTryAlertsFlightCaption(
    String from,
    String own,
    String category,
    String alarm,
  ) {
    return '$from · Your alert: $own · $category\'s alarm: $alarm';
  }

  @override
  String get syncGuideEmptyNotes => 'No notes yet';

  @override
  String get syncGuideTrySync => 'Try it: watch it sync';

  @override
  String syncGuideCoachSyncOn(String sync) {
    return 'Tap “$sync”.';
  }

  @override
  String syncGuideCoachSyncWrite(String newNote) {
    return 'Add a note with “$newNote”.';
  }

  @override
  String get syncGuideCoachSyncLook => 'Open your other phone.';

  @override
  String get syncGuideCoachSyncEdit =>
      'Tick its first line there, then come back.';

  @override
  String get syncGuideReportSyncNow =>
      'Nothing to send: both phones already match.';

  @override
  String get syncGuideDemoNoteGroceries => 'Groceries';

  @override
  String get syncGuideDemoTaskMilk => 'Milk';

  @override
  String syncGuideCoachSyncWriteStatus(String upToDate, String newNote) {
    return 'When the status says “$upToDate”, tap “$newNote”.';
  }

  @override
  String get syncGuideTryOffline => 'Try it: write without a signal';

  @override
  String get syncGuideAirplaneMode => 'Airplane mode';

  @override
  String get syncGuideCoachOfflineOff =>
      'Turn on airplane mode: tap the plane in the bar.';

  @override
  String get syncGuideCoachOfflineOn =>
      'Come back and tap the plane to end airplane mode.';

  @override
  String get syncGuideTryConflict => 'Try it: the same note on both phones';

  @override
  String get syncGuideAddLine => 'Add a line';

  @override
  String get syncGuideCoachConflictHere => 'Add a line on this phone.';

  @override
  String get syncGuideCoachConflictThere =>
      'Open your other phone and add a line there.';

  @override
  String get syncGuideCoachConflictOnline =>
      'Turn airplane mode off: tap the plane on both phones.';

  @override
  String get syncGuideReportConflict =>
      'No text was lost: your other phone’s later line is in the note, this phone’s in the copy beside it. Delete whichever you do not need.';

  @override
  String get syncGuideDemoLinePassport => 'Passport';

  @override
  String get syncGuideDemoLineSunscreen => 'Sunscreen';

  @override
  String get syncGuideDemoLineUmbrella => 'Umbrella';

  @override
  String get syncGuideReportConflictHere =>
      'No text was lost: this phone’s later line is in the note, your other phone’s in the copy beside it. Delete whichever you do not need.';

  @override
  String get syncGuideTryPair => 'Try it: a code, typed once';

  @override
  String syncGuideReportPairSharing(String page) {
    return 'In the app, this opens “$page”.';
  }

  @override
  String syncGuideCoachPairInvite(String create) {
    return 'Tap “$create”.';
  }

  @override
  String syncGuideCoachPairRedeem(String connect) {
    return 'Enter the code there and tap “$connect”.';
  }

  @override
  String get syncGuideCoachPairBack => 'Come back to your phone.';

  @override
  String get syncGuidePairFill => 'Fill in the code';

  @override
  String syncGuideReportPairCopy(String name) {
    return 'On your own phone, this copies the code so you can send it to $name.';
  }

  @override
  String get syncGuideHowPairingWorks => 'How pairing works';

  @override
  String get syncGuideSetupTitle => 'Your setup';

  @override
  String syncGuideSetupAccountDone(String name) {
    return 'Signed in as $name';
  }

  @override
  String get syncGuideSetupAccountDoneUnnamed => 'Signed in';

  @override
  String get syncGuideSetupAccountTodo => 'Sign in';

  @override
  String get syncGuideSetupAccountFirst => 'Sign in first';

  @override
  String get syncGuideSetupSyncDone => 'This database syncs';

  @override
  String syncGuideSetupSyncTodo(String label) {
    return 'Turn on “$label”';
  }

  @override
  String get syncGuideSetupSyncFirst => 'Turn on sync first';

  @override
  String syncGuideSetupPairDone(String name) {
    return 'Paired with $name';
  }

  @override
  String get syncGuideSetupPairTodo => 'Pair with someone';

  @override
  String get syncGuideSetupPairFirst => 'Pair first';

  @override
  String syncGuideSetupShareDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You share $count things',
      one: 'You share 1 thing',
    );
    return '$_temp0';
  }

  @override
  String get syncGuideSetupShareTodo => 'Share something';

  @override
  String get syncGuideSetupOpensSharing => 'Opens Sharing';

  @override
  String get syncGuideHowSyncWorks => 'How sync and sharing work';

  @override
  String get syncGuideSetupSyncPausedFirst => 'Sync is paused';

  @override
  String get moneyNoTarget => 'no target';

  @override
  String get notesGuideSeedMarkdown =>
      'Leg day\nSquat 5×5\nBench 3×8\nFelt strong today';

  @override
  String get notesGuideSeedLists => '- Legs\n- Squat\n- Lunges\n- Back';

  @override
  String get notesGuideSeedOwn =>
      'Deadlift 140 kg\nNext week: squat\nSame warm-up as last time';

  @override
  String get notesGuideSeedMoney => '\$= 500 budget\n\$- 40 gym\n';

  @override
  String notesGuideCoachMarkdownHeading(String headers) {
    return 'Tap “Leg day”, then “$headers” on the bar, and pick a level: a # in front makes it a heading.';
  }

  @override
  String notesGuideCoachMarkdownBold(String bold) {
    return 'Tap “$bold” and type a word: two stars on each side make it bold.';
  }

  @override
  String notesGuideCoachMarkdownList(String bulletList) {
    return 'Tap another line, then “$bulletList”: a dash and a space in front make it a bullet.';
  }

  @override
  String notesGuideCoachMarkdownTask(String checkbox) {
    return 'Tap one more line, then “$checkbox” — and tap the box to tick it.';
  }

  @override
  String get notesGuideCoachListsEnter =>
      'Tap after “Back” and press Enter: the next bullet is ready.';

  @override
  String notesGuideCoachListsNest(String indentLine) {
    return 'Tap “Squat”, then swipe it right or tap “$indentLine” on the bar: it nests under Legs.';
  }

  @override
  String notesGuideCoachListsOutdent(String outdentLine) {
    return 'Swipe it left, or tap “$outdentLine”: it comes back out.';
  }

  @override
  String get notesGuideCoachListsEnd =>
      'Press Enter on an empty bullet: the list ends in a plain line.';

  @override
  String get notesGuideCoachOwnTag =>
      'Add #pr at the end of the first line: a word after # is a tag.';

  @override
  String notesGuideCoachOwnGhost(String shortcutGhostText) {
    return 'Tap after “squat”, then “$shortcutGhostText” on the bar: a blank to fill in later.';
  }

  @override
  String notesGuideCoachOwnColour(String shortcutColorText) {
    return 'Tap another line, then “$shortcutColorText”, and type “heavy”: the word turns red.';
  }

  @override
  String get notesGuideCoachOwnWiki =>
      'On a line of its own, write [[Leg day]]: double brackets link to the note of that name.';

  @override
  String notesGuideCoachMoneySpend(String shortcutMoneySubtract) {
    return 'Tap the empty line, then “$shortcutMoneySubtract”, and type 25 shoes: another spend.';
  }

  @override
  String notesGuideCoachMoneyAdd(String shortcutMoneyAdd) {
    return 'Press Enter, then “$shortcutMoneyAdd”, and type 25 refund: money coming in.';
  }

  @override
  String notesGuideCoachMoneyTotal(String shortcutMoneyTotal) {
    return 'Press Enter and tap “$shortcutMoneyTotal”: what is left, as a chip.';
  }

  @override
  String get notesGuideReportTag =>
      'In a note, tapping a tag lists every note that carries it.';

  @override
  String get notesGuideReportWiki =>
      'In a note, tapping the link opens that note.';

  @override
  String get notesGuideReportLink =>
      'In a note, tapping a web link opens it in your browser.';

  @override
  String get notesGuideReportMoney =>
      'In a note, tapping a total shows every line that went into it.';

  @override
  String notesGuideReportEmptyButton(String markdownStart) {
    return 'Your button has nothing to write yet: fill in “$markdownStart” first.';
  }

  @override
  String get notesGuidePageShortcuts => 'Your own shortcuts';

  @override
  String get notesGuidePageShortcutsCaption =>
      'Buttons that write your lines: a set, a date, a count';

  @override
  String get notesGuideShortcutsLead =>
      'A shortcut is a button on the bar that writes for you. ANTA ships a set of them; the ones you make turn the lines you repeat into one tap.';

  @override
  String get notesGuideSeedShortcuts => 'Leg day\n';

  @override
  String get notesGuideShortcutSetLabel => 'Set';

  @override
  String notesGuideShortcutSetText(String count, String open, String close) {
    return '- [ ] Set $count: $open${open}weight$close$close kg × $open${open}reps$close$close';
  }

  @override
  String get notesGuideShortcutTodayLabel => 'Today';

  @override
  String get notesGuideShortcutMineLabel => 'Your button';

  @override
  String notesGuideCoachShortcutsLine(String set) {
    return 'Tap the empty line, then “$set” on the bar: one tap writes a whole line, blanks included.';
  }

  @override
  String notesGuideCoachShortcutsCount(String set) {
    return 'Tap “$set” again: the number counts up by itself.';
  }

  @override
  String notesGuideCoachShortcutsDate(String today) {
    return 'Tap “$today”: today\'s date, written as a heading.';
  }

  @override
  String notesGuideCoachShortcutsWrite(String markdownStart) {
    return 'Now yours: in “$markdownStart”, above the note, type a line you write often.';
  }

  @override
  String notesGuideCoachShortcutsPress(String mine) {
    return 'Tap the star on the bar, “$mine”: it writes your line, every time.';
  }

  @override
  String get notesGuideShortcutsMakeTitle => 'Make one';

  @override
  String notesGuideShortcutsMakeBody(
    String settingsRowEditor,
    String newShortcut,
    String save,
  ) {
    return 'In Settings, open “$settingsRowEditor” and tap + at the bottom of the page: “$newShortcut” opens. Pick an icon, give the button a name, say what it writes, and tap “$save”. It joins the end of the bar.';
  }

  @override
  String get notesGuideShortcutsTextTitle => 'What it writes';

  @override
  String notesGuideShortcutsTextBody(String markdownStart, String markdownEnd) {
    return '“$markdownStart” is written in front of the cursor, or of the text you selected; “$markdownEnd” behind it. For a whole line — a set, a meal, a heading — put all of it in “$markdownStart” and leave “$markdownEnd” empty.';
  }

  @override
  String get notesGuideShortcutsKindsTitle => 'Three kinds';

  @override
  String notesGuideShortcutsKindsBody(
    String insertType,
    String wrapSelectedText,
    String insertCurrentDate,
    String insertCounter,
    String beforeDate,
    String afterDate,
  ) {
    return '“$insertType” decides what goes between the two: “$wrapSelectedText” keeps your selection there, “$insertCurrentDate” writes the date in the format you choose — the two fields are then called “$beforeDate” and “$afterDate” — and “$insertCounter” the next value of a counter.';
  }

  @override
  String get notesGuideShortcutsPreviewTitle => 'See it before you save';

  @override
  String notesGuideShortcutsPreviewBody(String preview) {
    return '“$preview”, at the bottom of that page, shows what the button will write, drawn the way a note draws it.';
  }

  @override
  String get notesGuideShortcutsBlanksTitle => 'Leave blanks';

  @override
  String notesGuideShortcutsBlanksBody(String open, String close) {
    return 'Double braces leave a blank in the line: Squat $open${open}weight$close$close kg writes a dimmed “weight” to tap and type over. One button, a new number every time.';
  }

  @override
  String get notesGuideShortcutsRepeatTitle => 'Several at once';

  @override
  String notesGuideShortcutsRepeatBody(
    String advancedOptions,
    String repeatSettings,
    String incrementDateOnRepeat,
  ) {
    return 'Switch on “$advancedOptions”: “$repeatSettings” writes the text several times in one tap — three sets, seven days. With “$incrementDateOnRepeat”, a date moves on with every copy, so one tap writes the week.';
  }

  @override
  String get notesGuideShortcutsDateTitle => 'Tomorrow, next week';

  @override
  String notesGuideShortcutsDateBody(
    String dateOffset,
    String advancedOptions,
  ) {
    return '“$dateOffset”, under “$advancedOptions”, shifts the date a button writes: one day for tomorrow\'s plan, seven for next week\'s.';
  }

  @override
  String get notesGuideShortcutsCountersTitle => 'Count as it writes';

  @override
  String notesGuideShortcutsCountersBody(
    String counterBindingsTitle,
    String advancedOptions,
    String open,
    String close,
  ) {
    return '“$counterBindingsTitle”, also under “$advancedOptions”, ties up to two counters to the button. Where the text says ${open}c1$close or ${open}c2$close, the counter\'s next value is written — Set 1, Set 2, Set 3 — one step for every tap.';
  }

  @override
  String get notesGuideShortcutsTidyTitle => 'Keep the bar short';

  @override
  String notesGuideShortcutsTidyBody(String setCategory) {
    return 'In the list of shortcuts, the eye hides a button without deleting it, and a long press drags it to a new place. ⋮ › “$setCategory” groups buttons, and the chips above the list then filter it by group. ⋮ also edits or deletes a button you made; the built-in ones can only be hidden.';
  }

  @override
  String get notesGuideShortcutsBarsTitle => 'Each bar has its own';

  @override
  String notesGuideShortcutsBarsBody(String manageBarProfiles) {
    return 'A shortcut belongs to the bar you made it in. With several bars under “$manageBarProfiles”, choose the bar first, then add the button.';
  }

  @override
  String get notesGuideRecipeShown => 'One tap writes';

  @override
  String notesGuideExRecipeSetSource(String open, String close) {
    return '- [ ] $open${open}weight$close$close kg × $open${open}reps$close$close';
  }

  @override
  String get notesGuideExRecipeSetCaption =>
      'A set to tick off, with two blanks to fill in.';

  @override
  String notesGuideExRecipeLabelSource(String open, String close) {
    return '**Warm-up:** $open${open}minutes$close$close min on the bike';
  }

  @override
  String get notesGuideExRecipeLabelCaption =>
      'A line that always starts the same: the opening in bold, the number left blank.';

  @override
  String get notesGuideMarkdownCodeTitle => 'Code and rules';

  @override
  String notesGuideMarkdownCodeBody(
    String inlineCode,
    String codeBlock,
    String shortcutHorizontalRule,
  ) {
    return 'A backtick (`) on each side keeps a word exactly as typed, in a fixed-width font; three backticks on a line of their own start a block that stays as typed until three more end it. Three dashes on a line of their own draw a rule across the note. The bar has “$inlineCode”, “$codeBlock” and “$shortcutHorizontalRule” for them.';
  }

  @override
  String get notesGuideMoneyBackTitle => 'Looking back';

  @override
  String notesGuideMoneyBackBody(
    String shortcutMoneyDiff,
    String shortcutMoneySpan,
  ) {
    return '\$^ 3 shows how much the last three entries changed the balance; \$~ 2 the change across the last two \$= lines. Both only show a number — the balance stays as it is. On the bar they are “$shortcutMoneyDiff” and “$shortcutMoneySpan”.';
  }

  @override
  String get dataNoticeSection => 'Privacy';

  @override
  String get dataNoticeTitle => 'Where your data is stored';

  @override
  String get dataNoticeDesc =>
      'On this device, and in Google\'s cloud for a database you sync';

  @override
  String get dataNoticeKeywords =>
      'privacy, data, location, server, storage, region, country, encryption, encrypted, google, gdpr';

  @override
  String get dataNoticeLocal =>
      'Your notes, events and counters are stored on this device. They leave it only when you turn on sync for a database.';

  @override
  String get dataNoticeCloudUs =>
      'A database that syncs keeps a copy in Google\'s cloud, on servers in the United States.';

  @override
  String get dataNoticeCloudEu =>
      'A database that syncs keeps a copy in Google\'s cloud, on servers in the European Union.';

  @override
  String get dataNoticeReadable =>
      'The copy is encrypted on its way and where it is stored, but not end-to-end: the people who run ANTA\'s cloud service can read it.';

  @override
  String get dataNoticeAccount =>
      'Signing in keeps your Google name, e-mail address and profile picture with your account. Google\'s sign-in service stores them in the United States.';

  @override
  String get dataNoticePartner =>
      'Once you pair, your partner sees your name and profile picture — and nothing else unless you share it with them.';

  @override
  String get dataNoticeShared =>
      'What you share with your partner — categories, events, and folders with their notes — can be read by their account from your cloud copy, and their phone keeps a read-only copy of it. That copy leaves their phone the next time it syncs after you stop sharing.';

  @override
  String dataNoticeRemove(String deleteCopy, String deleteAccount) {
    return '“$deleteCopy” removes a database\'s copy from the cloud; “$deleteAccount” removes everything your account keeps there. Neither deletes anything on this device.';
  }

  @override
  String get sharePartnerFallback => 'your partner';

  @override
  String shareWithPartner(String name) {
    return 'Share with $name';
  }

  @override
  String sharedWithPartner(String name) {
    return 'Shared with $name';
  }

  @override
  String shareFromPartner(String name) {
    return 'From $name';
  }

  @override
  String sharingWithTitle(String name) {
    return 'Sharing with $name';
  }

  @override
  String get shareYouShare => 'You share';

  @override
  String sharePartnerShares(String name) {
    return '$name shares with you';
  }

  @override
  String get shareRowCategories => 'Categories';

  @override
  String get shareRowEvents => 'Single events';

  @override
  String get shareRowFolders => 'Folders';

  @override
  String get shareFoldersEmpty => 'No folder is shared yet.';

  @override
  String get shareAddFolder => 'Share a folder';

  @override
  String shareFolderNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String shareNowThrough(String inner, String outer) {
    return '$inner is now shared through $outer';
  }

  @override
  String shareFolderAlready(String folder) {
    return '$folder is already shared';
  }

  @override
  String pickShareAlready(String folder) {
    return 'Already shared: $folder';
  }

  @override
  String shareStoppedWithInner(String folder, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'No longer shared: $folder and $count folders inside it',
      one: 'No longer shared: $folder and 1 folder inside it',
    );
    return '$_temp0';
  }

  @override
  String shareSummaryFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String get shareNoteLook => 'Notes shared with you';

  @override
  String get shareNone => 'None';

  @override
  String shareYouShareCaption(String name) {
    return '$name sees these and cannot change them.';
  }

  @override
  String get shareChangeFailed => 'Sharing couldn\'t be changed — try again';

  @override
  String get shareLoadFailed => 'Sharing couldn\'t be loaded';

  @override
  String get shareOpensSyncHint => 'Opens Sync & sharing';

  @override
  String sharePartnerSharesCaption(String name) {
    return 'Read-only. They leave when $name stops sharing.';
  }

  @override
  String get shareSending => 'Sending…';

  @override
  String get shareWaitingToSend => 'Waiting to send';

  @override
  String shareUpdated(String when) {
    return 'Updated $when';
  }

  @override
  String get shareNeedsSync => 'Turn on sync to share';

  @override
  String get shareNeedsSyncReceive => 'Turn on sync to receive';

  @override
  String get shareCheckFailed => 'Could not check';

  @override
  String get shareMaybeStale => 'May be out of date';

  @override
  String shareUpdateApp(String name) {
    return 'Update ANTA to see everything $name shares';
  }

  @override
  String shareNotShown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items could not be shown',
      one: '1 item could not be shown',
    );
    return '$_temp0';
  }

  @override
  String get shareEventOff => 'Only you see this event';

  @override
  String shareEventOn(String name) {
    return '$name sees it, read-only';
  }

  @override
  String shareThroughCategory(String category) {
    return 'On for everything in $category';
  }

  @override
  String shareStaysThroughCategory(String title, String category) {
    return '$title stays shared through $category';
  }

  @override
  String get shareCategoryOff => 'Only you see these events';

  @override
  String shareCategoryOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All $count events, and new ones',
      one: 'Its 1 event, and new ones',
    );
    return '$_temp0';
  }

  @override
  String get shareCategoryNewOnly => 'New events are shared';

  @override
  String get shareCategoriesTitle => 'Share categories';

  @override
  String shareCategoriesCaption(String name) {
    return '$name sees every event in a ticked category, new ones too. Only you can change them.';
  }

  @override
  String shareTheirCategoriesTitle(String name) {
    return 'Categories from $name';
  }

  @override
  String shareTheirCategoriesCaption(String name) {
    return 'Switched-off ones stay off your calendar; $name never sees what you hide.';
  }

  @override
  String get shareShowOnCalendar => 'Show on my calendar';

  @override
  String shareShowCategoryOnCalendar(String category) {
    return 'Show $category on my calendar';
  }

  @override
  String get shareHiddenCategoryAlertsCaption =>
      'Hidden from your calendar, so these never ring';

  @override
  String shareJoinsYours(String category) {
    return 'joins your $category';
  }

  @override
  String shareStarted(String what, String name) {
    return 'Sharing $what with $name';
  }

  @override
  String shareStopped(String what) {
    return 'No longer shared: $what';
  }

  @override
  String shareStoppedSomeStay(String what, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'No longer shared: $what. $count events stay shared on their own.',
      one: 'No longer shared: $what. 1 event stays shared on its own.',
    );
    return '$_temp0';
  }

  @override
  String shareDeleteImpactStops(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name stops seeing its $count events',
      one: '$name stops seeing its 1 event',
    );
    return '$_temp0';
  }

  @override
  String shareDeleteImpactStays(String category) {
    return 'They stay shared through $category';
  }

  @override
  String shareDeleteImpactStarts(String name, int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name will see its $count events through $category',
      one: '$name will see its 1 event through $category',
    );
    return '$_temp0';
  }

  @override
  String get shareStopAll => 'Stop sharing everything';

  @override
  String get shareStopAllDesc => 'You stay paired';

  @override
  String shareStopAllConfirmTitle(String name) {
    return 'Stop sharing everything with $name?';
  }

  @override
  String shareStopAllConfirm(String name) {
    return 'Your categories, events and folders leave their phone. What $name shares with you stays.';
  }

  @override
  String get shareUnpairDesc => 'Ends sharing both ways';

  @override
  String get pairingRepairHint =>
      'If you pair again, you choose again what to share.';

  @override
  String syncStopSharingLine(String name) {
    return '$name keeps what you share as it is now, without later changes. To take it back, stop sharing first.';
  }

  @override
  String get shareNothingYet => 'Nothing is shared yet';

  @override
  String shareSummaryCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String shareSummaryEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events',
      one: '1 event',
    );
    return '$_temp0';
  }

  @override
  String get shareSectionLabel => 'Sharing';

  @override
  String get categoryCaptionShared => 'Shared';

  @override
  String get shareStopSharingTooltip => 'Stop sharing';

  @override
  String get shareEventsEmpty => 'Share an event from its editor.';

  @override
  String get shareLookSection => 'How shared things look';

  @override
  String get shareEventLook => 'Events shared with you';

  @override
  String get shareLookOutlined => 'Outlined';

  @override
  String get shareLookAvatar => 'Avatar';

  @override
  String get shareLookPlain => 'Like mine';

  @override
  String get shareMarkMine => 'Mark what you share';

  @override
  String get shareMarkMineDesc =>
      'A sign on your shared categories, events and folders';

  @override
  String get shareAlertsSection => 'Alerts';

  @override
  String get shareAlerts => 'Alerts for shared events';

  @override
  String get shareAlertsOff => 'Off';

  @override
  String get shareAlertsOffDesc => 'Nothing shared with you rings';

  @override
  String get shareAlertsOwn => 'Only alerts I add';

  @override
  String get shareAlertsOwnDesc => 'On one event, from its sheet';

  @override
  String get shareAlertsCategory => 'Category alerts too';

  @override
  String get shareAlertsCategoryDesc =>
      'Shared events follow your category alerts, alarms included';

  @override
  String get shareAlertsOffCaption => 'Alerts for shared events are off';

  @override
  String get shareCategoryAlertsOffCaption =>
      'Category alerts are off for shared events';

  @override
  String shareAlertNoticeTitle(String title, String name) {
    return '$title · From $name';
  }

  @override
  String get sharedEventYours => 'Yours';

  @override
  String get sharedEventCopy => 'Copy to my calendar';

  @override
  String sharedEventCopied(String name) {
    return 'Copied. Later changes by $name do not reach your copy.';
  }

  @override
  String sharedNoteLine(String name) {
    return 'From $name · Read only';
  }

  @override
  String get sharedNoteCopy => 'Copy to my notes';

  @override
  String sharedNoteReadOnly(String name) {
    return 'Read only. Only $name can change this note.';
  }

  @override
  String sharedNoteCopied(String name) {
    return 'Copied. Later changes by $name do not reach your copy.';
  }

  @override
  String get sharedNoteCopyFolderGone =>
      'That folder is gone. Nothing was copied.';

  @override
  String shareGoneNote(String name) {
    return '$name no longer shares this note';
  }

  @override
  String get sharedNoteTaskDone => 'Task, done';

  @override
  String sharedNoteTaskDoneNamed(String task) {
    return 'Task, done: $task';
  }

  @override
  String get sharedNoteTaskOpen => 'Task, not done';

  @override
  String sharedNoteTaskOpenNamed(String task) {
    return 'Task, not done: $task';
  }

  @override
  String sharedEventCaption(String name) {
    return 'Only $name can change this event. Your alerts follow what this phone last received.';
  }

  @override
  String sharedEventCaptionMac(String name) {
    return 'Only $name can change this event. Your alerts follow what this Mac last received.';
  }

  @override
  String sharedEventCaptionFresh(String name) {
    return 'Only $name can change this event. Your alerts follow its changes, even while ANTA is closed.';
  }

  @override
  String shareNewFromPartner(String name, String what) {
    return '$name shares $what with you';
  }

  @override
  String shareNewManyFromPartner(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name shares $count categories with you',
      one: '$name shares 1 category with you',
    );
    return '$_temp0';
  }

  @override
  String get shareView => 'View';

  @override
  String shareGoneEvent(String name) {
    return '$name no longer shares this event';
  }

  @override
  String shareGoneWithAlert(String name, String what) {
    return '$name no longer shares $what. Your alert is off.';
  }

  @override
  String shareGoneWithAlerts(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$name no longer shares $count events. Your alerts for them are off.',
      one: '$name no longer shares 1 event. Your alert for it is off.',
    );
    return '$_temp0';
  }

  @override
  String shareHiddenAlertsOff(String category) {
    return '$category is hidden. Your alerts on it are off until you show it again.';
  }

  @override
  String shareAlertsTurnOffLine(String name) {
    return 'Your alerts on what $name shares turn off.';
  }

  @override
  String syncStopReceivedLine(String name) {
    return 'What $name shares with you leaves this phone.';
  }

  @override
  String syncStopReceivedLineMac(String name) {
    return 'What $name shares with you leaves this Mac.';
  }

  @override
  String shareMarkMineLabel(String name) {
    return 'Shared with $name';
  }

  @override
  String shareMarkPartnerLabel(String name) {
    return 'From $name';
  }

  @override
  String get reportDetailShow => 'Show';

  @override
  String get reportDetailBy => 'By';

  @override
  String get reportDetailMeasureAttendance => 'Attendance';

  @override
  String get reportDetailMeasureMoney => 'Money';

  @override
  String get reportDetailUnitDay => 'Day';

  @override
  String get reportDetailUnitWeek => 'Week';

  @override
  String get reportDetailUnitMonth => 'Month';

  @override
  String get reportDetailDays => 'Days';

  @override
  String get reportDetailWeeks => 'Weeks';

  @override
  String get reportDetailMonths => 'Months';

  @override
  String get reportDetailTotal => 'Total';

  @override
  String get reportDetailAverage => 'Average';

  @override
  String reportDetailPerDay(String value) {
    return '$value a day';
  }

  @override
  String reportDetailPerWeek(String value) {
    return '$value a week';
  }

  @override
  String reportDetailPerMonth(String value) {
    return '$value a month';
  }

  @override
  String reportDetailMissed(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString missed',
      one: '1 missed',
    );
    return '$_temp0';
  }

  @override
  String reportDetailAttended(String part) {
    return '$part attended';
  }

  @override
  String reportDetailTasksTotal(String done, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString tasks',
      one: '1 task',
    );
    return '$done of $_temp0';
  }

  @override
  String reportDetailSpent(String amount) {
    return '$amount spent';
  }

  @override
  String reportDetailReceived(String amount) {
    return '$amount received';
  }

  @override
  String get reportDetailNothing => 'Nothing';

  @override
  String get reportDetailNotTracked => 'Not tracked';

  @override
  String reportDetailEmpty(String subject) {
    return '$subject has nothing in this period.';
  }

  @override
  String reportDetailPeriodSpoken(String period, String facts) {
    return '$period: $facts';
  }

  @override
  String get reportDetailGoal => 'Goal';

  @override
  String get reportDetailYearTally => 'This year';

  @override
  String get reportDetailGapLastLabel => 'Last time';

  @override
  String reportDetailGapLast(String date, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days ago',
      one: '1 day ago',
      zero: 'today',
    );
    return '$date · $_temp0';
  }

  @override
  String get reportDetailGapOverYear => 'over a year ago';

  @override
  String get reportDetailGapLongestLabel => 'Longest gap';

  @override
  String reportDetailGapLongest(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get reportDetailByWeekday => 'By weekday';

  @override
  String get reportDetailByHour => 'By hour';

  @override
  String get reportDetailUnderOnePercent => '< 1 %';

  @override
  String get reportDetailYear => 'Year';

  @override
  String reportDetailEventsAhead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events ahead',
      one: '1 event ahead',
    );
    return '$_temp0';
  }

  @override
  String get reportDetailEmptyNameless => 'Nothing in this period.';

  @override
  String get linkedViewsTitle => 'Linked views';

  @override
  String get linkedViewsDescription =>
      'Shared filters or period for calendar pages';

  @override
  String get linkedViewsSection => 'Links';

  @override
  String get linkedViewsIntro =>
      'Linked pages share their filters, their period or both. A change on either page shows on the other.';

  @override
  String linkPair(String first, String second) {
    return '$first and $second';
  }

  @override
  String get linkPartFilters => 'Filters';

  @override
  String get linkPartPeriod => 'Period';

  @override
  String get linkPartsBoth => 'Filters · Period';

  @override
  String get linkPartFiltersInline => 'filters';

  @override
  String get linkPartPeriodInline => 'period';

  @override
  String get linkPartsBothInline => 'filters and period';

  @override
  String get linkedViewsAdd => 'Add link';

  @override
  String get linkedViewsAllLinked => 'Every pair of pages is linked.';

  @override
  String get linkSheetNew => 'New link';

  @override
  String get linkSheetEdit => 'Edit link';

  @override
  String get linkSheetPages => 'Pages';

  @override
  String get linkSheetPickTwo => 'Pick two pages.';

  @override
  String get linkSheetPickOne => 'Pick one more page.';

  @override
  String get linkSheetPickPart => 'Tick Filters or Period.';

  @override
  String linkSheetAlreadyLinked(String page, String pages) {
    return 'Linked with $page already: $pages.';
  }

  @override
  String linkSheetLinkedWithAll(String pages) {
    return 'Linked with every page already: $pages.';
  }

  @override
  String get linkSheetTwoPages => 'A link joins two pages.';

  @override
  String get linkSheetShare => 'Share';

  @override
  String get linkSheetBothWays => 'A change on either page shows on the other.';

  @override
  String get linkSheetChecksPeriodOnly => 'Checks shares the period only.';

  @override
  String get linkSheetNoOtherPage => 'No other page joins.';

  @override
  String linkSheetAlsoJoins(String pages) {
    return 'Also joins $pages.';
  }

  @override
  String linkSheetJoinedPage(String page, String parts) {
    return '$page ($parts)';
  }

  @override
  String get linkSheetStartWith => 'Start with the filters of';

  @override
  String get linkSheetNoFilters => 'No filters';

  @override
  String get linkSheetRemove => 'Remove link';

  @override
  String get linkRemoveConfirmTitle => 'Remove this link?';

  @override
  String linkRemoveConfirmBody(String pair) {
    return '$pair stop sharing. Each page keeps what it shows now.';
  }

  @override
  String calendarViewLinkedCaption(String parts) {
    return 'Linked · $parts';
  }

  @override
  String get linkedViewsSaveFailed => 'Couldn\'t save the links';

  @override
  String get menuFile => 'File';

  @override
  String get menuEdit => 'Edit';

  @override
  String get menuFormat => 'Format';

  @override
  String get menuView => 'View';

  @override
  String get menuGo => 'Go';

  @override
  String get menuWindow => 'Window';

  @override
  String get menuHelp => 'Help';

  @override
  String get menuAboutAnta => 'About ANTA';

  @override
  String get menuSettings => 'Settings…';

  @override
  String get menuHideAnta => 'Hide ANTA';

  @override
  String get menuHideOthers => 'Hide Others';

  @override
  String get menuQuitAnta => 'Quit ANTA';

  @override
  String get menuNewNote => 'New Note';

  @override
  String get menuNewFolder => 'New Folder';

  @override
  String get menuNewEvent => 'New Event';

  @override
  String get menuNewEventFromTemplate => 'New Event from Template';

  @override
  String get menuNewCheck => 'New Check';

  @override
  String get menuCloseWindow => 'Close Window';

  @override
  String get menuSave => 'Save';

  @override
  String get menuRename => 'Rename…';

  @override
  String get menuMoveToFolder => 'Move to Folder…';

  @override
  String get menuLabel => 'Label';

  @override
  String get menuImport => 'Import…';

  @override
  String get menuSendCopy => 'Send a Copy…';

  @override
  String get menuExportEvents => 'Export Events (.ics)…';

  @override
  String get menuUndo => 'Undo';

  @override
  String get menuRedo => 'Redo';

  @override
  String get menuCut => 'Cut';

  @override
  String get menuCopy => 'Copy';

  @override
  String get menuPaste => 'Paste';

  @override
  String get menuDelete => 'Delete';

  @override
  String get menuSelectAll => 'Select All';

  @override
  String get menuSearchAllNotes => 'Search All Notes…';

  @override
  String get menuFind => 'Find…';

  @override
  String get menuFindInNote => 'Find in Note…';

  @override
  String get menuFindAndReplace => 'Find & Replace…';

  @override
  String get menuFindNext => 'Find Next';

  @override
  String get menuFindPrevious => 'Find Previous';

  @override
  String get menuBold => 'Bold';

  @override
  String get menuItalic => 'Italic';

  @override
  String get menuCheckbox => 'Checkbox';

  @override
  String get menuBulletedList => 'Bulleted List';

  @override
  String get menuNumberedList => 'Numbered List';

  @override
  String get menuYourShortcuts => 'Your Shortcuts';

  @override
  String get menuHideSidebar => 'Hide Sidebar';

  @override
  String get menuShowSidebar => 'Show Sidebar';

  @override
  String get menuHideDayColumn => 'Hide Day Column';

  @override
  String get menuShowDayColumn => 'Show Day Column';

  @override
  String get menuHideYearColumn => 'Hide Year Column';

  @override
  String get menuShowYearColumn => 'Show Year Column';

  @override
  String calendarMoreEvents(int count) {
    return '+$count more';
  }

  @override
  String get menuTwoWeeks => '2 Weeks';

  @override
  String get menuSortNotesBy => 'Sort Notes By';

  @override
  String get menuSortFoldersBy => 'Sort Folders By';

  @override
  String get menuRefresh => 'Refresh';

  @override
  String get menuPreviewNote => 'Preview Note';

  @override
  String get menuZoomIn => 'Zoom In';

  @override
  String get menuZoomOut => 'Zoom Out';

  @override
  String get menuActualSize => 'Actual Size';

  @override
  String get menuEnterFullScreen => 'Enter Full Screen';

  @override
  String get menuExitFullScreen => 'Exit Full Screen';

  @override
  String get menuAllNotes => 'All Notes';

  @override
  String get menuForward => 'Forward';

  @override
  String get menuPrevious => 'Previous';

  @override
  String get menuNext => 'Next';

  @override
  String get menuGoToDate => 'Go to Date…';

  @override
  String get menuMinimize => 'Minimize';

  @override
  String get menuZoomWindow => 'Zoom';

  @override
  String get menuBringAllToFront => 'Bring All to Front';

  @override
  String get generatorTitle => 'Generator';

  @override
  String get generatorInsert => 'Insert';

  @override
  String generatorLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
    );
    return '$_temp0';
  }

  @override
  String generatorItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String generatorPreviewCut(String count) {
    return '$count · limit';
  }

  @override
  String get generatorBefore => 'Before';

  @override
  String get generatorAfter => 'After';

  @override
  String get generatorMiddleDate => 'Date';

  @override
  String get generatorMiddleNumber => 'Number';

  @override
  String get generatorMiddleNone => 'Nothing';

  @override
  String get generatorStart => 'Start';

  @override
  String get generatorStep => 'Step';

  @override
  String get generatorStepDays => 'Step in days';

  @override
  String get generatorStepWeeks => 'Step in weeks';

  @override
  String get generatorStepMonths => 'Step in months';

  @override
  String get generatorStepYears => 'Step in years';

  @override
  String get generatorCount => 'How many';

  @override
  String get generatorUntil => 'Until';

  @override
  String get generatorUntilClear => 'Back to a count';

  @override
  String get generatorEach => 'Each value';

  @override
  String generatorEachTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: 'once',
    );
    return '$_temp0';
  }

  @override
  String generatorLess(String row) {
    return 'Less, $row';
  }

  @override
  String generatorMore(String row) {
    return 'More, $row';
  }

  @override
  String get generatorMoreOptions => 'More options';

  @override
  String generatorMoreOptionsChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'More options · $count changed',
      one: 'More options · 1 changed',
    );
    return '$_temp0';
  }

  @override
  String get generatorFewerOptions => 'Fewer options';

  @override
  String get generatorUnit => 'Step unit';

  @override
  String get generatorUnitDays => 'Days';

  @override
  String get generatorUnitWeeks => 'Weeks';

  @override
  String get generatorUnitMonths => 'Months';

  @override
  String get generatorUnitYears => 'Years';

  @override
  String get generatorBackwards => 'Backwards';

  @override
  String get generatorEveryDay => 'Every day';

  @override
  String get generatorWeekdaysOff => 'Only with a step in days';

  @override
  String get generatorDateFormat => 'Date format';

  @override
  String get generatorTextSection => 'Text';

  @override
  String get generatorBeforeSeries => 'Before the series';

  @override
  String get generatorAfterSeries => 'After the series';

  @override
  String generatorCounter(String token) {
    return 'Counter $token';
  }

  @override
  String generatorOperation(String token) {
    return 'Operation $token';
  }

  @override
  String get generatorCounterNone => 'None';

  @override
  String generatorTokenNumber(String token) {
    return 'No. $token';
  }

  @override
  String generatorTokenCopy(String token) {
    return 'Copy $token';
  }

  @override
  String generatorTokenCounter(int number, String token) {
    return 'Counter $number $token';
  }

  @override
  String get generatorNoDates => 'No date falls on the chosen weekdays';

  @override
  String get generatorResetDone => 'Generator reset';

  @override
  String get generatorLimit => 'Generator limit';

  @override
  String get generatorLimitDescription => 'The most lines one insert writes';
}
