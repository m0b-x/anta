// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Romanian Moldavian Moldovan (`ro`).
class AppLocalizationsRo extends AppLocalizations {
  AppLocalizationsRo([String locale = 'ro']) : super(locale);

  @override
  String get appTitle => 'ANTA';

  @override
  String get calendar => 'Calendar';

  @override
  String get calendarDesc => 'Planifică antrenamente și evenimente';

  @override
  String get calendarNoEventsForDay => 'Niciun eveniment pentru această zi';

  @override
  String get addEvent => 'Adaugă eveniment';

  @override
  String get eventTitle => 'Titlu';

  @override
  String get eventAllDay => 'Toată ziua';

  @override
  String get eventStartTime => 'Ora de început';

  @override
  String get eventEndTime => 'Ora de sfârșit';

  @override
  String get eventEndTimeNone => 'Fără oră de sfârșit';

  @override
  String get eventCrossesMidnight => 'Se termină a doua zi';

  @override
  String get calendarFormatMonth => 'Lună';

  @override
  String get calendarFormatTwoWeeks => '2 săptămâni';

  @override
  String get calendarFormatWeek => 'Săptămână';

  @override
  String get calendarFiltersTitle => 'Filtre';

  @override
  String get calendarFilterSavedFilter => 'Filtru salvat';

  @override
  String get calendarFilterSavedNone => 'Niciunul';

  @override
  String get calendarFilterSectionEvents => 'Evenimente';

  @override
  String get calendarFilterCategoriesAll => 'Toate';

  @override
  String get calendarFilterOnlyShowAny => 'Tot';

  @override
  String get calendarFilterSectionAlsoShow => 'Afișează și';

  @override
  String get calendarFilterReset => 'Resetează filtrele';

  @override
  String get filterPresetNone => 'Fără filtru';

  @override
  String get calendarFilterRepeat => 'Repetare';

  @override
  String get calendarFilterTiming => 'Ora din zi';

  @override
  String get calendarFilterTimed => 'Cu oră';

  @override
  String get calendarFilterOnlyShow => 'Afișează doar';

  @override
  String get calendarFilterTracked => 'Cu prezență';

  @override
  String get calendarFilterHideEnded => 'Neîncheiate';

  @override
  String get calendarFilterWithDescription => 'Cu descriere';

  @override
  String get calendarFilterWithMoney => 'Cu bani';

  @override
  String get calendarFilterCounted => 'Numărate';

  @override
  String get calendarFilterMoneyLayer => 'Bani';

  @override
  String calendarFilterLayerHidden(String layer) {
    return 'Fără $layer';
  }

  @override
  String get calendarFilterPanelShowsAll =>
      'Toate evenimentele în panoul zilei';

  @override
  String get calendarFilterShowsEverything => 'Arată tot';

  @override
  String get calendarFilterNoCategories => 'Nicio categorie';

  @override
  String get filterPresetsTitle => 'Filtre salvate';

  @override
  String get filterPresetSearchHint => 'Caută filtre salvate';

  @override
  String get filterPresetNoMatches =>
      'Niciun filtru salvat nu se potrivește căutării';

  @override
  String get filterPresetSave => 'Salvează filtrul';

  @override
  String filterPresetSaved(String name) {
    return 'Salvat ca „$name”';
  }

  @override
  String get filterPresetSaveCurrent => 'Salvează filtrul curent';

  @override
  String get filterPresetName => 'Nume';

  @override
  String get filterPresetRename => 'Redenumește';

  @override
  String get filterPresetUpdate => 'Actualizează la filtrul curent';

  @override
  String filterPresetUpdateNamed(String name) {
    return 'Actualizează „$name”';
  }

  @override
  String get filterPresetUpdateSaved => 'Actualizează filtrul salvat';

  @override
  String filterPresetUpdated(String name) {
    return '„$name” actualizat';
  }

  @override
  String get filterPresetSaveAsNew => 'Salvează ca filtru nou';

  @override
  String get filterPresetDelete => 'Șterge filtrul salvat';

  @override
  String filterPresetDeleteConfirm(String name) {
    return 'Ștergi „$name”? Evenimentele ascunse rămân neatinse.';
  }

  @override
  String get filterPresetActions => 'Opțiuni pentru filtrul salvat';

  @override
  String filterPresetLimitReached(int count) {
    return 'Poți salva până la $count filtre';
  }

  @override
  String get filterPresetReorder => 'Trage pentru a reordona';

  @override
  String get filterCalendar => 'Filtrează calendarul';

  @override
  String get filterOverview => 'Filtrează sumarul';

  @override
  String get goToToday => 'Mergi la azi';

  @override
  String get apply => 'Aplică';

  @override
  String get dayBarWeekend => 'Weekend';

  @override
  String get dayBarPublicHoliday => 'Sărbătoare legală';

  @override
  String calendarRailMarkMissedLabel(String title) {
    return '$title, ratat';
  }

  @override
  String get publicHolidayNewYear => 'Anul Nou';

  @override
  String get publicHolidayLabourDay => 'Ziua Muncii';

  @override
  String get publicHolidayChristmasDay => 'Crăciun';

  @override
  String get publicHolidaySecondChristmasDay => 'A doua zi de Crăciun';

  @override
  String get publicHolidayEpiphany => 'Bobotează';

  @override
  String get publicHolidayGoodFriday => 'Vinerea Mare';

  @override
  String get publicHolidayEasterSunday => 'Paștele';

  @override
  String get publicHolidayEasterMonday => 'A doua zi de Paște';

  @override
  String get publicHolidayAscension => 'Înălțarea Domnului';

  @override
  String get publicHolidayPentecost => 'Rusaliile';

  @override
  String get publicHolidayWhitMonday => 'A doua zi de Rusalii';

  @override
  String get publicHolidayAssumption => 'Adormirea Maicii Domnului';

  @override
  String get publicHolidayAllSaints => 'Ziua Tuturor Sfinților';

  @override
  String get publicHolidayChristmasEve => 'Ajunul Crăciunului';

  @override
  String get publicHolidayNewYearsEve => 'Revelionul';

  @override
  String get publicHolidayUnificationDay => 'Ziua Unirii Principatelor Române';

  @override
  String get publicHolidayChildrensDay => 'Ziua Copilului';

  @override
  String get publicHolidayStAndrewDay => 'Sfântul Andrei';

  @override
  String get publicHolidayNationalDayRomania => 'Ziua Națională a României';

  @override
  String get publicHolidayDayAfterNewYear => 'A doua zi de Anul Nou';

  @override
  String get publicHolidayStJohnTheBaptist => 'Sfântul Ioan Botezătorul';

  @override
  String get publicHolidayMartinLutherKingDay => 'Ziua Martin Luther King Jr.';

  @override
  String get publicHolidayPresidentsDay => 'Ziua Președinților';

  @override
  String get publicHolidayMemorialDay => 'Memorial Day';

  @override
  String get publicHolidayJuneteenth => 'Juneteenth';

  @override
  String get publicHolidayIndependenceDay => 'Ziua Independenței';

  @override
  String get publicHolidayLaborDayUnitedStates => 'Labor Day';

  @override
  String get publicHolidayColumbusDay => 'Ziua lui Columb';

  @override
  String get publicHolidayVeteransDay => 'Ziua Veteranilor';

  @override
  String get publicHolidayThanksgiving => 'Ziua Recunoștinței';

  @override
  String get publicHolidayEarlyMayBankHoliday =>
      'Sărbătoare bancară de la începutul lunii mai';

  @override
  String get publicHolidaySpringBankHoliday =>
      'Sărbătoare bancară de primăvară';

  @override
  String get publicHolidaySummerBankHoliday => 'Sărbătoare bancară de vară';

  @override
  String get publicHolidayGermanUnityDay => 'Ziua Unității Germane';

  @override
  String get publicHolidayEuropeDay => 'Ziua Europei';

  @override
  String get holidayProfileTitle => 'Set sărbători';

  @override
  String get holidayProfileGeneric => 'Creștin (occidental)';

  @override
  String get holidayProfileRomania => 'România';

  @override
  String get holidayProfileUnitedStates => 'Statele Unite';

  @override
  String get holidayProfileUnitedKingdom => 'Regatul Unit';

  @override
  String get holidayProfileGermany => 'Germania';

  @override
  String get holidayProfileEurope => 'Europa';

  @override
  String get holidayProfileNone => 'Niciunul';

  @override
  String get removeHoliday => 'Elimină sărbătoarea';

  @override
  String removeHolidayConfirm(String holiday) {
    return 'Elimini \"$holiday\" pentru această dată? O poți restaura oricând din Setări calendar.';
  }

  @override
  String get holidayRemoved => 'Sărbătoare eliminată';

  @override
  String get removedHolidays => 'Sărbători eliminate';

  @override
  String get removedHolidaysEmpty => 'Nicio sărbătoare eliminată';

  @override
  String get holidayRestore => 'Restaurează';

  @override
  String get holidayRestored => 'Sărbătoare restaurată';

  @override
  String get holidayRestoreFailed => 'Sărbătoarea nu a putut fi restaurată';

  @override
  String get holidayProfileSwitchFailed =>
      'Setul de sărbători nu a putut fi schimbat';

  @override
  String get eventCategoryGym => 'Sală';

  @override
  String get eventCategoryCardio => 'Cardio';

  @override
  String get eventCategoryRest => 'Odihnă';

  @override
  String get eventCategoryHoliday => 'Concediu';

  @override
  String get eventCategoryCompetition => 'Competiție';

  @override
  String get eventCategoryMeasurement => 'Măsurare';

  @override
  String get eventCategoryMobility => 'Mobilitate';

  @override
  String get eventCategoryBirthday => 'Zi de naștere';

  @override
  String get eventCategoryOther => 'Altele';

  @override
  String get calendarCategories => 'Categorii';

  @override
  String get calendarCategoriesDesc =>
      'Creează și personalizează categoriile de evenimente';

  @override
  String get createCategory => 'Creează categorie';

  @override
  String get editCategory => 'Editează categoria';

  @override
  String get categoryName => 'Nume';

  @override
  String get categoryNameHint => 'ex. Stretching';

  @override
  String get categoryDefault => 'Categorie integrată';

  @override
  String get deleteCategory => 'Șterge categoria';

  @override
  String get categoryDeleted => 'Categorie ștearsă';

  @override
  String get categorySaveFailed => 'Categoria nu a putut fi salvată';

  @override
  String get categoryChangeFailed => 'Modificarea nu a putut fi salvată';

  @override
  String categoryEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de evenimente',
      few: '$count evenimente',
      one: '1 eveniment',
      zero: 'Niciun eveniment',
    );
    return '$_temp0';
  }

  @override
  String get searchCategories => 'Caută categorii';

  @override
  String get noCategoriesMatch => 'Nicio categorie potrivită';

  @override
  String createCategoryNamed(String name) {
    return 'Creează „$name”';
  }

  @override
  String get categoryHidden => 'Ascunsă';

  @override
  String categoryNameExists(String name) {
    return '„$name” există deja';
  }

  @override
  String categoryNameExistsHidden(String name) {
    return '„$name” există deja, dar este ascunsă';
  }

  @override
  String get categoriesAllSelected => 'Toate categoriile';

  @override
  String categoriesNSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de categorii',
      few: '$count categorii',
      one: '1 categorie',
      zero: 'Nicio categorie',
    );
    return '$_temp0';
  }

  @override
  String categoriesMore(int count) {
    return '+încă $count';
  }

  @override
  String get categoriesSelectAll => 'Selectează tot';

  @override
  String get categoriesSelectNone => 'Deselectează tot';

  @override
  String get sortCategoriesAlphabetically => 'Sortează A–Z';

  @override
  String get categorySortConfirmTitle => 'Sortezi categoriile A–Z?';

  @override
  String get categorySortConfirmBody => 'Ordinea ta este înlocuită.';

  @override
  String get sort => 'Sortează';

  @override
  String get moveToTop => 'Mută sus';

  @override
  String get vocabularySection => 'Autocompletare';

  @override
  String get vocabularySuggestionsDismiss => 'Ascunde sugestiile';

  @override
  String get vocabularyTriggerLabel => 'Caracter declanșator';

  @override
  String get vocabularies => 'Liste de cuvinte';

  @override
  String get vocabulariesEmpty =>
      'Creează una ca să primești sugestii pentru lucrurile pe care le scrii des — exerciții, mese, clienți.';

  @override
  String get createVocabulary => 'Listă nouă';

  @override
  String get editVocabulary => 'Editează lista';

  @override
  String get vocabularyName => 'Numele listei';

  @override
  String get vocabularyEnabled => 'Folosește pentru sugestii';

  @override
  String get vocabularyTerms => 'Termeni';

  @override
  String get vocabularyTermsHint =>
      'Câte unul pe linie:\nÎmpins la piept\nÎndreptări\n\n;; Picioare\nGenuflexiuni';

  @override
  String vocabularyTermCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count termeni',
      one: '1 termen',
      zero: 'Niciun termen',
    );
    return '$_temp0';
  }

  @override
  String get deleteVocabulary => 'Șterge lista';

  @override
  String deleteVocabularyConfirm(String name) {
    return 'Ștergi „$name”? Notițele deja scrise își păstrează textul.';
  }

  @override
  String get vocabularyDeleted => 'Listă ștearsă';

  @override
  String get vocabularyByNameOnly => 'Doar după nume';

  @override
  String get vocabularyEditAs => 'Editează ca';

  @override
  String get vocabularyViewList => 'Listă';

  @override
  String get vocabularyViewText => 'Text';

  @override
  String get vocabularyAddTerm => 'Adaugă termen';

  @override
  String vocabularyAddTermTo(String section) {
    return 'Adaugă la $section';
  }

  @override
  String get vocabularyNewTerm => 'Termen nou';

  @override
  String get vocabularyTermExists => 'Există deja în listă';

  @override
  String get vocabularyAddSection => 'Adaugă secțiune';

  @override
  String get vocabularyNewSection => 'Secțiune nouă';

  @override
  String get vocabularySectionName => 'Numele secțiunii';

  @override
  String get vocabularySectionExists => 'Există o secțiune cu acest nume';

  @override
  String get vocabularyRenameSection => 'Redenumește secțiunea';

  @override
  String get vocabularySectionActions => 'Acțiuni pentru secțiune';

  @override
  String get vocabularyListActions => 'Acțiuni pentru listă';

  @override
  String get vocabularyOff => 'Oprită';

  @override
  String get vocabularySwitchOff => 'Dezactivează';

  @override
  String get vocabularySwitchOn => 'Activează';

  @override
  String get vocabularyMoveUp => 'Mută mai sus';

  @override
  String get vocabularyMoveDown => 'Mută mai jos';

  @override
  String get vocabularyDeleteHeading => 'Șterge doar titlul';

  @override
  String get vocabularyDeleteSection => 'Șterge secțiunea și termenii';

  @override
  String vocabularyDeleteSectionConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ștergi „$name” și cei $count de termeni ai săi?',
      few: 'Ștergi „$name” și cei $count termeni ai săi?',
      one: 'Ștergi „$name” și termenul său?',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyEditTerm => 'Editează termenul';

  @override
  String get vocabularyTermHint => 'Termen';

  @override
  String get vocabularyKeywordsHint => 'Cuvinte-cheie';

  @override
  String get vocabularySectionLabel => 'Secțiune';

  @override
  String get vocabularyNoSection => 'Niciuna';

  @override
  String get vocabularyDeleteTerm => 'Șterge termenul';

  @override
  String get vocabularyDone => 'Gata';

  @override
  String vocabularyReorderTerm(String term) {
    return 'Mută $term';
  }

  @override
  String vocabularyReorderList(String name) {
    return 'Mută $name';
  }

  @override
  String vocabularySectionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de secțiuni',
      few: '$count secțiuni',
      one: '1 secțiune',
    );
    return '$_temp0';
  }

  @override
  String get vocabularySaveFailed => 'Lista nu a putut fi salvată';

  @override
  String get vocabulariesEmptyTitle => 'Nicio listă de cuvinte';

  @override
  String get vocabularySuggestTerms => 'Sugerează termeni';

  @override
  String vocabularySuggestWithoutTrigger(String trigger) {
    return 'Sugerează fără $trigger';
  }

  @override
  String get vocabularyShownCount => 'Sugestii afișate';

  @override
  String get vocabularySpaceAfter => 'Spațiu după termen';

  @override
  String get vocabularyMatching => 'Potrivire';

  @override
  String get vocabularyMatchingStarts => 'Început de cuvânt';

  @override
  String get vocabularyMatchingSmart => 'Inteligent';

  @override
  String get vocabularyMatchingLoose => 'Larg';

  @override
  String get vocabularyOrder => 'Ordine';

  @override
  String get vocabularyOrderListed => 'Ca în listă';

  @override
  String get vocabularyOrderMostUsed => 'Cele mai folosite';

  @override
  String get vocabularyForgetUsage => 'Uită cele mai folosite';

  @override
  String get vocabularyForgetUsageConfirm =>
      'Uiți ce termeni alegi cel mai des? Ordinea revine la cea din liste.';

  @override
  String get vocabularySectionSuggestions => 'Sugestii';

  @override
  String get vocabularySectionRanking => 'Clasament';

  @override
  String get vocabularySectionLists => 'Liste';

  @override
  String vocabularyTryHint(String trigger) {
    return 'Încearcă: $trigger și câteva litere';
  }

  @override
  String get vocabularyTryClear => 'Golește';

  @override
  String get vocabularyOptions => 'Opțiuni de completare automată';

  @override
  String get calendarEventsSection => 'Evenimente';

  @override
  String get eventDescriptionLimit => 'Lungimea descrierii';

  @override
  String eventDescriptionLimitDesc(int count) {
    return 'Permite până la $count caractere în descrierea unui eveniment.';
  }

  @override
  String get calendarSuggestCategory => 'Sugerează o categorie';

  @override
  String get calendarSuggestCategoryDesc =>
      'Propune o categorie pentru un eveniment nou pornind de la titlu, învățată din evenimentele tale';

  @override
  String get calendarWheelSetsDate => '„Alege data” setează ziua';

  @override
  String get calendarWheelSetsDateMac => '„Alege data” setează ziua';

  @override
  String get calendarWheelSetsDateDesc =>
      'Ziua aleasă în „Alege data” se setează imediat, fără revenire la lună';

  @override
  String get calendarWheelSetsDateDescMac =>
      'Ziua aleasă în „Alege data” se setează imediat, fără revenire la lună';

  @override
  String eventDescriptionCount(int count, int limit) {
    return '$count / $limit';
  }

  @override
  String eventDescriptionTooLong(int limit) {
    return 'Descrierea depășește limita de $limit caractere. Scurtează-o sau mărește limita în setările calendarului.';
  }

  @override
  String get eventPerOccurrenceDescriptions =>
      'Descriere separată pentru fiecare zi';

  @override
  String get eventDescriptionScopeAllDays => 'Toate zilele';

  @override
  String get eventDescriptionScopeThisDay => 'Ziua aceasta';

  @override
  String get eventDescriptionScopeAllDaysHint =>
      'Editezi descrierea de la care pornește fiecare zi.';

  @override
  String get eventDescriptionScopeThisDayHint =>
      'Editezi doar ziua aceasta. Celelalte zile păstrează descrierea comună.';

  @override
  String get eventDescriptionResetDay =>
      'Readu ziua aceasta la descrierea comună';

  @override
  String get deleteAllEvents => 'Șterge toate evenimentele';

  @override
  String get deleteAllEventsDesc =>
      'Elimină definitiv toate evenimentele create. Sărbătorile rămân.';

  @override
  String get deleteAllEventsConfirm =>
      'Ștergi toate evenimentele? Sărbătorile legale nu sunt afectate. Această acțiune nu poate fi anulată.';

  @override
  String get noEventsToDelete => 'Niciun eveniment de șters';

  @override
  String get allEventsDeleted => 'Toate evenimentele au fost șterse';

  @override
  String get recurrence => 'Repetare';

  @override
  String get recurrenceNone => 'O singură dată';

  @override
  String get recurrenceDaily => 'Zilnic';

  @override
  String get recurrenceWeekly => 'Săptămânal';

  @override
  String get recurrenceMonthly => 'Lunar';

  @override
  String get recurrenceYearly => 'Anual';

  @override
  String get editEvent => 'Editează eveniment';

  @override
  String get deleteEvent => 'Șterge eveniment';

  @override
  String deleteEventConfirm(String title) {
    return 'Ștergi \"$title\"? Această acțiune nu poate fi anulată.';
  }

  @override
  String get iconLabel => 'Pictogramă';

  @override
  String get iconCustom => 'Pictogramă personalizată';

  @override
  String get pickIcon => 'Alege pictogramă';

  @override
  String get resetToDefault => 'Resetează la implicit';

  @override
  String get eventDate => 'Data de început';

  @override
  String get recurrenceWorkdays => 'Zile lucrătoare';

  @override
  String get recurrenceWeekends => 'Weekend';

  @override
  String get recurrenceHolidaysOnly => 'Doar sărbători legale';

  @override
  String recurrenceEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'La fiecare $count de zile',
      few: 'La fiecare $count zile',
      one: 'Zilnic',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'La fiecare $count de săptămâni',
      few: 'La fiecare $count săptămâni',
      one: 'Săptămânal',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryWeeksOn(int count, String days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'La fiecare $count de săptămâni · $days',
      few: 'La fiecare $count săptămâni · $days',
      one: 'Săptămânal · $days',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'La fiecare $count de luni',
      few: 'La fiecare $count luni',
      one: 'Lunar',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'La fiecare $count de ani',
      few: 'La fiecare $count ani',
      one: 'Anual',
    );
    return '$_temp0';
  }

  @override
  String get recurrenceIntervalLabel => 'Repetă la fiecare';

  @override
  String get recurrenceIntervalDecrement => 'Mai des';

  @override
  String get recurrenceIntervalIncrement => 'Mai rar';

  @override
  String recurrenceUnitDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'de zile',
      few: 'zile',
      one: 'zi',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'de săptămâni',
      few: 'săptămâni',
      one: 'săptămână',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'de luni',
      few: 'luni',
      one: 'lună',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'de ani',
      few: 'ani',
      one: 'an',
    );
    return '$_temp0';
  }

  @override
  String get weeklyDaysHint => 'Selectează cel puțin o zi';

  @override
  String get recurrenceScopeLabel => 'Apariții';

  @override
  String get recurrenceScopeAlways => 'Întotdeauna';

  @override
  String get recurrenceScopeEveryYear => 'În fiecare an';

  @override
  String recurrenceScopeAlwaysSuffix(String rule) {
    return '$rule · și înainte';
  }

  @override
  String get eventTrackPresence => 'Urmărește prezența';

  @override
  String get eventAssumePresent => 'Prezent implicit';

  @override
  String get eventAssumeAbsent => 'Absent implicit';

  @override
  String get eventAssumeAbsentFrom => 'Absent din';

  @override
  String get eventAssumeAbsentFromStart => 'Începutul evenimentului';

  @override
  String get eventShowInDayRail => 'Bara zilei';

  @override
  String get eventShowInDayRailAuto => 'Automat';

  @override
  String get eventShowInDayRailAlways => 'Întotdeauna';

  @override
  String get eventShowInDayRailNever => 'Niciodată';

  @override
  String get eventPresencePresent => 'Prezent';

  @override
  String get eventPresenceMissed => 'Ratat';

  @override
  String get eventMarkMissed => 'Marchează ca ratat';

  @override
  String get eventMarkPresent => 'Marchează ca prezent';

  @override
  String get eventCountOccurrences => 'Numără aparițiile';

  @override
  String get eventCountStyleNumbered => 'Numără de la 1';

  @override
  String get eventCountStyleElapsed => 'Numără de la 0';

  @override
  String eventNumberedDays(int count) {
    return 'Ziua $count';
  }

  @override
  String eventNumberedWeeks(int count) {
    return 'Săptămâna $count';
  }

  @override
  String eventNumberedMonths(int count) {
    return 'Luna $count';
  }

  @override
  String eventNumberedYears(int count) {
    return 'Anul $count';
  }

  @override
  String eventElapsedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile',
      few: '$count zile',
      one: '1 zi',
    );
    return '$_temp0';
  }

  @override
  String eventElapsedWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de săptămâni',
      few: '$count săptămâni',
      one: '1 săptămână',
    );
    return '$_temp0';
  }

  @override
  String eventElapsedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de luni',
      few: '$count luni',
      one: '1 lună',
    );
    return '$_temp0';
  }

  @override
  String eventElapsedYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de ani',
      few: '$count ani',
      one: '1 an',
    );
    return '$_temp0';
  }

  @override
  String get datePickerSingleTitle => 'Alege o dată';

  @override
  String get datePickerMultiTitle => 'Alege datele';

  @override
  String get datePickerCountOne => 'O zi';

  @override
  String get datePickerCountSeveral => 'Mai multe zile';

  @override
  String get monthYearPickerTitle => 'Alege data';

  @override
  String get monthYearPickerTypedEntry => 'Tastează data';

  @override
  String get monthYearPickerFieldLabel => 'Data';

  @override
  String get monthYearPickerFieldHint => '15/08/2026';

  @override
  String get monthYearPickerInvalid => 'Scrie o dată, ex. 15/08/2026';

  @override
  String monthYearPickerRange(String first, String last) {
    return 'Alege un an între $first și $last';
  }

  @override
  String get fastingSectionTitle => 'Post religios';

  @override
  String get fastingSectionDesc =>
      'Perioade de post calculate, cu regimul fiecărei zile, pe grilă și în panoul zilei';

  @override
  String get fastingTraditionOrthodox => 'Ortodox';

  @override
  String get fastingTraditionCatholic => 'Catolic';

  @override
  String get fastingTraditionMuslim => 'Musulman';

  @override
  String get fastingTraditionJewish => 'Evreiesc';

  @override
  String get fastingTraditionOrthodoxKeywords =>
      'ortodox, orthodox, post, biserică, răsăriteană';

  @override
  String get fastingTraditionCatholicKeywords =>
      'catolic, catholic, katholisch, biserică, papă';

  @override
  String get fastingTraditionMuslimKeywords =>
      'musulman, muslim, muslimisch, islamic, moschee';

  @override
  String get fastingTraditionJewishKeywords =>
      'evreiesc, jewish, judisch, sinagogă, ebraic';

  @override
  String get fastingGreatLent => 'Postul Paștelui';

  @override
  String get fastingApostlesFast => 'Postul Sfinților Apostoli';

  @override
  String get fastingDormitionFast => 'Postul Adormirii Maicii Domnului';

  @override
  String get fastingNativityFast => 'Postul Crăciunului';

  @override
  String get fastingWeekdayFast => 'Post de miercuri și vineri';

  @override
  String get fastingCheesefareWeek => 'Săptămâna brânzei';

  @override
  String get fastingEveOfTheophany => 'Ajunul Bobotezei';

  @override
  String get fastingBeheadingOfStJohn => 'Tăierea Capului Sf. Ioan Botezătorul';

  @override
  String get fastingExaltationOfCross => 'Înălțarea Sfintei Cruci';

  @override
  String get fastingLent => 'Postul Mare';

  @override
  String get fastingAshWednesday => 'Miercurea Cenușii';

  @override
  String get fastingGoodFriday => 'Vinerea Mare';

  @override
  String get fastingFridayAbstinence => 'Abstinență de vineri';

  @override
  String get fastingAdvent => 'Advent';

  @override
  String get fastingRamadan => 'Ramadan';

  @override
  String get fastingDayOfArafah => 'Ziua Arafat';

  @override
  String get fastingAshura => 'Așura';

  @override
  String get fastingYomKippur => 'Yom Kippur';

  @override
  String get fastingTishaBAv => 'Tisha B\'Av';

  @override
  String get fastingGedaliah => 'Postul lui Ghedalia';

  @override
  String get fastingTenthOfTevet => '10 Tevet';

  @override
  String get fastingSeventeenthOfTammuz => '17 Tammuz';

  @override
  String get fastingEstherFast => 'Postul Esterei';

  @override
  String get fastingGreatLentKeywords =>
      'lent, great lent, easter fast, fastenzeit, postul mare';

  @override
  String get fastingLentKeywords => 'lent, fastenzeit, post catolic, penitență';

  @override
  String get fastingAdventKeywords =>
      'advent, christmas fast, așteptarea crăciunului, pregătire';

  @override
  String get fastingRamadanKeywords =>
      'ramadan, ramazan, luna postului, post musulman';

  @override
  String get fastingNativityFastKeywords =>
      'postul crăciunului, nativity fast, christmas fast, weihnachtsfasten, advent';

  @override
  String get fastingDormitionFastKeywords =>
      'postul adormirii, dormition fast, assumption fast, entschlafungsfasten';

  @override
  String get fastingApostlesFastKeywords =>
      'postul sfinților apostoli, apostles fast, peter and paul fast, apostelfasten, postul sfinților petru și pavel';

  @override
  String get fastingWeekdayFastKeywords =>
      'miercuri, vineri, post săptămânal, wednesday, friday, mittwoch, freitag';

  @override
  String get fastingRegimeStrict => 'Post aspru';

  @override
  String get fastingRegimeOil => 'Dezlegare la vin și ulei';

  @override
  String get fastingRegimeFish => 'Dezlegare la pește';

  @override
  String get fastingRegimeDairy => 'Dezlegare la lactate și ouă';

  @override
  String get fastingRegimePenitential => 'Zi de pocăință';

  @override
  String get fastingRegimeDaylight => 'Post de la zori la apus';

  @override
  String get fastingRegimeFull => 'Post total';

  @override
  String get fastingStyleTitle => 'Afișare pe grilă';

  @override
  String get fastingStyleTint => 'Tentă discretă';

  @override
  String get fastingStyleBar => 'Bară de zi';

  @override
  String get fastingStyleStrong => 'Număr îngroșat';

  @override
  String get fastingStyleNone => 'Doar în panoul zilei';

  @override
  String get fastingOrthodoxGreatFasts => 'Posturile de peste an';

  @override
  String get fastingOrthodoxGreatFastsDesc =>
      'Postul Paștelui, al Crăciunului, al Sf. Apostoli, al Adormirii, zilele aspre';

  @override
  String get fastingWeekdayDaysTitle => 'Zile de post săptămânal';

  @override
  String get fastingWeekdayDaysDesc =>
      'Alege zilele pe care le ții — mulți postesc doar miercurea și vinerea';

  @override
  String get fastingPlacementTitle => 'Ordinea în panoul zilei';

  @override
  String get fastingPlacementFirst => 'Primul';

  @override
  String get fastingPlacementBeforeHolidays => 'După evenimente';

  @override
  String get fastingPlacementAfterHolidays => 'După sărbători';

  @override
  String get fastingPlacementLast => 'Ultimul';

  @override
  String get fastingColorDefault => 'Culoare implicită';

  @override
  String get fastingIconDefault => 'Iconiță implicită';

  @override
  String get fastingPreviewLabel => 'Previzualizare';

  @override
  String get fastingTitleOverrideLabel => 'Titlu personalizat';

  @override
  String get fastingDescriptionLabel => 'Descriere';

  @override
  String get fastingDescriptionHint => 'Apare sub regim — merge și markdown';

  @override
  String get fastingScheduleAllYear => 'Tot anul';

  @override
  String get fastingScheduleNoDays => 'Fără zile săptămânale';

  @override
  String get fastingScheduleNoMonths => 'Nicio lună';

  @override
  String get fastingMonthsTitle => 'Lunile pe care le ții';

  @override
  String get fastingMonthsDesc => 'O lună dezactivată nu e marcată niciodată';

  @override
  String fastingMonthsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de luni',
      few: '$count luni',
      one: '1 lună',
    );
    return '$_temp0';
  }

  @override
  String get fastingWeekdayScopeTitle => 'Zilele săptămânii se aplică la';

  @override
  String get fastingWeekdayScopeHintWeekly =>
      'Posturile de mai multe zile marchează în continuare fiecare zi a lor';

  @override
  String get fastingWeekdayScopeHintAll =>
      'O zi debifată nu este niciodată marcată';

  @override
  String get fastingWeekdayScopeWeekly => 'Doar postul săptămânal';

  @override
  String get fastingWeekdayScopeAll => 'Toate posturile';

  @override
  String get fastingExceptionsSkipTitle => 'Zile în care nu postesc';

  @override
  String get fastingExceptionsSkipHint =>
      'Nemarcate, orice ar spune calendarul';

  @override
  String get fastingExceptionsForceTitle => 'Zile de post în plus';

  @override
  String get fastingExceptionsForceHint =>
      'Marcate mereu, chiar în afara rânduielii';

  @override
  String fastingExceptionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de excepții',
      few: '$count excepții',
      one: '1 excepție',
    );
    return '$_temp0';
  }

  @override
  String get fastingExceptionsFull => 'Limită atinsă';

  @override
  String get fastingAddDates => 'Adaugă date';

  @override
  String get fastingPersonalFast => 'Post personal';

  @override
  String get selectNone => 'Niciuna';

  @override
  String get eventSectionWhen => 'Când';

  @override
  String get eventSectionDetails => 'Detalii';

  @override
  String datePickerSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count date alese',
      one: '1 dată aleasă',
      zero: 'Nicio dată aleasă',
    );
    return '$_temp0';
  }

  @override
  String get datePickerClear => 'Golește';

  @override
  String get datePickerToday => 'Azi';

  @override
  String get datePickerBusyDay => 'Are deja evenimente';

  @override
  String get eventDescriptionPreviewOn => 'Arată descrierea randată';

  @override
  String get eventDescriptionPreviewOff => 'Editează descrierea';

  @override
  String get eventHasDescription => 'Are notițe';

  @override
  String get eventDetailsTitle => 'Eveniment';

  @override
  String get eventTime => 'Ora';

  @override
  String get eventDetailsNext => 'Următoarea apariție';

  @override
  String eventDetailsThen(String dates) {
    return 'apoi $dates';
  }

  @override
  String get eventPresence => 'Prezență';

  @override
  String get eventDetailsNoOccurrences => 'Nicio apariție viitoare';

  @override
  String get eventAppearance => 'Pictogramă și culoare';

  @override
  String get eventColor => 'Culoare';

  @override
  String get eventColorCustomTitle => 'Culoare personalizată';

  @override
  String get select => 'Selectează';

  @override
  String get eventTintIcon => 'Colorează pictograma';

  @override
  String get eventPriority => 'Prioritate';

  @override
  String get eventPriorityLowest => 'Minimă';

  @override
  String get eventPriorityLow => 'Scăzută';

  @override
  String get eventPriorityNormal => 'Normală';

  @override
  String get eventPriorityHigh => 'Ridicată';

  @override
  String get eventPriorityHighest => 'Maximă';

  @override
  String get eventAddDate => 'Adaugă dată';

  @override
  String get eventRemoveDate => 'Elimină data';

  @override
  String recurrenceSpecificDates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de date',
      few: '$count date',
      one: 'O dată',
    );
    return '$_temp0';
  }

  @override
  String get eventDescription => 'Descriere';

  @override
  String get eventDescriptionEdit => 'Editează descrierea';

  @override
  String get eventDescriptionAdd => 'Adaugă descriere';

  @override
  String get eventDescriptionExpand => 'Deschide editorul complet';

  @override
  String get eventDescriptionDone => 'Gata';

  @override
  String get eventDescriptionAppliesAllOccurrences =>
      'Se aplică la fiecare apariție';

  @override
  String get eventDescriptionTickAllOccurrences =>
      'Bifarea aici se aplică la fiecare apariție. Activează „Descriere separată pentru fiecare zi” ca să bifezi doar ziua aceasta.';

  @override
  String get eventLinkedNote => 'Notă asociată';

  @override
  String get eventLinkedNoteMissing => 'Nota asociată nu mai există';

  @override
  String get eventNoLongerExists => 'Evenimentul nu mai există';

  @override
  String get eventOpenLinkedNote => 'Deschide nota asociată';

  @override
  String get eventRemoveNoteLink => 'Elimină asocierea';

  @override
  String get iconGroupStrength => 'Forță';

  @override
  String get iconGroupCardio => 'Cardio';

  @override
  String get iconGroupSports => 'Sporturi';

  @override
  String get iconGroupRecovery => 'Recuperare';

  @override
  String get iconGroupBody => 'Corp & nutriție';

  @override
  String get iconGroupMeasurement => 'Măsurători';

  @override
  String get iconGroupAchievements => 'Realizări';

  @override
  String get iconGroupTravel => 'Călătorie';

  @override
  String get iconGroupTime => 'Timp';

  @override
  String get iconGroupGeneric => 'Altele';

  @override
  String get iconGroupWork => 'Muncă';

  @override
  String get iconGroupEducation => 'Educație';

  @override
  String get iconGroupHealth => 'Sănătate';

  @override
  String get iconGroupHome => 'Acasă';

  @override
  String get iconGroupFinance => 'Finanțe';

  @override
  String get iconGroupFoodDrink => 'Mâncare și băutură';

  @override
  String get iconGroupTransport => 'Transport';

  @override
  String get iconGroupEntertainment => 'Divertisment';

  @override
  String get iconGroupPeople => 'Oameni';

  @override
  String get iconGroupNature => 'Natură';

  @override
  String get iconGroupTech => 'Tehnologie';

  @override
  String get iconGroupSymbols => 'Simboluri';

  @override
  String get iconGroupLetters => 'Litere';

  @override
  String get iconGroupDigits => 'Cifre';

  @override
  String get iconGroupRecent => 'Folosite recent';

  @override
  String get welcomeToApp => 'Bine ai venit la ANTA';

  @override
  String get onboardingDescription =>
      'Urmărește-ți notițele, cheltuielile și programul într-un singur loc. Începe cu un spațiu de lucru nou sau restaurează dintr-un backup anterior.';

  @override
  String get startFresh => 'Începe de la zero';

  @override
  String get restoreFromBackup => 'Restaurează din Backup';

  @override
  String get confirmImport => 'Confirmă Importul';

  @override
  String get backupContains => 'Acest backup conține:';

  @override
  String onboardingBackupFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de foldere',
      few: '$count foldere',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String onboardingBackupNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de notițe',
      few: '$count notițe',
      one: '1 notiță',
    );
    return '$_temp0';
  }

  @override
  String get onboardingHowToHint =>
      'Poți deschide „Cum folosești ANTA” oricând din meniu';

  @override
  String get onboardingHowToHintMac =>
      'Mai târziu poți deschide „Cum folosești ANTA” din meniul Ajutor.';

  @override
  String exportedOn(String date) {
    return 'Exportat la: $date';
  }

  @override
  String get import => 'Importă';

  @override
  String importSuccess(int folders, int notes) {
    return '$folders foldere și $notes notițe importate cu succes';
  }

  @override
  String importSkippedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de fișiere omise: nu au putut fi citite',
      few: '$count fișiere omise: nu au putut fi citite',
      one: '1 fișier omis: nu a putut fi citit',
    );
    return '$_temp0';
  }

  @override
  String importSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de elemente omise: nu au putut fi citite',
      few: '$count elemente omise: nu au putut fi citite',
      one: '1 element omis: nu a putut fi citit',
    );
    return '$_temp0';
  }

  @override
  String get importFailed => 'Import eșuat';

  @override
  String get invalidBackupFile => 'Fișier backup invalid';

  @override
  String get exportBackup => 'Exportă Backup';

  @override
  String get folders => 'Foldere';

  @override
  String get notes => 'Notițe';

  @override
  String get createFolder => 'Crează Folder';

  @override
  String get createNote => 'Crează Notiță';

  @override
  String get folderName => 'Nume Folder';

  @override
  String get noteName => 'Nume Notiță';

  @override
  String get cancel => 'Anulează';

  @override
  String get create => 'Crează';

  @override
  String get edit => 'Editează';

  @override
  String get delete => 'Șterge';

  @override
  String get save => 'Salvează';

  @override
  String get search => 'Caută';

  @override
  String error(String message) {
    return 'Eroare: $message';
  }

  @override
  String created(String date) {
    return 'Creat: $date';
  }

  @override
  String updated(String date) {
    return 'Actualizat: $date';
  }

  @override
  String get deleteFolder => 'Șterge dosarul';

  @override
  String deleteFolderConfirm(String name) {
    return 'Ești sigur că vrei să ștergi \"$name\"?';
  }

  @override
  String deleteFolderWithNotesConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aceasta va șterge și $count de notițe.',
      few: 'Aceasta va șterge și $count notițe.',
      one: 'Aceasta va șterge și 1 notiță.',
    );
    return 'Ești sigur că vrei să ștergi \"$name\"? $_temp0';
  }

  @override
  String get rename => 'Redenumește';

  @override
  String get renameFolder => 'Redenumește dosarul';

  @override
  String get untitledNote => 'Notiță fără titlu';

  @override
  String get emptyNote => 'Notiță goală';

  @override
  String get noteNotFound => 'Notița nu a fost găsită';

  @override
  String get deleteNote => 'Șterge notița';

  @override
  String deleteNoteConfirm(String title) {
    return 'Ești sigur că vrei să ștergi \"$title\"?';
  }

  @override
  String get deleteThisNote => 'această notiță';

  @override
  String get enterFolderName => 'Introdu numele folderului';

  @override
  String get newNote => 'Notiță Nouă';

  @override
  String get toolbarNewNote => 'Notiță nouă';

  @override
  String get switchToEditMode => 'Comută la modul Editare';

  @override
  String get previewMarkdown => 'Previzualizare markdown';

  @override
  String get preview => 'Previzualizare';

  @override
  String get autoSaveOn =>
      'Auto-salvare ACTIVATĂ (salvează la fiecare 5s după modificări)';

  @override
  String get enableAutoSave => 'Activează auto-salvarea';

  @override
  String get autoSaveOff => 'Auto-salvare DEZACTIVATĂ';

  @override
  String get saveNote => 'Salvează notița';

  @override
  String get noContentYet => '*Fără conținut încă*';

  @override
  String get startWriting => 'Începe să scrii prima ta notiță...';

  @override
  String get noteCannotBeEmpty => 'Notița nu poate fi goală';

  @override
  String get noteSaved => 'Notiță salvată!';

  @override
  String get editTitle => 'Editează titlul';

  @override
  String get enterNoteTitle => 'Introdu titlul notiței';

  @override
  String get autoSaveEnabled => 'Auto-salvare activată';

  @override
  String get autoSaveDisabled => 'Auto-salvare dezactivată';

  @override
  String get markdownShortcuts => 'Comenzi Rapide Markdown';

  @override
  String get removeAllCustom => 'Elimină Toate Personalizate';

  @override
  String get noCustomShortcutsYet => 'Nicio comandă rapidă personalizată încă';

  @override
  String get tapToAddShortcut => 'Apasă butonul + pentru a adăuga una';

  @override
  String get tapToAddShortcutMac => 'Fă clic pe + pentru a adăuga una';

  @override
  String get deleteShortcut => 'Șterge Comanda Rapidă';

  @override
  String get deleteShortcutConfirm =>
      'Ești sigur că vrei să ștergi această comandă rapidă?';

  @override
  String get resetDialogTitle => 'Resetează la Implicit';

  @override
  String get resetDialogMessage =>
      'Aceasta va restabili toate comenzile rapide implicite la ordinea și setările originale. Comenzile rapide personalizate vor fi păstrate dar mutate la sfârșit.';

  @override
  String get reset => 'Resetează';

  @override
  String get removeCustomDialogTitle => 'Elimină Toate Personalizate';

  @override
  String get removeCustomDialogMessage =>
      'Aceasta va șterge permanent toate comenzile rapide personalizate pe care le-ai creat. Comenzile rapide implicite vor rămâne.';

  @override
  String get remove => 'Elimină';

  @override
  String get defaultLabel => 'IMPLICIT';

  @override
  String get insertsCurrentDate => 'Inserează data curentă';

  @override
  String get opensHeaderMenu =>
      'Deschide meniul de titluri (text normal, H1-H6)';

  @override
  String get opensGenerator =>
      'Deschide Generatorul, care scrie o serie de rânduri';

  @override
  String beforeAfterText(String before, String after) {
    return 'Înainte: \"$before\" | După: \"$after\"';
  }

  @override
  String get hide => 'Ascunde';

  @override
  String get show => 'Arată';

  @override
  String get newShortcut => 'Comandă Rapidă Nouă';

  @override
  String get toolbarNewShortcut => 'Comandă rapidă nouă';

  @override
  String get editShortcut => 'Editează Comanda Rapidă';

  @override
  String get icon => 'Pictogramă';

  @override
  String get tapToChangeIcon => 'Apasă pentru a schimba pictograma';

  @override
  String get tapToChangeIconMac => 'Fă clic pentru a schimba pictograma';

  @override
  String get selectIcon => 'Selectează Pictograma';

  @override
  String get searchIcons => 'Caută pictograme...';

  @override
  String get noIconsFound => 'Nicio pictogramă găsită';

  @override
  String get label => 'Etichetă';

  @override
  String get labelHint => 'ex., Evidențiere';

  @override
  String get insertType => 'Tip Inserare';

  @override
  String get wrapSelectedText => 'Înconjoară Textul Selectat';

  @override
  String get insertCurrentDate => 'Inserează Data Curentă';

  @override
  String get beforeDate => 'Înainte de Dată (opțional)';

  @override
  String get markdownStart => 'Început Markdown';

  @override
  String get markdownStartHint => 'ex., ==';

  @override
  String get optionalTextBeforeDate => 'Text opțional înainte de dată';

  @override
  String get afterDate => 'După Dată (opțional)';

  @override
  String get markdownEnd => 'Sfârșit Markdown';

  @override
  String get optionalTextAfterDate => 'Text opțional după dată';

  @override
  String get labelCannotBeEmpty => 'Eticheta nu poate fi goală';

  @override
  String get formHasErrors => 'Te rugăm să corectezi erorile din formular';

  @override
  String get bold => 'Îngroșat';

  @override
  String get italic => 'Italic';

  @override
  String get headers => 'Titlu';

  @override
  String get pointList => 'Listă cu Puncte';

  @override
  String get strikethrough => 'Tăiat';

  @override
  String get bulletList => 'Listă cu Buline';

  @override
  String get numberedList => 'Listă Numerotată';

  @override
  String get checkbox => 'Casetă de Bifat';

  @override
  String get quote => 'Citat';

  @override
  String get inlineCode => 'Cod în Linie';

  @override
  String get codeBlock => 'Bloc de Cod';

  @override
  String get link => 'Link';

  @override
  String get currentDate => 'Data Curentă';

  @override
  String get header1 => 'Titlu 1';

  @override
  String get header2 => 'Titlu 2';

  @override
  String get header3 => 'Titlu 3';

  @override
  String get header4 => 'Titlu 4';

  @override
  String get header5 => 'Titlu 5';

  @override
  String get header6 => 'Titlu 6';

  @override
  String get headingBodyText => 'Text normal';

  @override
  String get indentLine => 'Indentează';

  @override
  String get outdentLine => 'Reduce indentarea';

  @override
  String get shortcutHighlight => 'Evidențiere';

  @override
  String get shortcutCallout => 'Casetă de notă';

  @override
  String get shortcutCheckedCheckbox => 'Casetă Bifată';

  @override
  String get shortcutTable => 'Tabel';

  @override
  String get shortcutHorizontalRule => 'Linie Orizontală';

  @override
  String get shortcutImage => 'Imagine';

  @override
  String get shortcutGhostText => 'Text Fantomă';

  @override
  String get shortcutColorText => 'Text Colorat';

  @override
  String get shortcutColorHighlight => 'Evidențiere Colorată';

  @override
  String get shortcutMoneyAdd => 'Bani +';

  @override
  String get shortcutMoneySubtract => 'Bani -';

  @override
  String get shortcutMoneyMultiply => 'Bani ×';

  @override
  String get shortcutMoneyDivide => 'Bani ÷';

  @override
  String get shortcutMoneyStart => 'Bani Start';

  @override
  String get shortcutMoneyTotal => 'Bani Total';

  @override
  String get shortcutMoneyChange => 'Bani Variație';

  @override
  String get shortcutMoneyTarget => 'Bani Țintă';

  @override
  String get shortcutMoneyDiff => 'Bani Diferență';

  @override
  String get shortcutMoneySpan => 'Bani Interval';

  @override
  String get undo => 'Anulează';

  @override
  String get redo => 'Refă';

  @override
  String get paste => 'Lipește';

  @override
  String get decreaseFontSize => 'Micșorează Fontul';

  @override
  String get increaseFontSize => 'Mărește Fontul';

  @override
  String get dropPosition => 'Poziție de plasare';

  @override
  String shortcutButton(String label) {
    return 'Buton $label';
  }

  @override
  String get markdownSpaceWarning =>
      'Sfat: Adaugă un spațiu după sintaxa markdown (ex., \'# \' sau \'- \') pentru formatare corectă.';

  @override
  String get reorderShortcuts => 'Reordonează comenzile rapide';

  @override
  String get doneReordering => 'Gata';

  @override
  String get noSearchResults => 'Niciun rezultat găsit';

  @override
  String get searchHint => 'Tastează pentru a căuta notițe';

  @override
  String get loadingMore => 'Se încarcă mai multe...';

  @override
  String get noMoreNotes => 'Nu mai sunt notițe';

  @override
  String get sortBy => 'Sortează după';

  @override
  String get sortByUpdated => 'Ultima actualizare';

  @override
  String get sortByCreated => 'Data creării';

  @override
  String get sortByTitle => 'Titlu';

  @override
  String get sortByLabel => 'Etichetă';

  @override
  String get ascending => 'Crescător';

  @override
  String get descending => 'Descrescător';

  @override
  String get loadingContent => 'Se încarcă conținutul...';

  @override
  String get largeNoteWarning =>
      'Această notiță este foarte mare și poate dura un moment să se încarce';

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
      other: '$countString de caractere',
      few: '$countString caractere',
      one: '1 caracter',
    );
    String _temp1 = intl.Intl.pluralLogic(
      lines,
      locale: localeName,
      other: '$linesString de linii',
      few: '$linesString linii',
      one: '1 linie',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String noteChunkCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de fragmente',
      few: '$count fragmente',
      one: '1 fragment',
    );
    return '$_temp0';
  }

  @override
  String get editorHint => 'Începe să scrii…';

  @override
  String get closeSearch => 'Închide căutarea';

  @override
  String get saveStateSaved => 'Salvat';

  @override
  String get saveStateUnsaved => 'Modificări nesalvate';

  @override
  String get saveStateSaving => 'Se salvează';

  @override
  String get saveStateError => 'Nesalvat';

  @override
  String get compressedNote => 'Comprimat';

  @override
  String get searchInFolder => 'Caută în acest folder';

  @override
  String get searchAll => 'Caută în toate notițele';

  @override
  String get recentSearches => 'Căutări recente';

  @override
  String get everywhere => 'Peste tot';

  @override
  String get thisFolder => 'Acest dosar';

  @override
  String get recent => 'Recente';

  @override
  String get allNotes => 'Toate notițele';

  @override
  String get today => 'Azi';

  @override
  String get yesterday => 'Ieri';

  @override
  String get titlesSection => 'Titluri';

  @override
  String get inTextSection => 'În text';

  @override
  String get searchStillIndexing =>
      'Notițele încă se indexează — unele pot lipsi';

  @override
  String get clearSearchHistory => 'Șterge istoricul căutărilor';

  @override
  String get filterByDate => 'Filtrează după dată';

  @override
  String get fromDate => 'De la';

  @override
  String get toDate => 'Până la';

  @override
  String get applyFilter => 'Aplică filtru';

  @override
  String get clearFilter => 'Șterge filtru';

  @override
  String matchesFound(int count) {
    return '$count potriviri găsite';
  }

  @override
  String get autoSaving => 'Se salvează automat...';

  @override
  String get changesSaved => 'Modificări salvate';

  @override
  String get unsavedChanges => 'Modificări nesalvate';

  @override
  String get discardChanges => 'Renunță la modificări';

  @override
  String get keepEditing => 'Continuă editarea';

  @override
  String get virtualScrollEnabled =>
      'Derulare virtuală activată pentru conținut mare';

  @override
  String lineCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de linii',
      few: '$count linii',
      one: '1 linie',
    );
    return '$_temp0';
  }

  @override
  String get emptyFoldersHint => 'Se pare că ai putea dori să creezi un folder';

  @override
  String get emptyNotesHint => 'Scrie prima ta notiță';

  @override
  String get createFromBarBelow => 'Folosește bara de jos pentru a adăuga';

  @override
  String get noNoteOpen => 'Nicio notiță deschisă';

  @override
  String get refreshList => 'Reîmprospătează';

  @override
  String get showSubfolders => 'Afișează subdosarele';

  @override
  String get hideSubfolders => 'Ascunde subdosarele';

  @override
  String get newFolder => 'Folder nou';

  @override
  String folderCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de foldere',
      few: '$count foldere',
      one: '1 folder',
      zero: 'Niciun folder',
    );
    return '$_temp0';
  }

  @override
  String noteCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de notițe',
      few: '$count notițe',
      one: '1 notiță',
      zero: 'Nicio notiță',
    );
    return '$_temp0';
  }

  @override
  String noteCountOrMore(int count) {
    return '$count+ de notițe';
  }

  @override
  String notesInAllFolders(String notes) {
    return '$notes în toate folderele';
  }

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selectate',
      few: '$count selectate',
      one: '1 selectat',
    );
    return '$_temp0';
  }

  @override
  String get clickRowsToSelect => 'Fă clic pe rânduri pentru a le selecta';

  @override
  String get clearSelection => 'Anulează selecția';

  @override
  String folderAndNoteCount(String folders, String notes) {
    return '$folders, $notes';
  }

  @override
  String charactersCount(int current, int max) {
    return '$current/$max caractere';
  }

  @override
  String get settings => 'Setări';

  @override
  String get databaseSettings => 'Bază de Date';

  @override
  String get about => 'Despre';

  @override
  String get databaseLocation => 'Locația Bazei de Date';

  @override
  String get copyPath => 'Copiază Calea';

  @override
  String get openInFinder => 'Deschide Folderul';

  @override
  String get databaseStats => 'Statistici';

  @override
  String get size => 'Dimensiune';

  @override
  String get lastModified => 'Ultima Modificare';

  @override
  String get maintenance => 'Întreținere';

  @override
  String get maintenanceDesc =>
      'Rulează SQLite VACUUM pentru a recupera spațiul nefolosit din notițele și folderele șterse. Aceasta reconstruiește fișierul bazei de date, defragmentează datele și poate reduce semnificativ dimensiunea fișierului după ștergerea unor cantități mari de conținut.';

  @override
  String get optimizeDatabase => 'Optimizează Baza de Date';

  @override
  String get dangerZone => 'Zonă Periculoasă';

  @override
  String get dangerZoneDesc =>
      'Aceste acțiuni sunt ireversibile. Toate notițele și folderele tale vor fi șterse permanent.';

  @override
  String get deleteAllData => 'Șterge Toate Datele';

  @override
  String get pathCopied => 'Calea a fost copiată în clipboard';

  @override
  String get notSupportedOnPlatform => 'Nu este suportat pe această platformă';

  @override
  String get errorOpeningFolder => 'Eroare la deschiderea folderului';

  @override
  String get optimizing => 'Se optimizează baza de date...';

  @override
  String optimizeFreed(String size) {
    return 'S-au eliberat $size';
  }

  @override
  String get optimizeAlreadyCompact => 'Deja compactă';

  @override
  String get deleteConfirmation =>
      'Această acțiune nu poate fi anulată. Toate notițele, folderele și datele tale vor fi șterse permanent. Ești absolut sigur?';

  @override
  String get deleteNotImplemented =>
      'Funcția de ștergere nu este implementată încă din motive de siguranță';

  @override
  String get deletingData => 'Se șterg toate datele...';

  @override
  String get dataDeleted => 'Date Șterse';

  @override
  String get restartRequiredAfterDeletion =>
      'Toate datele au fost șterse. Te rugăm să repornești aplicația pentru a continua.';

  @override
  String get restartRequiredAfterRename =>
      'Baza de date a fost redenumită. Te rugăm să repornești aplicația pentru a continua.';

  @override
  String get exitApp => 'Închide Aplicația';

  @override
  String get errorDeletingData => 'Eroare la ștergerea datelor';

  @override
  String get shareDatabase => 'Partajează Baza de Date';

  @override
  String get shareDatabaseDesc =>
      'Exportă și partajează fișierul bazei de date prin email, aplicații de mesagerie sau stocare cloud pentru backup.';

  @override
  String get preparingShare => 'Se pregătește partajarea...';

  @override
  String get shareError => 'Eroare la partajarea bazei de date';

  @override
  String get databaseNotFound => 'Fișierul bazei de date nu a fost găsit';

  @override
  String get renameNote => 'Redenumește notița';

  @override
  String get enterNewName => 'Introdu noul nume';

  @override
  String get sortByCustom => 'Ordine Personalizată';

  @override
  String get quickSort => 'Sortare Rapidă';

  @override
  String get sortItems => 'Sortează Elementele';

  @override
  String get sortFolders => 'Sortează Folderele';

  @override
  String get sortNotes => 'Sortează Notițele';

  @override
  String get sortByName => 'După Nume';

  @override
  String get moveUp => 'Mută Sus';

  @override
  String get moveDown => 'Mută Jos';

  @override
  String get folderSwipeGesture =>
      'Glisare pentru a deschide meniul în foldere';

  @override
  String get folderSwipeGestureDesc =>
      'Glisează de la marginea stângă pentru a deschide meniul de navigare când navighezi în foldere';

  @override
  String get noteSwipeGesture => 'Glisare pentru a deschide meniul în notițe';

  @override
  String get noteSwipeGestureDesc =>
      'Glisează de la marginea stângă pentru a deschide meniul de navigare când editezi notițe';

  @override
  String get feedbackSection => 'Feedback și confirmare';

  @override
  String get hapticFeedback => 'Feedback haptic';

  @override
  String get hapticFeedbackDesc =>
      'Vibrează la interacțiuni precum comutarea comutatoarelor';

  @override
  String get confirmDelete => 'Confirmă înainte de ștergere';

  @override
  String get confirmDeleteDesc =>
      'Afișează dialogul de confirmare înainte de ștergerea notițelor sau folderelor';

  @override
  String get autoSaveSection => 'Auto-salvare';

  @override
  String get autoSave => 'Auto-salvare notițe';

  @override
  String get autoSaveDesc =>
      'Salvează în timp ce scrii. Oprit, o notiță se salvează când o părăsești sau când aplicația trece în fundal.';

  @override
  String get autoSaveInterval => 'Interval auto-salvare';

  @override
  String autoSaveIntervalDesc(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Salvează $seconds de secunde după ultima modificare',
      few: 'Salvează $seconds secunde după ultima modificare',
      one: 'Salvează o secundă după ultima modificare',
    );
    return '$_temp0';
  }

  @override
  String autoSaveSeconds(int count) {
    return '$count s';
  }

  @override
  String get startupSection => 'Pornire';

  @override
  String get restoreLocation => 'Redeschide ultimul ecran';

  @override
  String get restoreLocationDesc => 'Ce deschide ANTA la pornire';

  @override
  String get restoreLocationOff => 'Dezactivat';

  @override
  String get restoreLocationNotes => 'Foldere și notițe';

  @override
  String get restoreLocationEverything => 'Tot';

  @override
  String get restoreLocationKeywords =>
      'pornire, reluare, memorare, ultimul, ecran';

  @override
  String get displaySection => 'Foldere și notițe';

  @override
  String get showNotePreview => 'Arată previzualizarea notiței';

  @override
  String get showNotePreviewDesc =>
      'Afișează o previzualizare a conținutului notiței în listă';

  @override
  String get showStatsBar => 'Arată bara de statistici';

  @override
  String get showStatsBarDesc =>
      'Afișează numărul de caractere și linii în editor';

  @override
  String get resetToDefaults => 'Resetează la valorile implicite';

  @override
  String get resetToDefaultsConfirm =>
      'Ești sigur că vrei să resetezi toate setările la valorile implicite?';

  @override
  String get settingsReset => 'Setările au fost resetate la valorile implicite';

  @override
  String get settingsResetFailed => 'Setările nu au putut fi resetate';

  @override
  String get shareNote => 'Trimite o copie';

  @override
  String get shareFolder => 'Trimite o copie';

  @override
  String shareGoneFolder(String name) {
    return '$name nu mai partajează acest dosar.';
  }

  @override
  String shareOnlyPartnerChanges(String name) {
    return 'Doar $name poate modifica asta.';
  }

  @override
  String shareThroughFolder(String folder) {
    return 'Activ pentru tot ce este în $folder';
  }

  @override
  String shareMovedIn(String moved, String name) {
    return '$moved · acum se partajează cu $name';
  }

  @override
  String shareMovedOut(String moved) {
    return '$moved · nu se mai partajează';
  }

  @override
  String get pickShareConfirm => 'Partajează';

  @override
  String get pickCopyConfirm => 'Copiază aici';

  @override
  String get exportingFolder => 'Se exportă folderul...';

  @override
  String get folderExportError => 'Eroare la exportul folderului';

  @override
  String get importingFile => 'Se importă...';

  @override
  String get importFileError => 'Eroare la import';

  @override
  String get importNoteOrFolder => 'Importă';

  @override
  String importedSummary(int folders, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$folders de foldere',
      few: '$folders foldere',
      one: '1 folder',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes de notițe',
      few: '$notes notițe',
      one: '1 notiță',
    );
    return 'Importat: $_temp0, $_temp1';
  }

  @override
  String get shareSelected => 'Trimite o copie';

  @override
  String get exportingSelection => 'Se exportă selecția...';

  @override
  String get selectionExportError => 'Eroare la exportul selecției';

  @override
  String get noteOptions => 'Opțiuni Notiță';

  @override
  String get exportingNote => 'Se exportă notița...';

  @override
  String get noteExportError => 'Eroare la exportul notiței';

  @override
  String get chooseExportFormat => 'Alege Formatul de Export';

  @override
  String get exportAsMarkdown => 'Markdown (.md)';

  @override
  String get exportAsJson => 'JSON (.json)';

  @override
  String get exportAsText => 'Text Simplu (.txt)';

  @override
  String get activeDatabaseSection => 'Baza de Date Activă';

  @override
  String get activeDatabaseDesc =>
      'Selectează ce bază de date să folosești. Crearea sau schimbarea bazelor de date va reporni aplicația.';

  @override
  String get selectDatabase => 'Selectează Baza de Date';

  @override
  String currentDatabase(String name) {
    return 'Curentă: $name';
  }

  @override
  String get createNewDatabase => 'Crează Bază de Date Nouă';

  @override
  String get newDatabaseName => 'Nume Bază de Date';

  @override
  String get enterDatabaseName => 'Introdu numele bazei de date';

  @override
  String get invalidDatabaseName =>
      'Nume invalid. Folosește doar litere, cifre, underscores și cratime (maxim 50 caractere).';

  @override
  String get databaseExists => 'O bază de date cu acest nume există deja.';

  @override
  String get creatingDatabase => 'Se crează baza de date...';

  @override
  String get databaseCreated => 'Baza de date a fost creată cu succes';

  @override
  String get importDatabase => 'Importă baza de date';

  @override
  String get importingDatabase => 'Se importă baza de date...';

  @override
  String get databaseImported => 'Baza de date a fost importată cu succes';

  @override
  String get invalidDatabaseFile =>
      'Acest fișier nu este o bază de date validă.';

  @override
  String get checkingDatabaseFile => 'Se verifică fișierul...';

  @override
  String get databaseImportCorrupt =>
      'Acest fișier de bază de date este deteriorat și nu poate fi importat.';

  @override
  String get databaseImportNotAnta =>
      'Acest fișier nu este o bază de date ANTA.';

  @override
  String get databaseImportTooNew =>
      'Această bază de date provine dintr-o versiune mai nouă a ANTA. Actualizează aplicația pentru a o importa.';

  @override
  String get renameDatabase => 'Redenumește Baza de Date';

  @override
  String get renamingDatabase => 'Se redenumește baza de date...';

  @override
  String get databaseRenamed => 'Baza de date a fost redenumită cu succes';

  @override
  String get switchingDatabase => 'Se schimbă baza de date...';

  @override
  String get availableDatabases => 'Baze de Date Disponibile';

  @override
  String get noDatabases => 'Nicio bază de date găsită';

  @override
  String get databaseOptions => 'Opțiuni Bază de Date';

  @override
  String get switchTo => 'Comută la această bază de date';

  @override
  String databaseSwitchConfirm(String name) {
    return 'Treci la $name? ANTA repornește pe ea.';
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
  String get unknownValue => 'Necunoscut';

  @override
  String get databasePathError => 'Calea de stocare nu a putut fi citită';

  @override
  String get databaseCreateFailed => 'Baza de date nu a putut fi creată';

  @override
  String get databaseRenameFailed => 'Baza de date nu a putut fi redenumită';

  @override
  String get databaseDeleteFailed => 'Baza de date nu a putut fi ștearsă';

  @override
  String get databaseSwitchFailed => 'Baza de date nu a putut fi schimbată';

  @override
  String get databaseOptimizeFailed => 'Baza de date nu a putut fi optimizată';

  @override
  String databaseReclaimable(String size) {
    return 'Spațiu recuperabil: $size';
  }

  @override
  String get databaseReclaimableUnknown => 'Spațiu recuperabil necunoscut';

  @override
  String get launchUpdatingData => 'Se actualizează datele…';

  @override
  String get launchOpeningData => 'Se deschid datele…';

  @override
  String get launchOpenFailed => 'Datele nu au putut fi deschise';

  @override
  String get launchOpenFailedNext =>
      'Încearcă din nou sau repornește aplicația. Dacă se repetă, eliberează spațiu de stocare.';

  @override
  String deleteDatabaseConfirm(String name) {
    return 'Ești sigur că vrei să ștergi baza de date \"$name\"? Această acțiune nu poate fi anulată.';
  }

  @override
  String get cannotDeleteActive =>
      'Nu poți șterge baza de date activă curent. Te rugăm să comuți la altă bază de date mai întâi.';

  @override
  String get databaseDeleted => 'Baza de date a fost ștearsă';

  @override
  String get restartRequiredNewDatabase =>
      'Te rugăm să repornești aplicația pentru a folosi noua bază de date.';

  @override
  String get findInNote => 'Găsește în notiță';

  @override
  String get clearSearch => 'Șterge căutarea';

  @override
  String get jumpToMatch => 'Sari la potrivire';

  @override
  String get goToMatchNumber => 'Mergi la potrivire';

  @override
  String get matchNumberHint => 'Nr. potrivire';

  @override
  String matchNumberRange(int min, int max) {
    return '$min–$max';
  }

  @override
  String enterMatchNumber(int min, int max) {
    return 'Introdu un număr între $min și $max';
  }

  @override
  String get typeMatchNumber => 'Scrie numărul potrivirii';

  @override
  String matchesForQuery(String query) {
    return 'Potriviri pentru „$query”';
  }

  @override
  String matchPosition(int current, int total) {
    return 'Potrivirea $current din $total';
  }

  @override
  String matchCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de potriviri',
      few: '$count potriviri',
      one: '1 potrivire',
    );
    return '$_temp0';
  }

  @override
  String matchAtLine(int line) {
    return 'Linia $line';
  }

  @override
  String get wrappedToFirstMatch => 'S-a revenit la prima potrivire';

  @override
  String get wrappedToLastMatch => 'S-a revenit la ultima potrivire';

  @override
  String get replaceWith => 'Înlocuiește cu';

  @override
  String get replaceOne => 'Înlocuiește';

  @override
  String get replaceAll => 'Toate';

  @override
  String get replaceAllMatches => 'Înlocuiește toate';

  @override
  String replacedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count potriviri înlocuite',
      one: '1 potrivire înlocuită',
    );
    return '$_temp0';
  }

  @override
  String get matchCase => 'Potrivire majuscule';

  @override
  String get wholeWord => 'Cuvânt întreg';

  @override
  String get useRegex => 'Folosește regex';

  @override
  String get findAndReplace => 'Găsește și Înlocuiește';

  @override
  String get options => 'Opțiuni';

  @override
  String get previous => 'Anterior';

  @override
  String get next => 'Următor';

  @override
  String get close => 'Închide';

  @override
  String get dateFormatSettings => 'Format Dată';

  @override
  String get selectDateFormat => 'Alege cum vor fi afișate datele:';

  @override
  String get longPressToChangeFormat => 'Apasă lung pentru a schimba formatul';

  @override
  String get languageSettings => 'Limbă';

  @override
  String get languageSettingsDesc => 'Schimbă limba de afișare a aplicației';

  @override
  String get selectLanguage => 'Selectează Limba';

  @override
  String get english => 'Engleză';

  @override
  String get german => 'Germană';

  @override
  String get romanian => 'Română';

  @override
  String get systemDefault => 'Implicit Sistem';

  @override
  String get themeSettings => 'Aspect';

  @override
  String get themeSettingsDesc => 'Luminos, întunecat sau ca telefonul';

  @override
  String get selectTheme => 'Selectează Tema';

  @override
  String get lightTheme => 'Luminos';

  @override
  String get darkTheme => 'Întunecat';

  @override
  String get systemTheme => 'Sistem';

  @override
  String get restartRequiredTitle => 'Repornire necesară';

  @override
  String get searchSection => 'Căutare';

  @override
  String get searchCursorBehavior => 'Navigare căutare';

  @override
  String get searchCursorBehaviorDesc =>
      'Unde să poziționeze cursorul când navighezi la o potrivire';

  @override
  String get cursorAtStart => 'Înainte';

  @override
  String get cursorAtEnd => 'După';

  @override
  String get selectMatch => 'Selectează';

  @override
  String get searching => 'Se caută...';

  @override
  String get editorSection => 'Editor';

  @override
  String get liveMarkdownRendering => 'Redare Markdown Live';

  @override
  String get liveMarkdownRenderingDesc =>
      'Afișează titlurile, listele, casetele de bifat și stilurile de text direct în timpul editării';

  @override
  String get showLineNumbers => 'Numere de Linie';

  @override
  String get showLineNumbersDesc =>
      'Afișează numerele liniilor în partea stângă a editorului';

  @override
  String get wordWrap => 'Împachetare Text';

  @override
  String get wordWrapDesc =>
      'Împachetează liniile lungi pentru a încăpea în lățimea editorului';

  @override
  String get showCursorLine => 'Evidențiază Linia Curentă';

  @override
  String get showCursorLineDesc =>
      'Evidențiază linia unde este poziționat cursorul';

  @override
  String get autoBreakLongLines => 'Împarte automat liniile lungi';

  @override
  String get autoBreakLongLinesDesc =>
      'Împarte automat liniile lungi la lipirea textului.';

  @override
  String get previewWhenKeyboardHidden =>
      'Previzualizare când tastatura e ascunsă';

  @override
  String get previewWhenKeyboardHiddenDesc =>
      'Afișează previzualizarea markdown randată când tastatura este ascunsă. Editorul apare când atingi pentru a scrie.';

  @override
  String get scrollCursorOnKeyboard => 'Derulează cursorul la tastatură';

  @override
  String get scrollCursorOnKeyboardDesc =>
      'Derulează automat pentru a menține cursorul vizibil când apare tastatura.';

  @override
  String linesFormatted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de linii lungi au fost formatate',
      few: '$count linii lungi au fost formatate',
      one: '1 linie lungă a fost formatată',
    );
    return '$_temp0';
  }

  @override
  String get deprecatedSection => 'Funcții învechite';

  @override
  String get deprecatedSectionIntro =>
      'Păstrate pentru cei care le folosesc deja. Dezactivate implicit și pot fi eliminate într-o versiune viitoare.';

  @override
  String get previewModeEnabled => 'Mod previzualizare';

  @override
  String get previewModeEnabledDesc =>
      'Readuce previzualizarea randată separată și butonul cu ochi. Editorul randează deja markdown pe măsură ce scrii.';

  @override
  String get previewModeKeywords => 'previzualizare, randare, ochi, învechit';

  @override
  String get showPreviewScrollbar => 'Bară de Derulare Previzualizare';

  @override
  String get showPreviewScrollbarDesc =>
      'Afișează o bară de derulare interactivă în modul previzualizare (experimental)';

  @override
  String get previewLinesPerChunk => 'Linii per Bucată';

  @override
  String previewLinesPerChunkDesc(int count) {
    return '$count linii per bucată (mai mare = performanță mai bună, mai mic = derulare căutare mai precisă)';
  }

  @override
  String get calendarSection => 'Sărbători';

  @override
  String get calendarSettings => 'Setări calendar';

  @override
  String get holidayProfileDesc =>
      'Sărbătorile legale afișate în calendar; folosite și de repetările în zile lucrătoare';

  @override
  String get calendarSettingsPagesSection => 'Alte setări';

  @override
  String get deleteAllEventsFailed => 'Evenimentele nu au putut fi șterse';

  @override
  String get appGroupLabel => 'Aplicație';

  @override
  String get calendarMaxDayBars => 'Numărul maxim de bare pe zi';

  @override
  String calendarMaxDayBarsDesc(int count) {
    return 'Afișează până la $count bare pe zi. Restul categoriilor sunt grupate într-un indicator +N.';
  }

  @override
  String get calendarAppearanceSection => 'Aspect';

  @override
  String get calendarAppearanceDesc =>
      'Previzualizează și ajustează aspectul grilei';

  @override
  String get calendarAppearanceDayCellSection => 'Celula zilei';

  @override
  String get calendarAppearanceMarkersSection => 'Marcaje';

  @override
  String get calendarAppearanceRailSection => 'Bara zilei';

  @override
  String get calendarAppearanceWeekSection => 'Săptămână';

  @override
  String get calendarAppearanceColorSection => 'Culoare';

  @override
  String get calendarAppearanceLabelsSection => 'Etichete rânduri';

  @override
  String get calendarTodayStyleTitle => 'Evidențierea zilei de azi';

  @override
  String get todayStyleTonal => 'Estompat';

  @override
  String get todayStyleRing => 'Inel';

  @override
  String get todayStyleFilled => 'Plin';

  @override
  String get calendarAccentColor => 'Culoarea de evidențiere';

  @override
  String get calendarAccentColorDesc =>
      'Colorează ziua de azi și ziua selectată';

  @override
  String get calendarAccentThemeDefault => 'Culoarea temei';

  @override
  String get calendarMarkerStyleTitle => 'Marcaje evenimente';

  @override
  String get markerStyleBars => 'Bare';

  @override
  String get markerStyleDots => 'Puncte';

  @override
  String get calendarDayRailStyleTitle => 'Bara zilei';

  @override
  String get calendarDayRailStyleDesc =>
      'O bară verticală în stânga fiecărei zile, câte un semn pentru fiecare angajament urmărit — ca o zi cu trei să nu mai arate ca una singură. Evenimentele din bară ies din marcajele de jos.';

  @override
  String get dayRailStyleNone => 'Oprită';

  @override
  String get dayRailStyleLine => 'Linii';

  @override
  String get dayRailStyleDot => 'Puncte';

  @override
  String get calendarMaxDayRailMarks => 'Numărul maxim de semne pe zi';

  @override
  String calendarMaxDayRailMarksDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Afișează până la $count de semne pe zi. Restul sunt grupate într-un semn neutru.',
      few:
          'Afișează până la $count semne pe zi. Restul sunt grupate într-un semn neutru.',
      one: 'Afișează un semn pe zi. Restul sunt grupate într-un semn neutru.',
    );
    return '$_temp0';
  }

  @override
  String get calendarDayRailBasePositionTitle => 'Jumătatea de post a barei';

  @override
  String get calendarDayRailBasePositionDesc =>
      'Într-o zi cu amândouă, bara se împarte în două jumătăți egale — semnele tale și postul. Aici alegi ce capăt îi revine postului.';

  @override
  String get dayRailBasePositionTop => 'Sus';

  @override
  String get dayRailBasePositionBottom => 'Jos';

  @override
  String get calendarHighlightWeekends => 'Colorează weekendurile';

  @override
  String get calendarHighlightWeekendsDesc =>
      'Afișează sâmbăta și duminica într-o culoare distinctă';

  @override
  String get calendarShowWeekNumbers => 'Numerele săptămânilor';

  @override
  String get calendarShowWeekNumbersDesc =>
      'Afișează numărul săptămânii în marginea stângă';

  @override
  String get calendarFilteringSection => 'Filtrare';

  @override
  String get calendarShowFilterChips => 'Etichete de filtrare';

  @override
  String get calendarShowFilterChipsDesc =>
      'Afișează filtrele active pe un rând deasupra grilei';

  @override
  String get calendarSavedFilterChipRows => 'Rânduri de filtre rapide';

  @override
  String calendarSavedFilterChipRowsDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Cel mult $count de rânduri de etichete cu filtre salvate, sus în Filtre',
      few:
          'Cel mult $count rânduri de etichete cu filtre salvate, sus în Filtre',
      one: 'Cel mult un rând de etichete cu filtre salvate, sus în Filtre',
      zero: 'Nicio etichetă de filtru salvat sus în Filtre',
    );
    return '$_temp0';
  }

  @override
  String publicHolidayObserved(String name) {
    return '$name (zi compensatorie)';
  }

  @override
  String get calendarShowRecurrenceLabels => 'Repetarea în rânduri';

  @override
  String get calendarShowRecurrenceLabelsDesc =>
      'Menționează tiparul de repetare (Zilnic, Săptămânal…) în rândurile evenimentelor';

  @override
  String get calendarMissedDisplayTitle => 'Zile ratate';

  @override
  String get calendarMissedDisplayDesc =>
      'Cum apar în calendar zilele ratate ale unui eveniment urmărit';

  @override
  String get calendarMissedDisplayFaded => 'Estompat';

  @override
  String get calendarMissedDisplayHidden => 'Ascuns';

  @override
  String get eventSkipOccurrence => 'Sari peste ziua asta';

  @override
  String get eventOccurrenceSkipped => 'Apariție anulată';

  @override
  String get eventSkippedDays => 'Zile sărite';

  @override
  String eventSkippedDaysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile sărite',
      few: '$count zile sărite',
      one: 'o zi sărită',
    );
    return '$_temp0';
  }

  @override
  String get eventNoSkippedDays => 'Niciuna';

  @override
  String get eventAlertAtStart => 'La început';

  @override
  String eventAlertMinutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cu $count de min înainte',
      few: 'Cu $count min înainte',
      one: 'Cu 1 min înainte',
    );
    return '$_temp0';
  }

  @override
  String eventAlertHoursBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cu $count de ore înainte',
      few: 'Cu $count ore înainte',
      one: 'Cu 1 oră înainte',
    );
    return '$_temp0';
  }

  @override
  String eventAlertDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cu $count de zile înainte',
      few: 'Cu $count zile înainte',
      one: 'Cu o zi înainte',
    );
    return '$_temp0';
  }

  @override
  String eventAlertAllDayOnDay(String time) {
    return 'În ziua respectivă, $time';
  }

  @override
  String eventAlertAllDayDayBefore(String time) {
    return 'Cu o zi înainte, $time';
  }

  @override
  String eventAlertAllDayDaysBefore(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cu $count de zile înainte, $time',
      few: 'Cu $count zile înainte, $time',
      one: 'Cu o zi înainte, $time',
    );
    return '$_temp0';
  }

  @override
  String get eventTemplates => 'Șabloane de evenimente';

  @override
  String get eventTemplatesDesc =>
      'Șabloane reutilizabile — categorie, program, culoare și detalii precompletate';

  @override
  String get createTemplate => 'Șablon nou';

  @override
  String get editTemplate => 'Editează șablonul';

  @override
  String get templateName => 'Numele șablonului';

  @override
  String get saveAsTemplate => 'Salvează ca șablon';

  @override
  String get templateSaved => 'Șablon salvat';

  @override
  String get deleteTemplate => 'Șterge șablonul';

  @override
  String deleteTemplateConfirm(String name) {
    return 'Ștergi „$name\"? Evenimentele deja create rămân neschimbate.';
  }

  @override
  String get templateDeleted => 'Șablon șters';

  @override
  String get addFromTemplate => 'Adaugă din șablon';

  @override
  String get templateBlankEvent => 'Eveniment gol';

  @override
  String get quickAlarmRow => 'Alarmă…';

  @override
  String get quickAlarmTitle => 'Alarmă rapidă';

  @override
  String get quickAlarmName => 'Alarmă';

  @override
  String get quickAlarmPickTime => 'Schimbă ora';

  @override
  String get quickAlarmIn20Min => 'În 20 min';

  @override
  String get quickAlarmIn1Hour => 'Într-o oră';

  @override
  String quickAlarmTonight(String time) {
    return 'Diseară $time';
  }

  @override
  String quickAlarmSet(String title, String time) {
    return '$title setată pentru $time';
  }

  @override
  String quickAlarmSetOn(String title, String time, String day) {
    return '$title setată pentru $time, $day';
  }

  @override
  String eventCreatedFromTemplate(String title) {
    return 'Adăugat: $title';
  }

  @override
  String eventCreatedFromTemplateOn(String title, String date) {
    return 'Adăugat: $title — prima dată pe $date';
  }

  @override
  String get noEventTemplates => 'Niciun șablon încă';

  @override
  String get noEventTemplatesDesc =>
      'Salvează un eveniment ca șablon ca să-i refolosești detaliile mai târziu.';

  @override
  String eventAdherenceSummary(int attended, int total, int days) {
    return '$attended/$total prezențe · ultimele $days zile';
  }

  @override
  String eventAdherenceStreak(int count, int best) {
    return 'Serie $count · record $best';
  }

  @override
  String get calendarEventTintTitle => 'Colorează zilele după eveniment';

  @override
  String get calendarEventTintDesc =>
      'Colorează fiecare zi cu culoarea evenimentului principal. Mai intens înseamnă prioritate mai mare.';

  @override
  String get calendarTintConflictTitle => 'În zilele de post';

  @override
  String get calendarTintConflictDesc =>
      'Ce culoare câștigă când o zi are și eveniment, și post';

  @override
  String get calendarTintConflictEvent => 'Eveniment';

  @override
  String get calendarTintConflictFasting => 'Post';

  @override
  String get calendarTintConflictBoth => 'Ambele';

  @override
  String get calendarCellStyleTitle => 'Stilul celulelor';

  @override
  String get calendarCellStyleDesc =>
      'Cum umple culoarea unui eveniment celula zilei. Fiecare temă își păstrează propria alegere.';

  @override
  String get calendarCellStyleLight => 'Deschisă';

  @override
  String get calendarCellStyleDark => 'Închisă';

  @override
  String get calendarCellStyleSolid => 'Plin';

  @override
  String get calendarCellStyleFade => 'Degrade';

  @override
  String get calendarCellStyleOutline => 'Contur';

  @override
  String get calendarWeekStartTitle => 'Săptămâna începe';

  @override
  String daySummaryEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de intrări',
      few: '$count intrări',
      one: '1 intrare',
    );
    return '$_temp0';
  }

  @override
  String get dateOffset => 'Offset Dată';

  @override
  String get dateOffsetDescription =>
      'Deplasează data înainte sau înapoi față de azi';

  @override
  String get days => 'Zile';

  @override
  String get monthsLabel => 'Luni';

  @override
  String get yearsLabel => 'Ani';

  @override
  String get repeatSettings => 'Repetare';

  @override
  String get repeatDescription =>
      'Inserează această scurtătură de mai multe ori';

  @override
  String get repeatCount => 'Număr repetări';

  @override
  String get separator => 'Separator';

  @override
  String get newLine => 'Linie nouă';

  @override
  String get noSeparator => 'Niciunul';

  @override
  String get space => 'Spațiu';

  @override
  String get nbspSpace => 'Neîntrerupt';

  @override
  String get blankLine => 'Linie goală';

  @override
  String get comma => 'Virgulă';

  @override
  String get pipe => 'Bară';

  @override
  String get incrementDateOnRepeat => 'Incrementează data la repetare';

  @override
  String get incrementByEachRepeat => 'Incrementare pentru fiecare repetare:';

  @override
  String get advancedOptions => 'Opțiuni Avansate';

  @override
  String get advancedOptionsDescription => 'Offset dată, repetare și altele';

  @override
  String get repeatWrapperText => 'Text de încadrare';

  @override
  String get repeatWrapperTextDesc =>
      'Text inserat înainte/după toate elementele repetate';

  @override
  String get beforeAllRepeats => 'Înainte de toate';

  @override
  String get beforeAllRepeatsHint => 'ex. ## Săptămâna 1\\n';

  @override
  String get afterAllRepeats => 'După toate';

  @override
  String get afterAllRepeatsHint => 'ex. \\n---';

  @override
  String get developerOptions => 'Opțiuni dezvoltator';

  @override
  String get developerOptionsDesc => 'Instrumente de depanare și diagnosticare';

  @override
  String get developerOptionsWarning =>
      'Aceste opțiuni sunt doar pentru depanare. Activarea lor poate afecta performanța aplicației.';

  @override
  String get developerOptionsReset =>
      'Opțiunile de dezvoltator au fost resetate la valorile implicite';

  @override
  String get developerOptionsResetConfirm =>
      'Resetezi toate opțiunile pentru dezvoltatori? Asta blochează și modul dezvoltator.';

  @override
  String get developerModeUnlocked => 'Mod dezvoltator deblocat!';

  @override
  String get lockDeveloperMode => 'Blochează modul dezvoltator';

  @override
  String get developerModeLocked => 'Mod dezvoltator blocat';

  @override
  String get visualizationDebug => 'Vizualizare / Depanare';

  @override
  String get colorMarkdownBlocks => 'Colorează blocurile Markdown';

  @override
  String get colorMarkdownBlocksDesc =>
      'Afișează culori diferite pentru titluri, cod, liste etc.';

  @override
  String get showBlockBoundaries => 'Afișează limitele blocurilor';

  @override
  String get showBlockBoundariesDesc =>
      'Desenează contururi în jurul fiecărui element analizat';

  @override
  String get showWhitespace => 'Afișează spațiile albe';

  @override
  String get showWhitespaceDesc =>
      'Vizualizează spațiile, taburile și liniile noi';

  @override
  String get showAddButtonTrace => 'Urmărește butonul de adăugare din calendar';

  @override
  String get showAddButtonTraceDesc =>
      'Afișează ultimul eveniment de derulare la care a reacționat butonul de adăugare și dacă s-a extins sau s-a restrâns';

  @override
  String get performanceMonitoring => 'Monitorizarea performanței';

  @override
  String get showRenderTime => 'Afișează timpul de randare';

  @override
  String get showRenderTimeDesc =>
      'Afișează cât durează randarea previzualizării';

  @override
  String get showFpsCounter => 'Afișează contorul FPS';

  @override
  String get showFpsCounterDesc =>
      'Monitorizează performanța derulării și animațiilor';

  @override
  String get showChunkIndicators => 'Afișează indicatorii de fragmente';

  @override
  String get showChunkIndicatorsDesc =>
      'Evidențiază ce fragmente sunt încărcate în previzualizare';

  @override
  String get showRepaintRainbow => 'Afișează Repaint Rainbow';

  @override
  String get showRepaintRainbowDesc =>
      'Colorează widgeturile când se redesenează (depanare Flutter)';

  @override
  String get editorDebug => 'Depanare editor';

  @override
  String get showCursorInfo => 'Afișează informații despre cursor';

  @override
  String get showCursorInfoDesc =>
      'Afișează linia, coloana și poziția caracterului';

  @override
  String get showSelectionDetails => 'Afișează detaliile selecției';

  @override
  String get showSelectionDetailsDesc =>
      'Afișează pozițiile de început, sfârșit și lungimea';

  @override
  String get logParserEvents => 'Înregistrează evenimentele parserului';

  @override
  String get logParserEventsDesc =>
      'Trimite informațiile de analiză în consola de depanare';

  @override
  String get storageData => 'Stocare / Date';

  @override
  String get showNoteSize => 'Afișează dimensiunea notiței';

  @override
  String get showNoteSizeDesc => 'Afișează dimensiunea conținutului în octeți';

  @override
  String get showDatabaseStats => 'Afișează statisticile bazei de date';

  @override
  String get showDatabaseStatsDesc =>
      'Numărul de interogări și informații despre cache';

  @override
  String get saveStatusSaved => 'Salvat';

  @override
  String get saveStatusUnsaved => 'Nesalvat';

  @override
  String get saveStatusSaving => 'Se salvează…';

  @override
  String get saveStatusError => 'Salvare eșuată';

  @override
  String get noteKeptOpenUnsaved =>
      'Notița nu a putut fi salvată, așa că rămâne deschisă';

  @override
  String get noteTextKeptAsNew => 'Textul tău a fost păstrat ca notiță nouă';

  @override
  String get quitUnsavedTitle => 'Nu s-a salvat tot';

  @override
  String get quitUnsavedBody =>
      'O parte din text nu a putut fi salvată. Dacă ieși acum, se pierde.';

  @override
  String get quitAnyway => 'Ieși oricum';

  @override
  String get toolbarLayout => 'Aspect bară de instrumente';

  @override
  String get shortcuts => 'Scurtături';

  @override
  String get utilities => 'Utilități';

  @override
  String get splitToolbar => 'Împarte bara de instrumente';

  @override
  String get pinUndoRedo => 'Fixează Anulează și Refă';

  @override
  String get utilityButtons => 'Butoane utilitare';

  @override
  String get utilityButtonsHint =>
      'Comutați vizibilitatea și trageți pentru a reordona';

  @override
  String get markdownBars => 'Bare Markdown';

  @override
  String get activeBar => 'Bara Activă';

  @override
  String get editingBar => 'Editare Bară';

  @override
  String get addBar => 'Adaugă Bară';

  @override
  String get deleteBar => 'Șterge Bara';

  @override
  String get deleteBarConfirm =>
      'Sigur doriți să ștergeți această bară? Notele care o folosesc vor folosi bara activă globală.';

  @override
  String get renameBar => 'Redenumire Bară';

  @override
  String get duplicateBar => 'Duplicare Bară';

  @override
  String get barName => 'Nume Bară';

  @override
  String get defaultBar => 'Implicit';

  @override
  String get switchBar => 'Schimbă Bara';

  @override
  String get searchBars => 'Caută bare...';

  @override
  String get noMatchingBars => 'Nicio bară potrivită';

  @override
  String get perNoteBarAssignment => 'Alocare Bară per Notiță';

  @override
  String get perNoteBarHint =>
      'Alocați o bară specifică pentru note individuale. Notele fără o alocare folosesc bara activă globală.';

  @override
  String get useGlobalBar => 'Folosește Bara Globală';

  @override
  String get cannotDeleteDefault => 'Nu se poate șterge bara implicită';

  @override
  String get cannotRenameDefault => 'Nu se poate redenumi bara implicită';

  @override
  String get barSwitcherTitle => 'Selectare Bară Markdown';

  @override
  String get noteBarOverride => 'Suprascriere Notiță';

  @override
  String get clearOverride => 'Șterge Suprascrierea';

  @override
  String get manageBarProfiles => 'Gestionare Profile Bară';

  @override
  String get alwaysVisible => 'Întotdeauna vizibil';

  @override
  String get visible => 'Vizibil';

  @override
  String get goToTop => 'Mergi sus';

  @override
  String get goToBottom => 'Mergi jos';

  @override
  String get hidden => 'Ascuns';

  @override
  String get insertCounter => 'Inserează Valoare Contor';

  @override
  String get counterBindingsTitle => 'Legături cu contoare';

  @override
  String get counterBindingsDescription =>
      'Leagă până la două contoare la această scurtătură și folosește tokenele c1 și c2 (în acolade) în textul înainte/după pentru a insera valorile lor. Fiecare apariție a unui token modifică contorul o dată pe fiecare repetare.';

  @override
  String get addCounterBinding => 'Adaugă legătură contor';

  @override
  String get addSecondCounterBinding => 'Adaugă a doua legătură contor';

  @override
  String get removeCounterBinding => 'Elimină legătura contor';

  @override
  String get counterTokensHint =>
      'Apasă un token pentru a-l insera la poziția cursorului.';

  @override
  String get counterTokensHintMac =>
      'Fă clic pe un token pentru a-l insera la poziția cursorului.';

  @override
  String get counterOperation => 'Operație';

  @override
  String get counterOpIncrement => 'Incrementează';

  @override
  String get counterOpKeep => 'Păstrează';

  @override
  String get counterOpDecrement => 'Decrementează';

  @override
  String get selectCounter => 'Selectează Contorul';

  @override
  String get noCountersYet => 'Niciun contor creat încă';

  @override
  String get noCountersYetHint =>
      'Niciun contor creat încă. Folosește butonul \"Adaugă Contor\" de mai jos pentru a crea unul.';

  @override
  String get addCounter => 'Adaugă Contor';

  @override
  String get counterName => 'Nume Contor';

  @override
  String get startValue => 'Valoare Inițială';

  @override
  String get step => 'Pas';

  @override
  String get counterNumberInvalid => 'Introdu un număr întreg';

  @override
  String get counterStepZero => 'Pasul nu poate fi 0';

  @override
  String get counterScope => 'Domeniu Contor';

  @override
  String get global => 'Global';

  @override
  String get perNote => 'Per Notiță';

  @override
  String get editCounter => 'Editează Contor';

  @override
  String get deleteCounter => 'Șterge Contor';

  @override
  String get deleteCounterConfirm =>
      'Sigur doriți să ștergeți acest contor? Această acțiune nu poate fi anulată.';

  @override
  String get resetCounter => 'Resetează Contor';

  @override
  String get resetCounterConfirm =>
      'Resetați acest contor la valoarea inițială?';

  @override
  String get counters => 'Contoare';

  @override
  String get counterSettings => 'Contoare';

  @override
  String counterCurrentValue(int value) {
    return 'Curent: $value';
  }

  @override
  String counterStepLabel(int step) {
    return 'Pas: $step';
  }

  @override
  String get counterEmptyState =>
      'Niciun contor încă. Apasă + pentru a crea unul.';

  @override
  String get counterEmptyStateMac =>
      'Niciun contor încă. Fă clic pe + pentru a crea unul.';

  @override
  String get counterResetSuccess => 'Contor resetat la valoarea inițială';

  @override
  String get counterDeleteSuccess => 'Contor șters';

  @override
  String get counterSetValue => 'Setează Valoare';

  @override
  String counterAddStep(int step) {
    return 'Adaugă $step';
  }

  @override
  String counterSubtractStep(int step) {
    return 'Scade $step';
  }

  @override
  String countersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de contoare',
      few: '$count contoare',
      one: '1 contor',
      zero: 'Niciun contor',
    );
    return '$_temp0';
  }

  @override
  String get counterValuePerNote => 'Valoare variabilă per notiță';

  @override
  String get counterScopeGlobalDesc => 'Partajat între toate notițele';

  @override
  String get counterScopePerNoteDesc => 'Valoare independentă per notiță';

  @override
  String get pickCounter => 'Alege Contor';

  @override
  String get searchCounters => 'Caută contoare…';

  @override
  String get noCountersMatchSearch => 'Niciun contor nu corespunde căutării';

  @override
  String get counterInsertTooltip => 'Inserează valoare contor';

  @override
  String get createCounterInline => 'Creează contor nou';

  @override
  String get manageCounters => 'Gestionează contoare';

  @override
  String counterPickerPage(int current, int total) {
    return '$current / $total';
  }

  @override
  String get selectNote => 'Selectează o notiță';

  @override
  String get searchNotes => 'Caută notițe…';

  @override
  String get noNotesAvailable => 'Nicio notiță încă';

  @override
  String get noNotesMatchSearch => 'Nicio notiță nu corespunde căutării';

  @override
  String get counterSelectNoteToView =>
      'Apasă pentru a gestiona valorile per notițe';

  @override
  String get counterSelectNoteToViewMac =>
      'Fă clic pentru a gestiona valorile per notițe';

  @override
  String get counterLoadError => 'Nu s-au putut încărca contoarele';

  @override
  String get counterNotFound => 'Acest contor nu mai există';

  @override
  String get counterPickerNotCounted => 'Nu s-a numărat — nu s-a inserat nimic';

  @override
  String get counterRetry => 'Încearcă din nou';

  @override
  String get counterPerNoteValues => 'Valori per notiță';

  @override
  String get counterPerNoteEmpty =>
      'Nicio notiță nu are încă valori pentru acest contor';

  @override
  String get counterResetAllNotes => 'Resetează toate notițele';

  @override
  String get counterResetAllConfirm =>
      'Resetezi acest contor la valoarea inițială pentru toate notițele?';

  @override
  String get counterResetAllSuccess =>
      'Toate valorile per notiță au fost resetate';

  @override
  String get counterManageNoteValues => 'Gestionează valori per notiță';

  @override
  String get chartNew => 'Grafic nou';

  @override
  String get chartEdit => 'Editează graficul';

  @override
  String get chartNameHint => 'Numele graficului';

  @override
  String get chartValues => 'Valori';

  @override
  String get chartAddNote => 'Adaugă notiță';

  @override
  String get chartAddValue => 'Adaugă valoare';

  @override
  String get chartNoteNotFound => 'Notiță negăsită';

  @override
  String get chartReadFailed => 'Nu s-au putut citi notițele';

  @override
  String get chartNotAvailableYet => 'Încă indisponibilă';

  @override
  String get chartLines => 'Linii';

  @override
  String get chartTrend => 'Tendință';

  @override
  String get chartTrendHint => 'Netezește urcușurile și coborâșurile';

  @override
  String get chartTrendByDayOnly => 'Doar la gruparea după zi';

  @override
  String get chartTrendDays => 'Zile netezite';

  @override
  String get chartTrendDaysLess => 'Mai puțin netedă';

  @override
  String get chartTrendDaysMore => 'Mai netedă';

  @override
  String get chartAverageLineHint => 'Linie dreaptă la medie';

  @override
  String get chartMedian => 'Mediană';

  @override
  String get chartMedianLineHint => 'Linie dreaptă la mijlocul valorilor';

  @override
  String get chartExtremes => 'Minim și maxim';

  @override
  String get chartExtremesLineHint => 'Linii drepte la minim și maxim';

  @override
  String get chartDates => 'Formatul datei';

  @override
  String get chartDatesWrittenAs => 'Scrise ca';

  @override
  String get chartDatesAny => 'Orice dată';

  @override
  String get chartDatesAnyCaption => 'Orice scriere cu an';

  @override
  String chartDatesFound(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString găsite',
      few: '$countString găsite',
      one: '$countString găsită',
      zero: 'Niciuna găsită',
    );
    return '$_temp0';
  }

  @override
  String get chartDatesCounting => 'Se numără…';

  @override
  String get chartDatesNoNotes => 'Încă nicio notiță';

  @override
  String get chartDatesNotCounted => 'Nenumărate';

  @override
  String get chartDatesCustom => 'Personalizat';

  @override
  String get chartDatesCustomHint => 'Format, de pildă dd-MM-yyyy';

  @override
  String chartDatesCustomExample(String example) {
    return 'De pildă $example';
  }

  @override
  String get chartDatesLetters =>
      'd ziua · M luna · MMM numele lunii · yy sau yyyy anul · restul așa cum e scris';

  @override
  String get chartDateFormatEmpty => 'Încă niciun format';

  @override
  String chartDateFormatTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: 'Cel mult $maxString de caractere',
      few: 'Cel mult $maxString caractere',
      one: 'Cel mult $maxString caracter',
    );
    return '$_temp0';
  }

  @override
  String get chartDateFormatLetter => 'Doar literele d, M și y';

  @override
  String get chartDateFormatNoDay => 'Lipsește ziua: adaugă d sau dd';

  @override
  String get chartDateFormatNoMonth =>
      'Lipsește luna: adaugă M, MM, MMM sau MMMM';

  @override
  String get chartDateFormatNoYear => 'Lipsește anul: adaugă yy sau yyyy';

  @override
  String get chartDateFormatRepeated => 'O parte apare de două ori';

  @override
  String get chartDateFormatTouching =>
      'Pune un semn între două numere, de pildă dd.MM';

  @override
  String get chartDatesUnreadable => 'Acest format de dată nu poate fi citit';

  @override
  String chartDatesHintLine(String line) {
    return 'Scrie rândurile așa: $line';
  }

  @override
  String chartDatesHintDate(String date) {
    return 'Scrie datele așa: $date';
  }

  @override
  String get chartOpensOn => 'Se deschide cu';

  @override
  String get chartLater => 'După azi';

  @override
  String get chartLaterApart => 'Linie întreruptă';

  @override
  String get chartLaterAlike => 'Ca restul';

  @override
  String get chartLaterHidden => 'Ascunse';

  @override
  String get chartKind => 'Tip';

  @override
  String get chartKindLine => 'Linie';

  @override
  String get chartKindBars => 'Bare';

  @override
  String get chartBucket => 'Grupare după';

  @override
  String get chartBucketDay => 'Zi';

  @override
  String get chartBucketWeek => 'Săptămână';

  @override
  String get chartBucketMonth => 'Lună';

  @override
  String get chartRange1M => '1L';

  @override
  String get chartRange3M => '3L';

  @override
  String get chartRange6M => '6L';

  @override
  String get chartRange1Y => '1A';

  @override
  String get chartRangeAll => 'Tot';

  @override
  String get chartRangeSpoken1M => '1 lună';

  @override
  String get chartRangeSpoken3M => '3 luni';

  @override
  String get chartRangeSpoken6M => '6 luni';

  @override
  String get chartRangeSpoken1Y => '1 an';

  @override
  String get chartRangeSpokenAll => 'Tot timpul';

  @override
  String get chartTimeframe => 'Interval';

  @override
  String chartTimeframeSpoken(String window) {
    return 'Interval, $window';
  }

  @override
  String get chartTimeframePrevious => 'Intervalul anterior';

  @override
  String get chartTimeframeNext => 'Intervalul următor';

  @override
  String get chartTimeframeThisWeek => 'Săptămâna aceasta';

  @override
  String get chartTimeframeLastWeek => 'Săptămâna trecută';

  @override
  String get chartTimeframeThisMonth => 'Luna aceasta';

  @override
  String get chartTimeframeLastMonth => 'Luna trecută';

  @override
  String get chartTimeframeThisYear => 'Anul acesta';

  @override
  String get chartTimeframeLastYear => 'Anul trecut';

  @override
  String get chartRangeCustomItem => 'Interval personalizat…';

  @override
  String get chartValue => 'Valoare';

  @override
  String get chartValueNameHint => 'Nume';

  @override
  String get chartFoundBy => 'Găsită după';

  @override
  String get chartByLabel => 'Etichetă';

  @override
  String get chartByPattern => 'Tipar';

  @override
  String get chartLabelHint => 'Etichetă, de pildă kg';

  @override
  String get chartPatternHint => 'Tipar';

  @override
  String get chartFoundInNotes => 'Găsite în notițele tale';

  @override
  String get chartNothingFound => 'Încă nimic găsit';

  @override
  String chartPreviewValues(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de valori',
      few: '$countString valori',
      one: '$countString valoare',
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
      other: '$countString de rânduri fără dată',
      few: '$countString rânduri fără dată',
      one: '$countString rând fără dată',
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
      other: '$countString după azi',
      few: '$countString după azi',
      one: '$countString după azi',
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
      other: '$countString de omise',
      few: '$countString omise',
      one: '$countString omis',
    );
    return '$_temp0';
  }

  @override
  String get chartSkipHint => 'Omite rândurile cu: plan, țintă…';

  @override
  String get chartSeveralADay => 'Mai multe într-o zi';

  @override
  String get chartSeveralAWeek => 'Mai multe într-o săptămână';

  @override
  String get chartSeveralAMonth => 'Mai multe într-o lună';

  @override
  String get chartFoldLast => 'Ultima';

  @override
  String get chartFoldAverage => 'Media';

  @override
  String get chartFoldHighest => 'Cea mai mare';

  @override
  String get chartFoldLowest => 'Cea mai mică';

  @override
  String get chartFoldTotal => 'Totalul';

  @override
  String get chartGoal => 'Țintă';

  @override
  String chartColour(int number) {
    return 'Culoarea $number';
  }

  @override
  String get chartPatternRanOut =>
      'Acest tipar durează prea mult la aceste notițe';

  @override
  String get chartSaveNeedsName => 'Dă mai întâi un nume graficului';

  @override
  String get chartSaveNeedsValue => 'Adaugă mai întâi o valoare';

  @override
  String get chartSaveFailed => 'Graficul nu a putut fi salvat';

  @override
  String get charts => 'Grafice';

  @override
  String get chartsRowDesc => 'Numere din notițe, în timp';

  @override
  String chartsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de grafice',
      few: '$count grafice',
      one: '1 grafic',
      zero: 'Niciun grafic',
    );
    return '$_temp0';
  }

  @override
  String get noChartOpen => 'Niciun grafic deschis';

  @override
  String get noCheckOpen => 'Nicio verificare deschisă';

  @override
  String get chart => 'Grafic';

  @override
  String get chartLatest => 'Ultima';

  @override
  String get chartChange => 'Schimbare';

  @override
  String get chartLow => 'Minim';

  @override
  String get chartHigh => 'Maxim';

  @override
  String get chartFactAverage => 'Medie';

  @override
  String chartLatestOn(String date) {
    return 'Ultima · $date';
  }

  @override
  String chartKeyTrend(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tendință, $count de zile',
      few: 'Tendință, $count zile',
      one: 'Tendință, $count zi',
    );
    return '$_temp0';
  }

  @override
  String chartReadingTrend(String date, String value) {
    return '$date · tendință $value';
  }

  @override
  String chartToGoalOf(String goal) {
    return 'până la ținta $goal';
  }

  @override
  String get chartBackToLatest => 'Înapoi la ultima valoare';

  @override
  String get chartNoneInRange => 'Nicio valoare în acest interval';

  @override
  String chartSpokenLatest(
    String name,
    String range,
    String value,
    String date,
  ) {
    return '$name, $range. Ultima valoare $value, pe $date.';
  }

  @override
  String chartSpokenLatestBucket(
    String name,
    String range,
    String value,
    String bucket,
  ) {
    return '$name, $range. Ultima valoare $value, $bucket.';
  }

  @override
  String chartSpokenFacts(
    String change,
    String low,
    String high,
    String average,
  ) {
    return 'Schimbare $change. Minim $low. Maxim $high. Medie $average.';
  }

  @override
  String chartSpokenMedian(String median) {
    return 'Mediană $median.';
  }

  @override
  String chartSpokenTrend(String value, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tendință $value, pe $count de zile.',
      few: 'Tendință $value, pe $count zile.',
      one: 'Tendință $value, pe $count zi.',
    );
    return '$_temp0';
  }

  @override
  String chartSpokenGoal(String goal, String distance) {
    return 'Țintă $goal, mai sunt $distance.';
  }

  @override
  String get chartReferenceLines => 'Linii de referință';

  @override
  String get chartReferenceAdd => 'Adaugă linie';

  @override
  String get chartReferenceLine => 'Linie de referință';

  @override
  String get chartReferenceNumberHint => 'Număr';

  @override
  String get chartReferenceNeedsNumber => 'Introdu mai întâi un număr';

  @override
  String chartSpokenReference(String name, String value) {
    return '$name: linie la $value.';
  }

  @override
  String chartSpokenReferenceUnnamed(String value) {
    return 'Linie la $value.';
  }

  @override
  String chartSpokenEmpty(String name, String range) {
    return '$name, $range. Nicio valoare.';
  }

  @override
  String chartSpokenOnlyLater(String name, String range, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name, $range. $countString după azi.',
      few: '$name, $range. $countString după azi.',
      one: '$name, $range. $countString după azi.',
    );
    return '$_temp0';
  }

  @override
  String chartNewFull(int count) {
    return 'Cel mult $count de grafice';
  }

  @override
  String get chartActions => 'Acțiuni pentru grafic';

  @override
  String chartReorder(String name) {
    return 'Reordonează $name';
  }

  @override
  String chartNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de notițe',
      few: '$countString notițe',
      one: '$countString notiță',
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
      other: '$countString de valori',
      few: '$countString valori',
      one: '$countString valoare',
    );
    return '$_temp0';
  }

  @override
  String get chartNewerVersion => 'Dintr-o versiune mai nouă';

  @override
  String get chartsEmpty =>
      'Un grafic desenează în timp numerele din notițele tale — de pildă o greutate pe rând, în fiecare zi.';

  @override
  String get chartDeleteTitle => 'Ștergi graficul?';

  @override
  String chartDeleteBody(String name) {
    return '„$name” este eliminat. Notițele tale rămân neschimbate.';
  }

  @override
  String get chartNoValuesTitle => 'Încă nicio valoare';

  @override
  String get chartNoValuesLine => 'Rândurile cu dată și valoare apar aici.';

  @override
  String get chartOnlyFutureLine =>
      'Toate valorile găsite au o dată de după azi.';

  @override
  String get chartNoNotesTitle => 'Încă nicio notiță';

  @override
  String get chartNoNotesLine => 'Adaugă notițele acestui grafic.';

  @override
  String get chartNotesMissingTitle => 'Lipsesc notițe';

  @override
  String chartNotesNotFound(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de notițe negăsite',
      few: '$countString notițe negăsite',
      one: '$countString notiță negăsită',
    );
    return '$_temp0';
  }

  @override
  String chartNoteNotAvailable(String title) {
    return '„$title” nu este încă disponibilă';
  }

  @override
  String chartNotesNotAvailable(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de notițe nu sunt încă disponibile',
      few: '$countString notițe nu sunt încă disponibile',
      one: '$countString notiță nu este încă disponibilă',
    );
    return '$_temp0';
  }

  @override
  String chartPatternSlow(String name) {
    return 'Tiparul pentru „$name” durează prea mult';
  }

  @override
  String get chartOpensNote => 'Deschide notița';

  @override
  String get pinCounter => 'Fixează';

  @override
  String get unpinCounter => 'Eliberează';

  @override
  String get addNote => 'Adaugă notiță';

  @override
  String get removeNote => 'Elimină notița';

  @override
  String get removeNoteConfirm =>
      'Elimini această notiță din contor? Valoarea va fi pierdută.';

  @override
  String get noteAlreadyAdded => 'Această notiță este deja adăugată';

  @override
  String get moveToFolder => 'Mută în dosar';

  @override
  String get selectDestinationFolder => 'Selectează destinația';

  @override
  String get moveToTitle => 'Mută în…';

  @override
  String get currentlyIn => 'Te afli în';

  @override
  String subfoldersOf(String name) {
    return 'Subdosare din $name';
  }

  @override
  String moveToDestination(String name) {
    return 'Mută în $name';
  }

  @override
  String get rootFolder => 'Rădăcină';

  @override
  String get noteMoved => 'Notița a fost mutată cu succes';

  @override
  String get noteMoveFailed => 'Mutarea notiței a eșuat';

  @override
  String get alreadyInThisFolder => 'Notița se află deja în acest dosar';

  @override
  String get noFoldersAvailable => 'Nu sunt dosare disponibile';

  @override
  String get noSubfolders => 'Niciun subdosar aici';

  @override
  String get back => 'Înapoi';

  @override
  String get openFolder => 'Deschide dosarul';

  @override
  String get selectAsDestination => 'Selectează ca destinație';

  @override
  String get moveHere => 'Mută aici';

  @override
  String get folderMoved => 'Dosarul a fost mutat cu succes';

  @override
  String get folderMoveFailed => 'Mutarea dosarului a eșuat';

  @override
  String get cannotMoveIntoSelf =>
      'Nu se poate muta un dosar în el însuși sau într-un subdosar';

  @override
  String folderNameAlreadyExists(String name) {
    return 'Există deja un folder numit \"$name\" aici';
  }

  @override
  String noteTitleAlreadyExists(String title) {
    return 'Există deja o notiță cu titlul \"$title\" aici';
  }

  @override
  String moveSkippedDueToDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count de elemente au fost omise deoarece destinația are deja elemente cu același nume',
      few:
          '$count elemente au fost omise deoarece destinația are deja elemente cu același nume',
      one:
          'Un element a fost omis deoarece destinația are deja un element cu același nume',
    );
    return '$_temp0';
  }

  @override
  String get moveHistory => 'Istoric mutări';

  @override
  String get noMoveHistory => 'Nicio mutare recentă';

  @override
  String get clearHistory => 'Șterge istoricul';

  @override
  String movedToTarget(String target) {
    return 'Mutat în $target';
  }

  @override
  String get undone => 'Anulat';

  @override
  String get moveUndone => 'Mutarea a fost anulată';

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
  String get originalLocationGone => 'Locația inițială nu mai există';

  @override
  String get moveUndoCanceled => 'Restaurare anulată';

  @override
  String get clearMoveHistoryConfirm =>
      'Ștergi tot istoricul de mutări? Această acțiune nu poate fi anulată.';

  @override
  String get searchFolders => 'Caută foldere';

  @override
  String get noFoldersFound => 'Niciun folder găsit';

  @override
  String get recentDestinations => 'Recente';

  @override
  String itemsMoved(int count) {
    return '$count elemente mutate';
  }

  @override
  String get moveSelected => 'Mută';

  @override
  String get deleteSelected => 'Șterge';

  @override
  String deleteSelectedConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ștergi $count de elemente selectate? Această acțiune nu poate fi anulată.',
      few:
          'Ștergi $count elemente selectate? Această acțiune nu poate fi anulată.',
      one: 'Ștergi 1 element selectat? Această acțiune nu poate fi anulată.',
    );
    return '$_temp0';
  }

  @override
  String get selectAll => 'Selectează tot';

  @override
  String get linkOpenFailed => 'Linkul nu a putut fi deschis';

  @override
  String get linkSchemeNotAllowed => 'Tip de link nesuportat';

  @override
  String linkOpenPrompt(String target) {
    return 'Deschizi $target?';
  }

  @override
  String get linkOpenAction => 'Deschide';

  @override
  String wikiLinkNoteNotFound(String title) {
    return 'Nicio notă cu titlul \"$title\"';
  }

  @override
  String get moneySection => 'Registru de bani';

  @override
  String get moneyLedgerEnabledLabel => 'Activează registrul de bani';

  @override
  String get moneyLedgerEnabledDesc =>
      'Afișează liniile \$ de bani în notițe și în calendar';

  @override
  String get moneyStartBalance => 'Sold inițial';

  @override
  String get moneyStartBalanceDesc =>
      'Registrul fiecărei notițe pornește de la această sumă';

  @override
  String get moneyCurrencySymbolLabel => 'Simbol monedă';

  @override
  String get moneyCurrencySymbolDesc =>
      'Afișat la sumele calculate (ex. lei, €, \$)';

  @override
  String get moneyCurrencySuffixLabel => 'Simbol după sumă';

  @override
  String get moneyCurrencySuffixDesc => '12.50 lei în loc de lei12.50';

  @override
  String get moneyPerNoteCurrency => 'Monedă per notiță';

  @override
  String get useGlobalCurrency => 'Folosește moneda globală';

  @override
  String get moneyCustomSymbol => 'Personalizat…';

  @override
  String get moneyDetailTitle => 'Registru';

  @override
  String get moneyErrorMissingAmount => 'lipsește suma după \":\"';

  @override
  String get moneyErrorUnknownColour => 'nume de culoare necunoscut';

  @override
  String get moneyErrorInvalidAmount => 'sumă invalidă';

  @override
  String get moneyErrorInvalidCount => 'număr invalid';

  @override
  String get moneyErrorDivideByZero => 'împărțire la zero';

  @override
  String get moneyErrorAmountTooLarge =>
      'sumă prea mare (max. 99.999.999.999,99)';

  @override
  String get moneyErrorTooManyDecimals => 'prea multe zecimale';

  @override
  String moneyDaySummaryTitle(String amount) {
    return 'Bani: $amount';
  }

  @override
  String get markdownColorsTitle => 'Culori text';

  @override
  String get markdownColorsSubtitle => 'Culori pentru text și evidențieri';

  @override
  String get editColors => 'Editează culorile';

  @override
  String get markdownColorsHowTo =>
      'Scrie numele culorii înaintea textului. Numele necunoscute rămân simple.';

  @override
  String get markdownColorsSampleText => 'text exemplu';

  @override
  String get markdownColorsFallbackNote =>
      'Culorile personalizate sunt ajustate automat când ar fi ilizibile pe tema curentă.';

  @override
  String get markdownColorsPresets => 'Presetări';

  @override
  String get markdownColorsCustom => 'Culori personalizate';

  @override
  String get markdownColorsEmpty =>
      'Nicio culoare personalizată. Apasă + pentru a adăuga.';

  @override
  String get markdownColorsEmptyMac =>
      'Nicio culoare personalizată. Fă clic pe + pentru a adăuga.';

  @override
  String get markdownColorsNameTitle => 'Nume culoare';

  @override
  String get markdownColorsNameHint => 'litere mici, cifre, - și _';

  @override
  String get markdownColorsNameInvalid =>
      'Introdu un nume cu litere, cifre, - sau _';

  @override
  String get markdownColorsRecolor => 'Schimbă culoarea';

  @override
  String get markdownColorsRename => 'Redenumește';

  @override
  String get markdownColorsDelete => 'Șterge';

  @override
  String get markdownColorsDeleteTitle => 'Șterge culoarea';

  @override
  String get markdownColorsOverridden => 'Înlocuită de o culoare personalizată';

  @override
  String markdownColorsNameTaken(String name) {
    return '„$name” este deja folosit';
  }

  @override
  String markdownColorsLimitReached(int count) {
    return 'Limită de culori atinsă ($count)';
  }

  @override
  String markdownColorsDeleteMessage(String name) {
    return 'Ștergi „$name”? Notițele care o folosesc vor afișa text simplu.';
  }

  @override
  String get upcomingEvents => 'Urmează';

  @override
  String get upcomingSearchHint => 'Caută evenimente';

  @override
  String get upcomingClearSearch => 'Șterge căutarea';

  @override
  String get upcomingEventDisplayTitle => 'Rânduri de evenimente';

  @override
  String get upcomingEventDisplayEveryOccurrence => 'Fiecare';

  @override
  String get upcomingEventDisplayPerEvent => 'Pe eveniment';

  @override
  String get upcomingEventDisplaySummary => 'Un card';

  @override
  String upcomingEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de evenimente',
      few: '$count evenimente',
      one: '1 eveniment',
    );
    return '$_temp0';
  }

  @override
  String get upcomingFastingDisplayTitle => 'Rânduri de post';

  @override
  String get upcomingFastingDisplayEveryDay => 'Fiecare zi';

  @override
  String get upcomingFastingDisplayPeriods => 'Perioade';

  @override
  String get upcomingFastingDisplaySummary => 'Un card';

  @override
  String get upcomingHolidayDisplayTitle => 'Rânduri de sărbători';

  @override
  String get upcomingHolidayDisplayEveryDay => 'Fiecare zi';

  @override
  String get upcomingHolidayDisplaySummary => 'Un card';

  @override
  String upcomingHolidayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de sărbători',
      few: '$count sărbători',
      one: '1 sărbătoare',
    );
    return '$_temp0';
  }

  @override
  String get upcomingShowAllDays => 'Arată toate zilele';

  @override
  String get upcomingFollowSelectedDay => 'Începe din ziua selectată';

  @override
  String upcomingCollapsedTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count× în interval',
      few: '$count× în interval',
      one: '1× în interval',
    );
    return '$_temp0';
  }

  @override
  String upcomingFastingSpanDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile',
      few: '$count zile',
      one: '1 zi',
    );
    return '$_temp0';
  }

  @override
  String upcomingAnchorFrom(String date) {
    return 'din $date';
  }

  @override
  String get upcomingRemoveFilter => 'Elimină filtrul';

  @override
  String get upcomingResetAnchor => 'Înapoi la azi';

  @override
  String get upcomingSectionDisplay => 'Prezentare';

  @override
  String get upcomingShowEvents => 'Evenimente';

  @override
  String get upcomingEventsHidden => 'Fără evenimente';

  @override
  String get upcomingPeriod => 'Perioadă';

  @override
  String upcomingPeriodDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile',
      few: '$count zile',
      one: '1 zi',
    );
    return '$_temp0';
  }

  @override
  String get upcomingPeriodRestOfYear => 'Restul anului';

  @override
  String get upcomingPeriodWholeYear => 'Anul acesta';

  @override
  String get upcomingPeriodCustom => 'Interval personalizat…';

  @override
  String get upcomingPriority => 'Prioritate';

  @override
  String get upcomingPriorityAny => 'Oricare';

  @override
  String get upcomingNoEvents => 'Nimic în perioada aleasă';

  @override
  String get upcomingDidYouMean => 'Ai vrut să spui';

  @override
  String get upcomingNoEventsHint =>
      'Încearcă o perioadă mai lungă sau o prioritate mai mică';

  @override
  String get upcomingToday => 'Azi';

  @override
  String get upcomingTomorrow => 'Mâine';

  @override
  String get upcomingEditEvent => 'Editează evenimentul';

  @override
  String get upcomingShowHolidays => 'Sărbători';

  @override
  String get upcomingShowFasting => 'Post';

  @override
  String get upcomingEventType => 'Evenimente';

  @override
  String get upcomingEventTypeAll => 'Toate';

  @override
  String get upcomingEventTypeRecurring => 'Recurente';

  @override
  String get upcomingEventTypeOneTime => 'Unice';

  @override
  String get upcomingFilters => 'Filtre';

  @override
  String get panelExpand => 'Extinde panoul';

  @override
  String get panelShowCalendar => 'Arată calendarul';

  @override
  String get panelModeDay => 'Zi';

  @override
  String get panelModeTimeline => 'Program';

  @override
  String get timelineEmptyHint =>
      'Evenimentele cu oră de început apar în program';

  @override
  String get exportEventsIcs => 'Exportă evenimentele (.ics)';

  @override
  String get exportingEvents => 'Se exportă evenimentele...';

  @override
  String get eventsExportError => 'Evenimentele nu au putut fi exportate';

  @override
  String eventsExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de evenimente exportate',
      few: '$count evenimente exportate',
      one: '1 eveniment exportat',
      zero: 'Niciun eveniment exportat',
    );
    return '$_temp0';
  }

  @override
  String get searchShortcuts => 'Caută scurtături';

  @override
  String get shortcutCategory => 'Categorie';

  @override
  String get setCategory => 'Setează categoria';

  @override
  String get uncategorized => 'Fără categorie';

  @override
  String get categoryHint => 'ex. Zi de împins';

  @override
  String get noCategory => 'Fără categorie';

  @override
  String get existingCategories => 'Categorii existente';

  @override
  String get clearFilters => 'Șterge';

  @override
  String get clearSearchToReorder =>
      'Șterge căutarea și filtrele pentru a reordona';

  @override
  String get noShortcutsMatchFilter => 'Nicio scurtătură potrivită';

  @override
  String shortcutCountFiltered(int shown, int total) {
    return '$shown / $total';
  }

  @override
  String get collapseAll => 'Restrânge tot';

  @override
  String get expandAll => 'Extinde tot';

  @override
  String get searchUtilityButtons => 'Caută butoane';

  @override
  String get noMatchesFound => 'Niciun rezultat';

  @override
  String get searchSettings => 'Caută în setări';

  @override
  String settingsSectionCollapsedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de opțiuni',
      few: '$count opțiuni',
      one: '1 opțiune',
    );
    return '$_temp0';
  }

  @override
  String get hapticFeedbackKeywords => 'vibrație, bâzâit, tremur';

  @override
  String get autoSaveKeywords => 'salvare, copie, backup';

  @override
  String get wordWrapKeywords => 'linie, rând, încadrare';

  @override
  String get swipeKeywords => 'gest, glisare, tragere';

  @override
  String get liveMarkdownKeywords => 'previzualizare, randare, formatare';

  @override
  String get lineNumbersKeywords => 'numerotare, numere linii';

  @override
  String get confirmDeleteKeywords => 'coș, ștergere, confirmare';

  @override
  String get performanceKeywords => 'viteză, întârziere, fragment, rapid';

  @override
  String get cursorKeywords => 'cursor, linia curentă';

  @override
  String get keyboardKeywords => 'tastare, introducere';

  @override
  String get sharingSettings => 'Sincronizare și partajare';

  @override
  String get accountSection => 'Cont';

  @override
  String get signInWithGoogle => 'Conectare cu Google';

  @override
  String get signOut => 'Deconectare';

  @override
  String get notSignedIn => 'Neconectat';

  @override
  String get signingIn => 'Se conectează…';

  @override
  String get syncUnavailablePlatform => 'Indisponibil pe această platformă';

  @override
  String get syncUnavailablePlatformDesc =>
      'Partajarea funcționează pe Android, iOS și macOS. Datele tale rămân pe acest dispozitiv.';

  @override
  String syncConflictCopyTitle(String title, DateTime dateTime) {
    final intl.DateFormat dateTimeDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_Hm();
    final String dateTimeString = dateTimeDateFormat.format(dateTime);

    return '$title (copie de conflict, $dateTimeString)';
  }

  @override
  String get syncNoteUpdatedElsewhere => 'Actualizată de pe alt dispozitiv';

  @override
  String get syncNoteConflictCopyFiled =>
      'Versiunea celuilalt dispozitiv a fost salvată ca o copie';

  @override
  String get syncNoteDeletedElsewhere => 'Ștearsă pe alt dispozitiv';

  @override
  String get syncNoteKeptAsNew =>
      'Ștearsă pe alt dispozitiv — textul tău a fost păstrat ca notiță nouă';

  @override
  String get syncNoteConflictCopyFailed =>
      'Copia nu a putut fi salvată — textul tău rămâne, următoarea salvare încearcă din nou';

  @override
  String get syncNoteKeptAsNewFailed =>
      'Ștearsă pe alt dispozitiv — textul tău nu a putut fi păstrat încă ca notiță nouă; următoarea salvare încearcă din nou';

  @override
  String get signInFailed => 'Conectare eșuată';

  @override
  String get authSignOutFailed => 'Nu s-a deconectat';

  @override
  String get authSignOutFailedRetry => 'Deconectare eșuată — încearcă din nou';

  @override
  String get authErrorOffline =>
      'Fără conexiune. Verifică rețeaua și încearcă din nou.';

  @override
  String get authErrorUnavailable => 'Conectarea nu este disponibilă aici';

  @override
  String get authErrorNotSupported =>
      'Conectarea cu Google nu este disponibilă pe acest dispozitiv';

  @override
  String get authErrorUnknown => 'Conectare eșuată. Încearcă din nou.';

  @override
  String get retry => 'Reîncearcă';

  @override
  String get sharingKeywords =>
      'cloud, sincronizare, cont, google, autentificare, partajare, partener, împerechere, cod, invitație, deconectare';

  @override
  String get syncSection => 'Sincronizare';

  @override
  String get syncKeywords =>
      'cloud, sincronizare, dispozitive, telefon, tabletă, spațiu, unire, descărcare, încărcare, stare, offline, oprire, automat, manual, ștergere';

  @override
  String get syncThisDatabase => 'Sincronizează această bază de date';

  @override
  String get syncThisDatabaseDesc =>
      'Celelalte dispozitive conectate la acest cont primesc fiecare modificare și le trimit pe ale lor';

  @override
  String get syncSignInFirst =>
      'Conectează-te ca să sincronizezi această bază de date';

  @override
  String get syncThisDatabaseUnavailable =>
      'Sincronizarea nu este disponibilă în această versiune ANTA';

  @override
  String get syncUpToDate => 'La zi';

  @override
  String get syncWaitingFirst => 'Se așteaptă prima sincronizare';

  @override
  String syncSending(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se trimit $countString de modificări',
      few: 'Se trimit $countString modificări',
      one: 'Se trimite o modificare',
      zero: 'Se trimit modificările',
    );
    return '$_temp0';
  }

  @override
  String get syncReceiving => 'Se primesc modificările';

  @override
  String syncDownloading(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se descarcă — $countString de elemente până acum',
      few: 'Se descarcă — $countString elemente până acum',
      one: 'Se descarcă — un element până acum',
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

    return 'Se finalizează — notițe $doneString din $totalString';
  }

  @override
  String get syncUpdating => 'Se finalizează';

  @override
  String syncUpdatingSending(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Se finalizează — se trimit $doneString din $totalString';
  }

  @override
  String get syncOffline => 'Offline — se reîncearcă';

  @override
  String get syncRetrying => 'Sincronizare eșuată — se reîncearcă';

  @override
  String get syncOfflineManual => 'Offline — nu s-a sincronizat';

  @override
  String get syncFailedManual => 'Sincronizare eșuată';

  @override
  String get syncManualIdle =>
      'Se sincronizează când atingi „Sincronizează acum”';

  @override
  String get syncManualIdleMac =>
      'Se sincronizează când faci clic pe „Sincronizează acum”';

  @override
  String get syncPausedQuota => 'În pauză — limita zilnică atinsă';

  @override
  String syncPausedQuotaUntil(String time) {
    return 'În pauză până la $time — limita zilnică atinsă';
  }

  @override
  String get syncPausedSignedOut => 'În pauză — deconectat';

  @override
  String get syncPausedOtherAccount => 'În pauză — sincronizată cu alt cont';

  @override
  String get syncPausedAppOutdated =>
      'În pauză — actualizează ANTA pe acest dispozitiv';

  @override
  String get syncPausedNoAccess =>
      'În pauză — copia din cloud nu poate fi accesată';

  @override
  String get syncPausedSpaceDeleted =>
      'În pauză — copia din cloud a fost ștearsă';

  @override
  String get drawerAccountNotSyncing => 'Nu se sincronizează';

  @override
  String get drawerSyncPausedQuota => 'În pauză — limita zilnică';

  @override
  String drawerSyncPausedQuotaUntil(String time) {
    return 'În pauză până la $time';
  }

  @override
  String get drawerSyncPausedOtherAccount => 'În pauză — alt cont';

  @override
  String get drawerSyncPausedAppOutdated => 'În pauză — actualizează ANTA';

  @override
  String get drawerSyncPausedNoAccess => 'În pauză — fără acces';

  @override
  String get drawerSyncPausedSpaceDeleted => 'În pauză — copia ștearsă';

  @override
  String get drawerSyncRetrying => 'Eșuat — se reîncearcă';

  @override
  String drawerSyncUpdating(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Se finalizează ($doneString din $totalString)';
  }

  @override
  String get drawerSyncUpdatingNoTotal => 'Se finalizează';

  @override
  String syncLastSynced(String time) {
    return 'Ultima sincronizare: $time';
  }

  @override
  String get syncNeverSynced => 'Nesincronizat încă';

  @override
  String syncPendingCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de modificări în așteptare',
      few: '$countString modificări în așteptare',
      one: 'o modificare în așteptare',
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
      other: '$countString în așteptare',
      few: '$countString în așteptare',
      one: 'una în așteptare',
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
      other: '$countString amânate',
      few: '$countString amânate',
      one: 'una amânată',
    );
    return '$_temp0';
  }

  @override
  String get syncHeldBackRefused => 'Copia din cloud a refuzat modificarea';

  @override
  String get syncHeldBackUnencodable => 'Nu s-a putut pregăti pentru trimitere';

  @override
  String get syncHeldBackAwaitingText => 'Se așteaptă textul';

  @override
  String get syncHeldBackSharedParent =>
      'Se așteaptă dosarul, evenimentul sau categoria';

  @override
  String get syncHeldBackUnreadable => 'Nu s-a putut citi din copia din cloud';

  @override
  String syncHeldBackDeleted(String kind, String reason) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'note': 'Ștearsă',
      'category': 'Ștearsă',
      'view': 'Ștearsă',
      'vocabulary': 'Ștearsă',
      'check': 'Ștearsă',
      'other': 'Șters',
    });
    return '$_temp0 · $reason';
  }

  @override
  String syncHeldBackKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'note': 'O notiță',
      'folder': 'Un dosar',
      'event': 'Un eveniment din calendar',
      'category': 'O categorie din calendar',
      'counter': 'Un contor',
      'template': 'Un șablon de eveniment',
      'view': 'O vizualizare salvată',
      'filter': 'Un filtru salvat',
      'digest': 'Un rezumat',
      'vocabulary': 'O listă de termeni',
      'check': 'O verificare',
      'chart': 'Un grafic',
      'other': 'Un element',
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
      other: 'Și încă $countString amânate',
      few: 'Și încă $countString amânate',
      one: 'Și încă unul amânat',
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
      other: 'Celelalte $countString au fost sincronizate',
      few: 'Celelalte $countString au fost sincronizate',
      one: 'Celălalt a fost sincronizat',
    );
    return '$_temp0';
  }

  @override
  String syncHeldBackSynced(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'note': 'Sincronizată',
      'category': 'Sincronizată',
      'view': 'Sincronizată',
      'vocabulary': 'Sincronizată',
      'check': 'Sincronizată',
      'other': 'Sincronizat',
    });
    return '$_temp0';
  }

  @override
  String get syncHeldBackAllDone => 'Totul sincronizat';

  @override
  String get syncHeldBackIntro => '„Sincronizează acum” încearcă din nou.';

  @override
  String get syncHeldBackIntroDone => 'Nimic nu mai este amânat.';

  @override
  String get syncNow => 'Sincronizează acum';

  @override
  String get syncAutomatic => 'Sincronizare automată';

  @override
  String get syncAutomaticOnDesc =>
      'Modificările se sincronizează cât timp aplicația e deschisă și când o părăsești';

  @override
  String get syncAutomaticOffDesc => 'Doar când atingi „Sincronizează acum”';

  @override
  String get syncAutomaticOffDescMac =>
      'Doar când faci clic pe „Sincronizează acum”';

  @override
  String get syncStop => 'Oprește sincronizarea';

  @override
  String get syncStopConfirmTitle =>
      'Oprești sincronizarea acestei baze de date?';

  @override
  String get syncStopConfirmBody =>
      'Acest dispozitiv nu mai trimite și nu mai primește modificări pentru această bază de date. Copia din cloud rămâne, iar celelalte dispozitive o păstrează.';

  @override
  String get syncStopConfirmAction => 'Oprește sincronizarea';

  @override
  String get syncStopFailed =>
      'Sincronizarea nu a putut fi oprită — încearcă din nou';

  @override
  String get syncStopConfirmBodyDeleted =>
      'Copia din cloud a acestei baze de date a fost ștearsă. Acest dispozitiv păstrează tot și nu mai încearcă să sincronizeze.';

  @override
  String get syncDeleteCloud => 'Șterge copia din cloud';

  @override
  String get syncDeleteCloudDesc =>
      'O elimină din contul tău. Acest dispozitiv păstrează tot.';

  @override
  String syncDeleteCloudProgress(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de elemente eliminate',
      few: '$countString elemente eliminate',
      one: 'Un element eliminat',
      zero: 'Se pornește…',
    );
    return '$_temp0';
  }

  @override
  String get syncDeleteCloudConfirmTitle =>
      'Ștergi copia din cloud a acestei baze de date?';

  @override
  String get syncDeleteCloudConfirmBody =>
      'Copia este eliminată definitiv din contul tău, iar această bază de date nu mai sincronizează. Nimic nu se șterge de pe acest dispozitiv. Celelalte dispozitive păstrează ce au și nu mai sincronizează nici ele.';

  @override
  String get syncDeleteCloudConfirmAction => 'Șterge copia din cloud';

  @override
  String get syncDeleteCloudDone => 'Copia din cloud a fost ștearsă';

  @override
  String get syncDeletionSection => 'Ștergerea copiei din cloud';

  @override
  String get syncDeleteCloudRunning => 'Se șterge copia din cloud';

  @override
  String get syncDeleteCloudFinish => 'Termină ștergerea';

  @override
  String get syncDeleteCloudFinishUpdate => 'Actualizează ANTA ca să termini';

  @override
  String syncDeleteCloudFinishDesc(String space) {
    return 'Ștearsă doar parțial din contul tău: „$space”';
  }

  @override
  String syncDeleteCloudFinishMany(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$countString de copii din cloud sunt șterse doar parțial din contul tău',
      few:
          '$countString copii din cloud sunt șterse doar parțial din contul tău',
      one: 'O copie din cloud este ștearsă doar parțial din contul tău',
    );
    return '$_temp0';
  }

  @override
  String get syncDeleteAccount => 'Șterge contul';

  @override
  String get syncDeleteAccountDesc =>
      'Elimină contul și toate copiile lui din cloud. Acest dispozitiv păstrează tot.';

  @override
  String get syncDeleteAccountConfirmTitle => 'Îți ștergi contul?';

  @override
  String get syncDeleteAccountConfirmBody =>
      'Fiecare copie din cloud a acestui cont este eliminată definitiv, partajarea cu partenerul tău se încheie, iar contul însuși este șters. Nimic nu se șterge de pe acest dispozitiv. Google îți va cere să te conectezi încă o dată.';

  @override
  String get syncDeleteAccountRunning => 'Se șterge contul';

  @override
  String get syncDeleteAccountFinish => 'Termină ștergerea contului';

  @override
  String get syncDeleteAccountFinishDesc =>
      'Conectează-te din nou ca să termini';

  @override
  String get syncDeleteAccountDone => 'Contul a fost șters';

  @override
  String get syncFailedOtherAccount =>
      'Acesta este alt cont — nu s-a șters nimic';

  @override
  String get syncDeleteAccountFailed =>
      'Contul nu a putut fi șters — încearcă din nou';

  @override
  String get syncFailedAccountDeleting =>
      'Acest cont este în curs de ștergere — termină ștergerea sau deconectează-te ca să păstrezi contul';

  @override
  String get signOutConfirmDeleting =>
      'Te deconectezi? Contul tău rămâne. Copiile din cloud aflate deja în curs de ștergere sunt eliminate oricum.';

  @override
  String get syncPickerSpaces => 'Spații în cloud';

  @override
  String get syncPickerTitle => 'Alege un spațiu';

  @override
  String syncPickerLastUsed(String time) {
    return 'Folosit ultima dată: $time';
  }

  @override
  String get syncPickerNotUsed => 'Nefolosit încă';

  @override
  String syncPickerHeldBy(String database) {
    return 'Sincronizat de „$database” pe acest dispozitiv';
  }

  @override
  String syncPickerMerge(String space) {
    return 'Unește această bază de date cu „$space”';
  }

  @override
  String get syncPickerMergeSelected =>
      'Unește această bază de date cu spațiul ales';

  @override
  String syncPickerDownload(String space) {
    return 'Descarcă „$space” într-o bază de date nouă';
  }

  @override
  String get syncPickerDownloadSelected =>
      'Descarcă spațiul ales într-o bază de date nouă';

  @override
  String syncPickerJoin(String space) {
    return 'Sincronizează cu „$space”';
  }

  @override
  String get syncPickerUpload => 'Încarcă această bază de date ca spațiu nou';

  @override
  String get syncFailedOffline =>
      'Ești offline — încearcă din nou după ce te conectezi';

  @override
  String get syncFailedQuota =>
      'Limita de sincronizare de azi a fost atinsă — încearcă din nou mâine';

  @override
  String get syncFailedPermission =>
      'Cloudul a refuzat — verifică dacă ești conectat la contul potrivit sau dacă sincronizarea a fost deja configurată în cloud';

  @override
  String get syncFailedSpaceGone =>
      'Acel spațiu din cloud nu mai există — alege altul sau încarcă această bază de date ca spațiu nou';

  @override
  String get syncFailedAppOutdated =>
      'O versiune mai nouă de ANTA a scris în această copie din cloud — actualizează mai întâi aplicația';

  @override
  String get syncFailedSuspended =>
      'O restaurare este în curs — încearcă din nou după ce se termină';

  @override
  String get syncFailedAlreadyBound =>
      'Această bază de date se sincronizează deja — oprește mai întâi sincronizarea';

  @override
  String syncFailedHeld(String database) {
    return 'Baza de date „$database” de pe acest dispozitiv se sincronizează deja cu acel spațiu';
  }

  @override
  String get syncFailedHeldUnnamed =>
      'O altă bază de date de pe acest dispozitiv se sincronizează deja cu acel spațiu';

  @override
  String get syncFailedInvalidName =>
      'Numele unui spațiu are între 1 și 100 de caractere';

  @override
  String get syncFailedNewDatabase =>
      'Baza de date nouă nu a putut fi creată — nu s-a schimbat nimic';

  @override
  String get syncFailedUnknown =>
      'Sincronizarea nu a putut fi pornită — încearcă din nou';

  @override
  String syncMergeConfirmTitle(String space) {
    return 'Unești această bază de date cu „$space”?';
  }

  @override
  String get syncMergeConfirmBody =>
      'Rândurile pe care le au atât această bază de date, cât și cloudul preiau versiunea din cloud. Rândurile care sunt doar aici se încarcă.';

  @override
  String get syncMergeConfirmAction => 'Unește';

  @override
  String syncUnboundAsCopyOf(String database) {
    return 'Sincronizarea s-a oprit — o copie a „$database” se sincronizează deja cu acest spațiu';
  }

  @override
  String get syncBusyLabel => 'Se lucrează…';

  @override
  String syncAnnounceBound(String space) {
    return 'Se sincronizează cu „$space”';
  }

  @override
  String get syncAnnounceBoundUnnamed =>
      'Această bază de date se sincronizează';

  @override
  String get syncAnnounceStopped => 'Sincronizarea s-a oprit';

  @override
  String get aboutDescription =>
      'Un tracker personal offline-first: foldere, notițe markdown, un registru de bani, contoare și calendar.';

  @override
  String get pairingSection => 'Împerechere';

  @override
  String get pairingNotPaired => 'Neîmperecheat';

  @override
  String get pairingNotPairedDesc => 'Partajează cu cineva';

  @override
  String get pairingSignInFirst => 'Conectează-te pentru a partaja';

  @override
  String get pairingWaiting => 'Se așteaptă partenerul tău';

  @override
  String pairingPairedWith(String name) {
    return 'Împerecheat cu $name';
  }

  @override
  String get pairingPairedDesc => 'Conectat. Încă nu se partajează nimic.';

  @override
  String get pairingPartnerUnknown => 'Împerecheat';

  @override
  String get pairingTitle => 'Împerechează-te cu cineva';

  @override
  String get pairingGenerateCode => 'Creează un cod';

  @override
  String get pairingCodeIntro =>
      'Citește-i celuilalt acest cod. Funcționează o singură dată.';

  @override
  String pairingCodeExpiresIn(String time) {
    return 'Expiră în $time';
  }

  @override
  String get pairingCodeExpired => 'Acest cod a expirat';

  @override
  String get copy => 'Copiază';

  @override
  String get share => 'Partajează';

  @override
  String get pairingCodeCopied => 'Cod copiat';

  @override
  String pairingShareMessage(String code) {
    return 'Împerechează-te cu mine în ANTA folosind acest cod: $code';
  }

  @override
  String get pairingEnterCode => 'Introdu codul lor';

  @override
  String get pairingCodeHint => 'XXXX-XXXX';

  @override
  String get pairingConnect => 'Conectează';

  @override
  String get pairingOr => 'sau';

  @override
  String get unpair => 'Desparte';

  @override
  String pairingUnpairConfirm(String name) {
    return 'Oprești partajarea cu $name? Notițele și evenimentele tale rămân pe acest dispozitiv. Nimic nou nu va mai fi partajat.';
  }

  @override
  String get pairingEndedTitle => 'Partajarea s-a încheiat';

  @override
  String pairingEndedBy(String name) {
    return '$name a încheiat partajarea. Notițele și evenimentele tale rămân pe acest dispozitiv.';
  }

  @override
  String get pairingEndedByPartner =>
      'Partenerul tău a încheiat partajarea. Notițele și evenimentele tale rămân pe acest dispozitiv.';

  @override
  String pairingSignOutConfirm(String name) {
    return 'Te deconectezi? Partajarea cu $name se oprește până te conectezi din nou.';
  }

  @override
  String get signOutConfirm => 'Te deconectezi de la acest cont?';

  @override
  String get pairingErrorOffline =>
      'Fără conexiune. Împerecherea necesită internet.';

  @override
  String get pairingErrorNotSignedIn => 'Conectează-te mai întâi';

  @override
  String get pairingErrorUnavailable => 'Împerecherea nu este disponibilă aici';

  @override
  String get pairingErrorCodeInvalid =>
      'Codul nu mai este valabil. Cere unul nou.';

  @override
  String get pairingErrorOwnCode => 'Acesta este propriul tău cod';

  @override
  String get pairingErrorAlreadyPaired => 'Ești deja împerecheat';

  @override
  String get pairingErrorPermissionDenied => 'Nu este permis';

  @override
  String get pairingErrorUnknown => 'Împerecherea a eșuat';

  @override
  String get colorPaletteTitle => 'Culori';

  @override
  String get colorPaletteDesc =>
      'Toate culorile oferite de selectoarele calendarului. Culorile adăugate apar peste tot.';

  @override
  String get colorPaletteDefaultsLabel => 'Culori implicite';

  @override
  String get colorPaletteCustomLabel => 'Culorile tale';

  @override
  String get colorPaletteEmpty =>
      'Încă nu ai culori proprii. Adaugă una și va apărea în fiecare selector.';

  @override
  String get colorPaletteReset => 'Resetează culorile';

  @override
  String get colorPaletteResetConfirm =>
      'Ștergi toate culorile adăugate și păstrezi doar cele implicite?';

  @override
  String get colorPaletteResetDone => 'Paleta a fost resetată';

  @override
  String get colorPaletteFull =>
      'Paleta ta este plină. Șterge o culoare pentru a adăuga alta.';

  @override
  String get colorAlreadyInPalette => 'Culoarea există deja în paletă';

  @override
  String colorPaletteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de culori proprii',
      few: '$count culori proprii',
      one: '1 culoare proprie',
      zero: 'Nicio culoare proprie',
    );
    return '$_temp0';
  }

  @override
  String get addColor => 'Adaugă culoare';

  @override
  String get editColor => 'Editează culoarea';

  @override
  String get deleteColor => 'Șterge culoarea';

  @override
  String get deleteColorConfirm =>
      'Elimini această culoare din paletă? Tot ce o folosește deja își păstrează culoarea.';

  @override
  String get manageColors => 'Gestionează culorile';

  @override
  String get colorHexLabel => 'Hex';

  @override
  String get colorHexInvalid => 'Introdu o culoare precum #3A7BDE';

  @override
  String get colorCopyHex => 'Copiază codul hex';

  @override
  String get colorHexCopied => 'Copiat';

  @override
  String get colorPickerCurrent => 'Culoarea actuală, atinge pentru a reveni';

  @override
  String get colorPickerCurrentMac =>
      'Culoarea actuală, fă clic pentru a reveni';

  @override
  String get colorPickerNew => 'Culoare nouă';

  @override
  String get colorHue => 'Nuanță';

  @override
  String get colorSaturationBrightness => 'Saturație și luminozitate';

  @override
  String colorSaturationBrightnessValue(int saturation, int brightness) {
    return 'Saturație $saturation%, luminozitate $brightness%';
  }

  @override
  String get colorReorder => 'Trage pentru reordonare';

  @override
  String colorPaletteCapCount(int count, int max) {
    return '$count din $max';
  }

  @override
  String get colorModeSquare => 'Pătrat';

  @override
  String get colorModeWheel => 'Roată';

  @override
  String get colorBrightness => 'Luminozitate';

  @override
  String get colorHueSaturation => 'Nuanță și saturație';

  @override
  String colorHueSaturationValue(int hue, int saturation) {
    return 'Nuanță $hue°, saturație $saturation%';
  }

  @override
  String colorShowAll(int count) {
    return 'Arată încă $count culori';
  }

  @override
  String get eventColorCategoryDefault => 'Culoarea categoriei';

  @override
  String get dayListModeList => 'Listă';

  @override
  String get dayListModeMonth => 'Lună';

  @override
  String get dayListModeYear => 'An';

  @override
  String get dayListBackToYear => 'Înapoi la luni';

  @override
  String get dayListWholeMonth => 'Toată luna';

  @override
  String get dayListEmptyMonth => 'Nimic în această lună';

  @override
  String get dayListEmptyRange => 'Nimic în acest interval';

  @override
  String get renderErrorTitle =>
      'Această parte a ecranului nu a putut fi afișată';

  @override
  String renderErrorDetail(String error) {
    return 'Trage în jos sau mergi înapoi pentru a închide. Detalii: $error';
  }

  @override
  String get dayListPreviousMonth => 'Luna anterioară';

  @override
  String get dayListNextMonth => 'Luna următoare';

  @override
  String get dayListScopeUpcoming => 'Urmează';

  @override
  String get dayListScopeThisYear => 'Anul acesta';

  @override
  String get dayListScopeCalendarYear => 'An calendaristic';

  @override
  String get calendarOverview => 'Sumar';

  @override
  String get calendarOverviewDesc => 'Evenimente pe categorii, an de an';

  @override
  String get calendarViewMenuTooltip => 'Schimbă vizualizarea';

  @override
  String get overviewPeriod => 'Perioadă';

  @override
  String get overviewPeriodThisWeek => 'Săptămâna aceasta';

  @override
  String get overviewPeriodThisMonth => 'Luna aceasta';

  @override
  String get overviewPeriodLast12Months => 'Ultimele 12 luni';

  @override
  String get overviewPeriodLast90Days => 'Ultimele 90 de zile';

  @override
  String get overviewPeriodAllTime => 'Toată perioada';

  @override
  String get overviewPeriodPrevious => 'Perioada anterioară';

  @override
  String get overviewPeriodNext => 'Perioada următoare';

  @override
  String overviewPeriodHome(String period) {
    return 'Înapoi la $period';
  }

  @override
  String overviewCategoryTotal(String label, int count) {
    return '$label $count';
  }

  @override
  String get overviewListOptions => 'Opțiuni listă';

  @override
  String get overviewOrder => 'Ordine';

  @override
  String get overviewOrderOldestFirst => 'Cele mai vechi întâi';

  @override
  String get overviewOrderNewestFirst => 'Cele mai noi întâi';

  @override
  String get overviewRows => 'Rânduri';

  @override
  String get overviewRowsEveryOccurrence => 'Fiecare apariție';

  @override
  String get overviewRowsPerEvent => 'Unul pe eveniment';

  @override
  String get overviewViewsTitle => 'Vizualizări salvate';

  @override
  String get overviewViewSaveCurrent => 'Salvează lista curentă';

  @override
  String overviewViewSaved(String name) {
    return 'Salvat ca „$name”';
  }

  @override
  String get overviewViewUpdate => 'Actualizează la lista curentă';

  @override
  String get overviewViewDelete => 'Șterge vizualizarea salvată';

  @override
  String overviewViewDeleteConfirm(String name) {
    return 'Ștergi „$name”? Evenimentele listate rămân neatinse.';
  }

  @override
  String get overviewViewActions => 'Opțiuni pentru vizualizarea salvată';

  @override
  String overviewViewLimitReached(int count) {
    return 'Poți salva până la $count de vizualizări';
  }

  @override
  String get overviewViewSearchHint => 'Caută vizualizări salvate';

  @override
  String get overviewViewNoMatches =>
      'Nicio vizualizare salvată nu se potrivește căutării';

  @override
  String get overviewEmptyPeriod => 'Nimic în această perioadă';

  @override
  String get overviewLoading => 'Se încarcă mai multe…';

  @override
  String overviewCapReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Intrări afișate: primele $countString. Restrânge perioada ca să vezi restul.';
  }

  @override
  String overviewEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de evenimente',
      few: '$count evenimente',
      one: '1 eveniment',
    );
    return '$_temp0';
  }

  @override
  String overviewFastCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de posturi',
      few: '$count posturi',
      one: '1 post',
    );
    return '$_temp0';
  }

  @override
  String overviewEventSpan(String first, String last) {
    return '$first – $last';
  }

  @override
  String get overviewScrubberLabel => 'Derulează pe luni';

  @override
  String get overviewYearScrubberLabel => 'Derulează pe ani';

  @override
  String get datePickerApply => 'Aplică';

  @override
  String get datePickerRangeNone => 'Alege ziua de început';

  @override
  String get dayListJumpToToday => 'Luna aceasta';

  @override
  String dayListMissedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de ratate',
      few: '$count ratate',
      one: '1 ratată',
    );
    return '$_temp0';
  }

  @override
  String get editorZoneToggleTask => 'Comută sarcina';

  @override
  String get editorZoneOpenLink => 'Deschide linkul';

  @override
  String get editorZoneOpenMoney => 'Deschide detaliile registrului';

  @override
  String get editorZoneSearchTag => 'Caută tagul';

  @override
  String get editorZoneOpenWikiLink => 'Deschide nota asociată';

  @override
  String editorZoneToggleTaskNamed(String task) {
    return 'Comută sarcina: $task';
  }

  @override
  String editorZoneOpenLinkNamed(String link) {
    return 'Deschide linkul: $link';
  }

  @override
  String editorZoneOpenWikiLinkNamed(String note) {
    return 'Deschide nota asociată: $note';
  }

  @override
  String editorZoneSearchTagNamed(String tag) {
    return 'Caută tagul: $tag';
  }

  @override
  String get showAncestors => 'Arată folderele părinte';

  @override
  String get labelAction => 'Etichetă';

  @override
  String get labelSelected => 'Etichetă';

  @override
  String get labelNone => 'Fără etichetă';

  @override
  String get labelRed => 'Roșu';

  @override
  String get labelOrange => 'Portocaliu';

  @override
  String get labelYellow => 'Galben';

  @override
  String get labelGreen => 'Verde';

  @override
  String get labelTeal => 'Turcoaz';

  @override
  String get labelBlue => 'Albastru';

  @override
  String get labelPink => 'Roz';

  @override
  String labelSemantics(String color) {
    return 'Etichetă $color';
  }

  @override
  String get labelStyle => 'Stil etichetă';

  @override
  String get labelStyleDesc =>
      'Cum își arată culoarea în listă o notiță sau un folder cu etichetă';

  @override
  String get labelStyleDot => 'Punct';

  @override
  String get labelStyleStripe => 'Dungă laterală';

  @override
  String get labelStyleKeywords =>
      'culoare, etichetă, punct, dungă, margine, marcaj';

  @override
  String labelledNotesHeader(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names · $count de notițe',
      few: '$names · $count notițe',
      one: '$names · 1 notiță',
    );
    return '$_temp0';
  }

  @override
  String get alarmPageTitle => 'Alarmă';

  @override
  String get alarmTestTitle => 'Alarmă de test';

  @override
  String get alarmStop => 'Oprește';

  @override
  String alarmSnoozeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Amână $count de min',
      few: 'Amână $count min',
      one: 'Amână 1 min',
    );
    return '$_temp0';
  }

  @override
  String get alarmOpenEvent => 'Deschide evenimentul';

  @override
  String get alarmKeep => 'Păstrează';

  @override
  String get alarmKeepEvent => 'Păstrează evenimentul';

  @override
  String get alarmKeptEvent => 'Evenimentul va fi păstrat';

  @override
  String get alarmRemoveAfterCaption => 'Oprirea elimină și evenimentul';

  @override
  String alarmSwitchDatabase(String name) {
    return 'Comută la $name';
  }

  @override
  String alarmDatabaseSwitchedTitle(String name) {
    return 'Ai comutat la $name';
  }

  @override
  String get alarmDatabaseSwitchedBody =>
      'Închide ANTA și deschide-o din nou ca să vezi evenimentul. Alarma sună până o oprești.';

  @override
  String get calendarAlertsSection => 'Alerte';

  @override
  String get alertsNotifications => 'Notificări';

  @override
  String get alertsNotificationsDesc =>
      'Necesare pentru ca notificările evenimentelor și alarmele să apară';

  @override
  String get alertsFullScreenAlarms => 'Alarme pe tot ecranul';

  @override
  String get alertsFullScreenAlarmsDesc =>
      'Permite unei alarme să preia ecranul blocat';

  @override
  String get alertsBattery => 'Baterie nerestricționată';

  @override
  String get alertsBatteryDesc =>
      'Restricțiile de baterie pot întârzia sau anula o alarmă';

  @override
  String get alertsPermissionOn => 'Activ';

  @override
  String get alertsPermissionOff => 'Inactiv';

  @override
  String get alertsTurnOn => 'Activează';

  @override
  String get alertsOpenSettings => 'Deschide setările';

  @override
  String get alertsSnoozeLength => 'Durata amânării';

  @override
  String alertsSnoozeLengthDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Amânarea mută alerta cu $count de minute',
      few: 'Amânarea mută alerta cu $count minute',
      one: 'Amânarea mută alerta cu 1 minut',
    );
    return '$_temp0';
  }

  @override
  String get alertsSilenceAfter => 'Oprire automată după';

  @override
  String alertsSilenceAfterDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'O alarmă fără răspuns se oprește după $count de minute',
      few: 'O alarmă fără răspuns se oprește după $count minute',
      one: 'O alarmă fără răspuns se oprește după 1 minut',
    );
    return '$_temp0';
  }

  @override
  String get alertsNoticeLead => 'Anunț înainte de alarmă';

  @override
  String alertsNoticeLeadDesc(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Un anunț discret cu $count de minute înainte de alarmă, cu Sari și Deschide',
      few:
          'Un anunț discret cu $count minute înainte de alarmă, cu Sari și Deschide',
      one: 'Un anunț discret cu 1 minut înainte de alarmă, cu Sari și Deschide',
    );
    return '$_temp0';
  }

  @override
  String get alertsNoticeLeadOff => 'Oprit – fără anunț înainte de alarmă';

  @override
  String alertsNoticeLeadHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Un anunț discret cu $count de ore înainte de alarmă, cu Sari și Deschide',
      few:
          'Un anunț discret cu $count ore înainte de alarmă, cu Sari și Deschide',
      one: 'Un anunț discret cu 1 oră înainte de alarmă, cu Sari și Deschide',
    );
    return '$_temp0';
  }

  @override
  String alertsUpcomingTitle(String time) {
    return 'Alarmă la $time';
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
  String get alertsSkipAction => 'Sari';

  @override
  String get alertsOpenAction => 'Deschide';

  @override
  String get alertsSessionInProgress => 'Sesiune în curs';

  @override
  String alertsSessionUntil(String time) {
    return 'Până la $time';
  }

  @override
  String get alertsSessionOpenNote => 'Deschide notița';

  @override
  String alertsSkippedSnack(String title) {
    return 'Ai sărit peste $title';
  }

  @override
  String get alertsRecent => 'Recente';

  @override
  String get alertsHistoryRemoved => 'Eveniment eliminat';

  @override
  String get alertsOutcomeRang => 'A sunat';

  @override
  String get alertsOutcomeStopped => 'Oprită';

  @override
  String get alertsOutcomeSnoozed => 'Amânată';

  @override
  String get alertsOutcomeMissed => 'Ratată';

  @override
  String get alertsOutcomeDelivered => 'Livrată';

  @override
  String get alertsForceStopNote =>
      'Oprirea forțată a ANTA dezactivează toate alarmele până când redeschizi aplicația.';

  @override
  String get alertsTestAlarm => 'Alarmă de test în 10 s';

  @override
  String get alertsTestAlarmScheduled =>
      'Alarmă de test setată peste 10 secunde';

  @override
  String get alertsTestAlarmFailed => 'Alarma nu a putut fi programată';

  @override
  String get alertsReminderChannel => 'Notificări';

  @override
  String get alertsReminderChannelDesc =>
      'Notificări pentru evenimente, de amânat sau de închis';

  @override
  String get alertsAlarmChannel => 'Alarme';

  @override
  String get alertsAlarmChannelDesc =>
      'Alarme pentru evenimente, care sună până le oprești';

  @override
  String get alertsQuietChannel => 'Anunțuri discrete';

  @override
  String get alertsQuietChannelDesc =>
      'Anunțuri pentru alarme viitoare sau ratate și sesiunea în curs, mereu fără sunet';

  @override
  String get alertsDigestChannel => 'Rezumate';

  @override
  String get alertsDigestChannelDesc =>
      'Rezumate grupate ale evenimentelor viitoare';

  @override
  String get digestAllCategories => 'Evenimente';

  @override
  String digestCategoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de categorii',
      few: '$count categorii',
      one: '1 categorie',
    );
    return '$_temp0';
  }

  @override
  String digestCountPeriod(int count, String period) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de evenimente $period',
      few: '$count evenimente $period',
      one: '1 eveniment $period',
      zero: 'Niciun eveniment $period',
    );
    return '$_temp0';
  }

  @override
  String get digestPeriodToday => 'azi';

  @override
  String get digestPeriodTomorrow => 'mâine';

  @override
  String get digestPeriodThisWeek => 'săptămâna aceasta';

  @override
  String get digestPeriodNextWeek => 'săptămâna viitoare';

  @override
  String get digestPeriodThisMonth => 'luna aceasta';

  @override
  String get digestPeriodNextMonth => 'luna viitoare';

  @override
  String digestPeriodSpan(String start, String end) {
    return 'din $start până pe $end';
  }

  @override
  String digestMoreCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count în plus',
      few: '+$count în plus',
      one: '+1 în plus',
    );
    return '$_temp0';
  }

  @override
  String get digestsAdd => 'Adaugă un rezumat';

  @override
  String get digestNew => 'Rezumat nou';

  @override
  String get digestEdit => 'Editează rezumatul';

  @override
  String get digestShows => 'Arată';

  @override
  String get digestShowsUpcoming => 'Ce urmează';

  @override
  String get digestShowsWeekReport => 'Săptămâna încheiată';

  @override
  String get digestShowsMonthReport => 'Luna încheiată';

  @override
  String get digestEvery => 'Frecvență';

  @override
  String get digestOn => 'Ziua';

  @override
  String digestOnDayOfMonth(String day) {
    String _temp0 = intl.Intl.selectLogic(day, {'other': '$day'});
    return '$_temp0';
  }

  @override
  String get digestAt => 'La ora';

  @override
  String get digestCovers => 'Acoperă';

  @override
  String get digestCoversSameDay => 'Din ziua respectivă';

  @override
  String get digestCoversNextDay => 'Din ziua următoare';

  @override
  String get digestIncludeEmpty => 'Și când e gol';

  @override
  String get digestIncludeEmptyDesc => 'Trimite-l și când nu e nimic programat';

  @override
  String digestNext(String when, String count) {
    return 'Următorul: $when · $count';
  }

  @override
  String get digestNextNone => 'Încă nimic de trimis';

  @override
  String get digestUnreadable => 'Salvat de o versiune mai nouă a aplicației';

  @override
  String digestNextFire(String when) {
    return 'următorul $when';
  }

  @override
  String digestOverLimit(int count) {
    return 'neprogramat, cel mult $count rezumate';
  }

  @override
  String get digestDelete => 'Șterge rezumatul';

  @override
  String get digestDeleteConfirm => 'Ștergi acest rezumat?';

  @override
  String digestLimitReached(int count) {
    return 'Poți păstra până la $count rezumate';
  }

  @override
  String digestDescribeDaily(String time) {
    return 'Zilnic la $time';
  }

  @override
  String digestDescribeWeekly(String weekday, String time) {
    return 'Săptămânal, $weekday, la $time';
  }

  @override
  String digestDescribeMonthly(String day, String time) {
    return 'Lunar, pe $day, la $time';
  }

  @override
  String digestDescribeWeeklyReport(String weekday, String time) {
    return 'Raport săptămânal, $weekday, la $time';
  }

  @override
  String digestDescribeMonthlyReport(String day, String time) {
    return 'Raport lunar, pe $day, la $time';
  }

  @override
  String get digestReportWeeklyTitle => 'Raport săptămânal';

  @override
  String get digestReportMonthlyTitle => 'Raport lunar';

  @override
  String get digestPeriodLastWeek => 'săptămâna trecută';

  @override
  String get digestPeriodLastMonth => 'luna trecută';

  @override
  String get digestReportReadyWeek => 'Raportul săptămânii trecute este gata';

  @override
  String get digestReportReadyMonth => 'Raportul lunii trecute este gata';

  @override
  String digestReportSummary(String categories, String facts) {
    return '$categories — $facts';
  }

  @override
  String get reportDigestGoalsLead => 'Obiective';

  @override
  String get reportDigestDueLead => 'Scadente';

  @override
  String reportDigestGoalMet(String name, String value, String target) {
    return '$name $value din $target ✓';
  }

  @override
  String reportDigestGoalOver(String name, String value, String target) {
    return '$name $value (peste $target)';
  }

  @override
  String reportDigestGoalPace(String name, String value, String target) {
    return '$name $value din $target';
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
  String get alertsDoneAction => 'Gata';

  @override
  String get eventAlerts => 'Alerte';

  @override
  String get eventAlertAdd => 'Adaugă alertă';

  @override
  String get eventAlertRemove => 'Elimină alerta';

  @override
  String get eventAlertRemoveAfter => 'Elimină după ce sună';

  @override
  String get eventAlertRemoveAfterHint =>
      'Evenimentul se șterge când oprești alarma. Poți anula imediat după.';

  @override
  String get eventAlert => 'Alertă';

  @override
  String get eventAlertTypeSection => 'Tip';

  @override
  String get eventAlertModeNotify => 'Notificare';

  @override
  String get eventAlertModeRing => 'Alarmă';

  @override
  String get eventAlertNotifyHint =>
      'Stă în bara de notificări, cu Amână și Gata. Modul silențios și Focus se aplică.';

  @override
  String get eventAlertRingHint =>
      'Sună pe canalul de alarmă până o oprești sau o amâni.';

  @override
  String get eventAlertFullScreenOff =>
      'Alarmele pe tot ecranul sunt dezactivate, așa că aceasta sună ca banner.';

  @override
  String get eventAlertWhenSection => 'Când';

  @override
  String get eventAlertCustom => 'Personalizat';

  @override
  String get eventAlertCustomItem => 'Personalizat…';

  @override
  String get eventAlertUnitMinutes => 'Minute';

  @override
  String get eventAlertUnitHours => 'Ore';

  @override
  String get eventAlertUnitDays => 'Zile';

  @override
  String get eventAlertOffsetDecrement => 'Mai puțin timp înainte';

  @override
  String get eventAlertOffsetIncrement => 'Mai mult timp înainte';

  @override
  String get eventAlertOnTheDay => 'În ziua respectivă';

  @override
  String get eventAlertTheDayBefore => 'Cu o zi înainte';

  @override
  String get eventAlertAWeekBefore => 'Cu o săptămână înainte';

  @override
  String get eventAlertTimeOfDay => 'Ora';

  @override
  String eventAlertNext(String time) {
    return 'Următoarea $time';
  }

  @override
  String eventAlertFromCategory(String category) {
    return 'Din $category';
  }

  @override
  String get eventCategoryAlerts => 'Alertele categoriei';

  @override
  String eventCategoryAlertsDesc(String category) {
    return 'Folosește alertele setate pentru $category';
  }

  @override
  String get categoryAlertsHint =>
      'Fiecare eveniment din această categorie primește aceste alerte.';

  @override
  String categoryAlertTimedCaption(String when) {
    return 'Evenimente cu oră: $when';
  }

  @override
  String get categorySectionInUse => 'În uz';

  @override
  String get categorySectionArchived => 'Arhivate';

  @override
  String get categoryRowArchived => 'Arhivată';

  @override
  String get categoryCaptionBuiltIn => 'Integrată';

  @override
  String get categoryCaptionAlertsOn => 'Alerte active';

  @override
  String get categoryActions => 'Opțiunile categoriei';

  @override
  String categoryReorderLabel(String name) {
    return 'Reordonează $name';
  }

  @override
  String get categoryMoveUp => 'Mută în sus';

  @override
  String get categoryMoveDown => 'Mută în jos';

  @override
  String get categoryReorderLockedHint => 'Golește căutarea pentru a reordona';

  @override
  String get categoryArchive => 'Arhivează';

  @override
  String get categoryRestore => 'Restaurează';

  @override
  String get categoryDeleteEllipsis => 'Șterge…';

  @override
  String get categoryDeleteMoveTo => 'Mută evenimentele în';

  @override
  String categoryDeleteImpactAlerts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de alerte',
      few: '$count alerte',
      one: '1 alertă',
    );
    return '$_temp0';
  }

  @override
  String categoryDeleteImpactTemplates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de șabloane',
      few: '$count șabloane',
      one: '1 șablon',
    );
    return '$_temp0';
  }

  @override
  String categoryDeleteConsequences(String name) {
    return 'Vizualizările salvate, rezumatele și rapoartele care aleg doar $name nu arată nimic până alegi din nou.';
  }

  @override
  String get categoryDeleteAlertsRemoved => 'Alertele ei se șterg.';

  @override
  String get categoryDeleteTemplatesMove =>
      'Șabloanele ei se mută odată cu evenimentele.';

  @override
  String eventAlertCountdown(String kind, String duration) {
    return '$kind în $duration';
  }

  @override
  String eventAlertCountdownDays(int count, String kind) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$kind în $count de zile',
      few: '$kind în $count zile',
      one: '$kind într-o zi',
    );
    return '$_temp0';
  }

  @override
  String eventAlertCountdownDaysHours(int days, String kind, int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$kind în $days de zile și $hours h',
      few: '$kind în $days zile și $hours h',
      one: '$kind într-o zi și $hours h',
    );
    return '$_temp0';
  }

  @override
  String get eventRemovedAfterAlert => 'se elimină după ce sună';

  @override
  String get eventAlertEventRemoved => 'Eveniment eliminat';

  @override
  String get alertsDefaultTimed => 'Evenimente cu oră';

  @override
  String get alertsDefaultTimedDesc =>
      'Alerta cu care pornește un eveniment nou cu oră';

  @override
  String get alertsDefaultAllDay => 'Evenimente de o zi';

  @override
  String get alertsDefaultAllDayDesc =>
      'Alerta cu care pornește un eveniment nou de o zi întreagă';

  @override
  String get alertsDefaultNone => 'Fără alertă';

  @override
  String get alertsDefaultRemove => 'Fără alertă implicită';

  @override
  String get alertSettingsTitle => 'Setări alerte';

  @override
  String get alertSettingsSectionDefaults => 'Valori implicite';

  @override
  String get alertSettingsSectionTiming => 'Sunet și temporizare';

  @override
  String get alertSettingsCategoriesRow => 'Alerte pe categorie';

  @override
  String get alertSettingsCategoriesDesc => 'Setate pe fiecare categorie';

  @override
  String get fastingSettingsTitle => 'Post';

  @override
  String get fastingSectionTraditions => 'Tradiții';

  @override
  String get fastingLookRow => 'Aspect în calendar';

  @override
  String get fastingGreatFastsOffDesc =>
      'Oprit: doar zilele tale săptămânale de post, tot anul';

  @override
  String get fastingPracticeRow => 'Rânduiala ta';

  @override
  String get fastingTraditionsOff => 'Oprit';

  @override
  String get alertsSound => 'Sunet alarmă';

  @override
  String get alertsSoundDesc =>
      'Ce sună o alarmă când alerta nu indică niciun sunet';

  @override
  String get alertSoundUseAppSetting => 'Folosește setarea aplicației';

  @override
  String get alertSoundPhoneDefault => 'Alarma implicită a telefonului';

  @override
  String get alertSoundChooseFromPhone => 'Alege din telefon';

  @override
  String get alertSoundFromPhone => 'Sunet din telefon';

  @override
  String get alertSoundUnavailable =>
      'Indisponibil pe acest telefon – sună alarma implicită a telefonului';

  @override
  String get alertSoundPickerUnavailable =>
      'Acest telefon nu are selector de sunete';

  @override
  String get alertsTitle => 'Alerte';

  @override
  String get alertsRowDesc => 'Notificări și alarme viitoare';

  @override
  String get alertsEmpty => 'Nicio alertă viitoare';

  @override
  String get alertsEmptyDesc =>
      'Adaugă o notificare sau o alarmă unui eveniment și apare aici.';

  @override
  String get alertsNotificationsOffBanner =>
      'Notificările sunt oprite. Notificările evenimentelor nu apar, iar o alarmă sună fără să aprindă ecranul.';

  @override
  String get alertsFullScreenOffBanner =>
      'Alarmele pe tot ecranul sunt oprite. Pe telefonul blocat, alarmele apar ca banner.';

  @override
  String alertsSnoozedRow(String alert) {
    return 'Amânată · $alert';
  }

  @override
  String get alertsCancelSnooze => 'Anulează amânarea';

  @override
  String alertsToggleLabel(String title) {
    return 'Alertă pentru $title';
  }

  @override
  String get alertsCancelAlarm => 'Anulează alarma';

  @override
  String alertsCancelAlarmConfirm(String title) {
    return '„$title” este eliminat după ce sună, așa că anularea alarmei elimină evenimentul.';
  }

  @override
  String get permissionsTitle => 'Permisiuni';

  @override
  String get permissionsRowDesc => 'Ce are voie ANTA pe acest dispozitiv';

  @override
  String permissionsRowAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de permisiuni sunt oprite',
      few: '$count permisiuni sunt oprite',
      one: '1 permisiune este oprită',
    );
    return '$_temp0';
  }

  @override
  String get settingsHubTitle => 'Setări';

  @override
  String get settingsHubRowDesc => 'Tot ce poți schimba';

  @override
  String get howToUseAnta => 'Cum folosești ANTA';

  @override
  String get guidePhoneNote => 'Ghidurile arată ANTA pe telefon.';

  @override
  String get calendarReportRowDesc => 'Cum a mers o săptămână sau o lună';

  @override
  String get calendarChecks => 'Verificări';

  @override
  String get calendarChecksRowDesc =>
      'Reguli pe care le respecți, săptămână de săptămână';

  @override
  String get calendarCheckAdd => 'Adaugă verificare';

  @override
  String get calendarCheckEmpty =>
      'O verificare este o regulă pe care o respecți — cardio de 5 ori pe săptămână, de exemplu. În fiecare zi, săptămână, lună sau an, este respectată sau ratată.';

  @override
  String calendarCheckAddFull(int max) {
    return 'Ai $max de verificări — șterge una ca să adaugi alta';
  }

  @override
  String get calendarCheckSaveFailed => 'Verificarea nu a putut fi salvată';

  @override
  String get calendarCheckDeleteFailed => 'Verificarea nu a putut fi ștearsă';

  @override
  String calendarCheckSummaryKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de respectate',
      few: '$count respectate',
      one: '1 respectată',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckSummaryMissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de ratate',
      few: '$count ratate',
      one: '1 ratată',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckSummaryOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count în curs',
      few: '$count în curs',
      one: '1 în curs',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckScaleTooltip => 'Săptămână, lună sau an';

  @override
  String get calendarCheckEveryDay => 'În fiecare zi';

  @override
  String get calendarCheckEveryWeek => 'În fiecare săptămână';

  @override
  String get calendarCheckEveryMonth => 'În fiecare lună';

  @override
  String get calendarCheckEveryYear => 'În fiecare an';

  @override
  String get calendarCheckPausedSection => 'În pauză';

  @override
  String get calendarCheckToday => 'Azi';

  @override
  String get calendarCheckYears => 'Ani';

  @override
  String calendarCheckLeaveOut(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Nu număra ziua aceasta',
      'week': 'Nu număra săptămâna aceasta',
      'month': 'Nu număra luna aceasta',
      'year': 'Nu număra anul acesta',
      'other': 'Nu număra perioada aceasta',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckCountAgain(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Numără din nou ziua aceasta',
      'week': 'Numără din nou săptămâna aceasta',
      'month': 'Numără din nou luna aceasta',
      'year': 'Numără din nou anul acesta',
      'other': 'Numără din nou perioada aceasta',
    });
    return '$_temp0';
  }

  @override
  String get calendarCheckNothingCounted => 'Nimic numărat';

  @override
  String calendarCheckSampleAdded(String value) {
    return '+$value';
  }

  @override
  String get calendarCheckSampleAddedMissed => '+1 ratat';

  @override
  String get calendarCheckSampleMissed => 'ratat';

  @override
  String get calendarCheckSamplePlanned => 'planificat';

  @override
  String get calendarCheckSampleNoNumber => 'niciun număr găsit';

  @override
  String calendarCheckSampleSpokenAdded(String value) {
    return 'a adăugat $value';
  }

  @override
  String calendarCheckSampleTicked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de bifate',
      few: '$count bifate',
      one: '1 bifată',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckSoFar => 'Până acum';

  @override
  String get calendarCheckStreak => 'Serie';

  @override
  String get calendarCheckSince => 'Din';

  @override
  String calendarCheckPeriodCount(int count, String period) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(period, {
      'day': 'zi',
      'week': 'săptămână',
      'month': 'lună',
      'year': 'an',
      'other': 'perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de $_temp0',
      few: '$countString $_temp1',
      one: '1 $_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckStreakBest(int best) {
    final intl.NumberFormat bestNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String bestString = bestNumberFormat.format(best);

    return 'record $bestString';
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
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(period, {
      'day': 'zi',
      'week': 'săptămână',
      'month': 'lună',
      'year': 'an',
      'other': 'perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$keptString din $totalString de $_temp0',
      few: '$keptString din $totalString $_temp1',
      one: '$keptString din 1 $_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckKeptCount(int kept, int total) {
    return '$kept din $total respectate';
  }

  @override
  String calendarCheckSpanOfYear(String span, String year) {
    return '$span $year';
  }

  @override
  String get calendarCheckPause => 'Pune pe pauză';

  @override
  String get calendarCheckResume => 'Reia';

  @override
  String get calendarCheckDuplicate => 'Duplică';

  @override
  String calendarCheckCopyName(String name) {
    return '$name (copie)';
  }

  @override
  String get calendarCheckOpensEditorHint => 'Deschide editorul';

  @override
  String get calendarCheckOpensEventHint => 'Deschide evenimentul';

  @override
  String get calendarCheckUnnamed => 'Verificare';

  @override
  String get calendarCheckStateKept => 'Respectat';

  @override
  String get calendarCheckStateOpen => 'În curs';

  @override
  String get calendarCheckStateOnCourse => 'Pe drumul bun';

  @override
  String get calendarCheckStateBehind => 'În urmă';

  @override
  String get calendarCheckStateNotCounted => 'Nu se numără';

  @override
  String get calendarCheckStatePaused => 'În pauză';

  @override
  String get calendarCheckNewerVersion => 'Creată de o versiune mai nouă';

  @override
  String calendarCheckTimes(String comparison, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'cel mult de $countString de ori',
      few: 'cel mult de $countString ori',
      one: 'cel mult o dată',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'cel puțin de $countString de ori',
      few: 'cel puțin de $countString ori',
      one: 'cel puțin o dată',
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
      other: 'cel mult $countString de zile',
      few: 'cel mult $countString zile',
      one: 'cel mult 1 zi',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'cel puțin $countString de zile',
      few: 'cel puțin $countString zile',
      one: 'cel puțin 1 zi',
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
      other: 'cel mult $countString de ratate',
      few: 'cel mult $countString ratate',
      one: 'cel mult 1 ratată',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'cel puțin $countString de ratate',
      few: 'cel puțin $countString ratate',
      one: 'cel puțin 1 ratată',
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
      other: 'cel mult $countString de sarcini',
      few: 'cel mult $countString sarcini',
      one: 'cel mult 1 sarcină',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'cel puțin $countString de sarcini',
      few: 'cel puțin $countString sarcini',
      one: 'cel puțin 1 sarcină',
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
      'atMost': 'cel mult $amount',
      'other': 'cel puțin $amount',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckNumberUse(String label, String use) {
    String _temp0 = intl.Intl.selectLogic(use, {
      'average': '$label, medie',
      'highest': '$label, maxim',
      'lowest': '$label, minim',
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
      'atMost': '$label cel mult $threshold',
      'other': '$label cel puțin $threshold',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckPer(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'pe zi',
      'week': 'pe săptămână',
      'month': 'pe lună',
      'year': 'pe an',
      'other': 'pe perioadă',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckWithPeriod(String measure, String per) {
    return '$measure $per';
  }

  @override
  String calendarCheckContaining(String text) {
    return 'cu „$text”';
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
      other: '+$count de reguli',
      few: '+$count reguli',
      one: '+1 regulă',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckRulesOf(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$count din $total de reguli',
      few: '$count din $total reguli',
      one: '$count din 1 regulă',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckLimit(String limit) {
    return 'limită $limit';
  }

  @override
  String calendarCheckSpokenCount(int count, String measure) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.selectLogic(measure, {
      'days': 'zile',
      'tasks': 'sarcini',
      'missed': 'ratate',
      'other': 'ori',
    });
    String _temp1 = intl.Intl.selectLogic(measure, {
      'days': 'zile',
      'tasks': 'sarcini',
      'missed': 'ratate',
      'other': 'ori',
    });
    String _temp2 = intl.Intl.selectLogic(measure, {
      'days': '1 zi',
      'tasks': '1 sarcină',
      'missed': '1 ratată',
      'other': 'o dată',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de $_temp0',
      few: '$countString $_temp1',
      one: '$_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckCountsFromDay(String date) {
    return 'Se numără de la $date';
  }

  @override
  String calendarCheckKeptOf(int kept, int total, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(period, {
      'day': 'zi',
      'week': 'săptămână',
      'month': 'lună',
      'year': 'an',
      'other': 'perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Respectat $kept din $total de $_temp0',
      few: 'Respectat $kept din $total $_temp1',
      one: 'Respectat $kept din 1 $_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckOpenTail(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'azi în curs',
      'week': 'săptămâna aceasta în curs',
      'month': 'luna aceasta în curs',
      'year': 'anul acesta în curs',
      'other': 'perioada aceasta în curs',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckSpokenOf(String value, int target, String measure) {
    final intl.NumberFormat targetNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String targetString = targetNumberFormat.format(target);

    String _temp0 = intl.Intl.selectLogic(measure, {
      'days': 'zile',
      'tasks': 'sarcini',
      'missed': 'ratate',
      'other': 'ori',
    });
    String _temp1 = intl.Intl.selectLogic(measure, {
      'days': 'zile',
      'tasks': 'sarcini',
      'missed': 'ratate',
      'other': 'ori',
    });
    String _temp2 = intl.Intl.selectLogic(measure, {
      'days': '1 zi',
      'tasks': '1 sarcină',
      'missed': '1 ratată',
      'other': 'o dată',
    });
    String _temp3 = intl.Intl.pluralLogic(
      target,
      locale: localeName,
      other: '$value din $targetString de $_temp0',
      few: '$value din $targetString $_temp1',
      one: '$value din $_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckSpokenKept(int count, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'zile respectate',
      'week': 'săptămâni respectate',
      'month': 'luni respectate',
      'year': 'ani respectați',
      'other': 'perioade respectate',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'zile respectate',
      'week': 'săptămâni respectate',
      'month': 'luni respectate',
      'year': 'ani respectați',
      'other': 'perioade respectate',
    });
    String _temp2 = intl.Intl.selectLogic(period, {
      'day': 'zi respectată',
      'week': 'săptămână respectată',
      'month': 'lună respectată',
      'year': 'an respectat',
      'other': 'perioadă respectată',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de $_temp0',
      few: '$count $_temp1',
      one: '1 $_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckSpokenMissed(int count, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'year': 'ratați',
      'other': 'ratate',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'year': 'ratați',
      'other': 'ratate',
    });
    String _temp2 = intl.Intl.selectLogic(period, {
      'year': 'ratat',
      'other': 'ratată',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de $_temp0',
      few: '$count $_temp1',
      one: '1 $_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckSpokenNotCounted(int count, String period) {
    return '$count nu se numără';
  }

  @override
  String calendarCheckSpokenToCome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mai urmează $count',
      few: 'mai urmează $count',
      one: 'mai urmează 1',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckSpokenThis(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Azi',
      'week': 'Săptămâna aceasta',
      'month': 'Luna aceasta',
      'year': 'Anul acesta',
      'other': 'Acum',
    });
    return '$_temp0';
  }

  @override
  String get calendarCheckNew => 'Verificare nouă';

  @override
  String get calendarCheckEdit => 'Editează verificarea';

  @override
  String get calendarCheckNameHint => 'Nume';

  @override
  String get calendarCheckRules => 'Reguli';

  @override
  String get calendarCheckAddRule => 'Adaugă o regulă';

  @override
  String get calendarCheckSaveNeedsRule => 'Adaugă mai întâi o regulă';

  @override
  String get calendarCheckKeptWhen => 'Respectată când';

  @override
  String get calendarCheckMatchAll => 'Toate regulile';

  @override
  String get calendarCheckMatchAny => 'Oricare regulă';

  @override
  String get calendarCheckMatchNeedsRules => 'Are nevoie de două reguli';

  @override
  String get calendarCheckCountsFrom => 'Se numără de la';

  @override
  String get calendarCheckStartFirstEvent => 'Primul eveniment';

  @override
  String get calendarCheckStartCreated => 'Crearea ei';

  @override
  String calendarCheckStartThisPeriod(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Azi',
      'week': 'Săptămâna aceasta',
      'month': 'Luna aceasta',
      'year': 'Anul acesta',
      'other': 'Acum',
    });
    return '$_temp0';
  }

  @override
  String get calendarCheckStartDate => 'O dată…';

  @override
  String get calendarCheckResult => 'Rezultat';

  @override
  String get calendarCheckReminder => 'Memento';

  @override
  String get calendarCheckNoticeOff => 'Oprit';

  @override
  String get calendarCheckReminderUnavailable => 'Nicio regulă „cel puțin”';

  @override
  String get calendarCheckDelete => 'Șterge verificarea';

  @override
  String get calendarCheckDeleteTitle => 'Ștergi această verificare?';

  @override
  String get calendarCheckDeleteBody =>
      'Istoricul ei dispare odată cu ea. Evenimentele rămân.';

  @override
  String get calendarCheckNeedsCategory => 'Are nevoie de o categorie';

  @override
  String get calendarCheckEveryCategory => 'Orice categorie';

  @override
  String calendarCheckCategoriesGone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de șterse',
      few: '$count șterse',
      one: '$count ștearsă',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckCategoriesPickerCaption =>
      'Fără bifă se numără orice categorie';

  @override
  String get calendarCheckRuleNew => 'Regulă nouă';

  @override
  String get calendarCheckRuleEdit => 'Editează regula';

  @override
  String get calendarCheckRuleCountedSection => 'Ce se numără';

  @override
  String get calendarCheckContainsHint => 'Doar cu textul…';

  @override
  String get calendarCheckCount => 'Măsură';

  @override
  String get calendarCheckMeasureMissedItem => 'Ședințe ratate';

  @override
  String get calendarCheckMeasureTasks => 'Sarcini bifate';

  @override
  String get calendarCheckMeasureNumber => 'Număr din text';

  @override
  String get calendarCheckMeasureNumberItem => 'Un număr din text';

  @override
  String get calendarCheckNumber => 'Număr';

  @override
  String get calendarCheckNumberNotSet => 'Nesetat';

  @override
  String get calendarCheckNumberPatternName => 'tipar';

  @override
  String get calendarCheckTargetSection => 'Țintă';

  @override
  String get calendarCheckUnitValue => 'Valoare';

  @override
  String get calendarCheckRuleRemove => 'Elimină regula';

  @override
  String get calendarCheckTargetEmpty => 'Introdu un număr';

  @override
  String get calendarCheckAtLeastZero =>
      'Cel puțin 0 e mereu respectat — pune mai mult';

  @override
  String calendarCheckDaysTooMany(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'O zi e doar o zi',
      'week': 'O săptămână are doar 7 zile',
      'month': 'O lună are cel mult 31 de zile',
      'year': 'Un an are cel mult 366 de zile',
      'other': 'Prea multe zile',
    });
    return '$_temp0';
  }

  @override
  String get calendarCheckNumberMissing => 'Alege numărul de citit';

  @override
  String get calendarCheckNumberTitle => 'Număr din text';

  @override
  String get calendarCheckPreviewSection => 'În evenimentele tale';

  @override
  String calendarCheckPreviewCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de găsite',
      few: '$countString găsite',
      one: '$countString găsit',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckPreviewNothing => 'Nimic găsit în ultimul an';

  @override
  String get calendarCheckReadBySection => 'Citit după';

  @override
  String get calendarCheckLabelHint => 'Etichetă, de ex. minute';

  @override
  String get calendarCheckLabelEmpty => 'Introdu o etichetă';

  @override
  String get calendarCheckPatternHint => 'Tipar';

  @override
  String get calendarCheckCustomPattern => 'Tipar propriu';

  @override
  String get calendarCheckCountAsSection => 'Socotit ca';

  @override
  String get calendarCheckUse => 'Folosește';

  @override
  String get calendarCheckUseHighest => 'Maxim';

  @override
  String get calendarCheckUseLowest => 'Minim';

  @override
  String get calendarCheckUseTimesAtLeast => 'De câte ori cel puțin';

  @override
  String get calendarCheckUseTimesAtMost => 'De câte ori cel mult';

  @override
  String get calendarCheckThreshold => 'Prag';

  @override
  String get calendarCheckPatternEmpty => 'Introdu un tipar';

  @override
  String calendarCheckPatternTooLong(int max) {
    return 'Tiparul are peste $max de caractere';
  }

  @override
  String get calendarCheckPatternInvalid => 'Acest tipar nu poate fi citit';

  @override
  String get calendarCheckPatternRanOut =>
      'Acest tipar durează prea mult la evenimentele tale';

  @override
  String get calendarCheckReading => 'Se citește…';

  @override
  String get calendarCheckPatternTooSlow =>
      'Acest tipar este prea mare — folosește numere mai mici';

  @override
  String get calendarCheckResultSub => 'La sfârșitul perioadei';

  @override
  String get calendarCheckReminderSub => 'Cât timp mai e ceva de făcut';

  @override
  String get calendarCheckReminderNeedsAtLeast =>
      'Are nevoie de o regulă „cel puțin”';

  @override
  String get calendarCheckNoticeWhen => 'Când';

  @override
  String get calendarCheckNoticeLastDay => 'În ultima zi';

  @override
  String get calendarCheckNoticeDayAfter => 'A doua zi';

  @override
  String get calendarCheckNoticeSameDay => 'În aceeași zi';

  @override
  String calendarCheckNoticeDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile înainte',
      few: '$count zile înainte',
      one: '1 zi înainte',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckReminderDaysBefore => 'Zile înainte';

  @override
  String get calendarCheckReminderEarlier => 'Mai devreme';

  @override
  String get calendarCheckReminderLater => 'Mai târziu';

  @override
  String calendarCheckReadResultOn(String day, String time) {
    return 'Rezultatul sosește $day la $time.';
  }

  @override
  String calendarCheckReadResultLastDay(String time) {
    return 'Rezultatul sosește în ultima zi a perioadei la $time.';
  }

  @override
  String calendarCheckReadResultDayAfter(String time) {
    return 'Rezultatul sosește a doua zi după perioadă la $time.';
  }

  @override
  String calendarCheckReadResultDaily(String time) {
    return 'Rezultatul sosește în fiecare zi la $time.';
  }

  @override
  String calendarCheckReadResultDailyNext(String time) {
    return 'Rezultatul fiecărei zile sosește a doua zi la $time.';
  }

  @override
  String calendarCheckReadReminderOn(String day, String time) {
    return 'Un memento $day la $time, doar cât timp mai e ceva de făcut.';
  }

  @override
  String calendarCheckReadReminderLastDay(String time) {
    return 'Un memento în ultima zi la $time, doar cât timp mai e ceva de făcut.';
  }

  @override
  String calendarCheckReadReminderBefore(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Un memento cu $count de zile înainte de sfârșit la $time, doar cât timp mai e ceva de făcut.',
      few:
          'Un memento cu $count zile înainte de sfârșit la $time, doar cât timp mai e ceva de făcut.',
      one:
          'Un memento cu 1 zi înainte de sfârșit la $time, doar cât timp mai e ceva de făcut.',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckReadReminderDaily(String time) {
    return 'Un memento în fiecare zi la $time, doar cât timp mai e ceva de făcut.';
  }

  @override
  String get calendarCheckReadNothing => 'Nu se trimite nimic.';

  @override
  String calendarCheckReadTen(int max) {
    return 'Deja $max verificări trimit notificări — aceasta așteaptă până se oprește una.';
  }

  @override
  String calendarCheckReadTenFull(int max) {
    return 'Deja $max verificări trimit notificări — oprește mai întâi una.';
  }

  @override
  String get calendarCheckReadPaused =>
      'Cât timp verificarea e în pauză, nu se trimite nimic.';

  @override
  String get calendarCheckReadReminderShadowed =>
      'Mementoul cade la aceeași oră — se trimite doar rezultatul.';

  @override
  String get calendarCheckRepeats => 'Frecvență';

  @override
  String calendarCheckRepeatEvery(int count, String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(unit, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(unit, {
      'day': 'În fiecare zi',
      'week': 'În fiecare săptămână',
      'month': 'În fiecare lună',
      'year': 'În fiecare an',
      'other': 'În fiecare perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'La fiecare $count de $_temp0',
      few: 'La fiecare $count $_temp1',
      one: '$_temp2',
    );
    return '$_temp3';
  }

  @override
  String get calendarCheckRepeatCustom => 'Personalizat…';

  @override
  String get calendarCheckRepeatOnce => 'O singură dată';

  @override
  String get calendarCheckUntil => 'Până la';

  @override
  String get calendarCheckUntilNone => 'Fără sfârșit';

  @override
  String get calendarCheckUntilDuration => 'O durată…';

  @override
  String get calendarCheckLengthEvery => 'La fiecare';

  @override
  String get calendarCheckLengthLasts => 'Durează';

  @override
  String get calendarCheckLengthUnit => 'Unitate';

  @override
  String get calendarCheckDurationTitle => 'Durată';

  @override
  String calendarCheckReadEach(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Fiecare zi se judecă separat.',
      'week': 'Fiecare săptămână se judecă separat.',
      'month': 'Fiecare lună se judecă separat.',
      'year': 'Fiecare an se judecă separat.',
      'other': 'Fiecare perioadă se judecă separat.',
    });
    return '$_temp0';
  }

  @override
  String calendarCheckReadThisPeriod(String range) {
    return 'Perioada aceasta: $range.';
  }

  @override
  String calendarCheckReadFirstPeriod(String range) {
    return 'Prima perioadă: $range.';
  }

  @override
  String calendarCheckReadLastEnds(String period, String date) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'year': 'Ultimul se încheie pe $date.',
      'other': 'Ultima se încheie pe $date.',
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
      other: '$countString de zile, judecate ca un întreg.',
      few: '$countString zile, judecate ca un întreg.',
      one: '1 zi, judecată ca un întreg.',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckReadUntilDay(String date) {
    return 'Până la $date.';
  }

  @override
  String get calendarCheckEndBeforeStart =>
      'Sfârșitul este înaintea începutului';

  @override
  String calendarCheckOnceTooLong(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'Cel mult $years de ani',
      few: 'Cel mult $years ani',
      one: 'Cel mult 1 an',
    );
    return '$_temp0';
  }

  @override
  String calendarCheckUntilTooLate(String date) {
    return 'Cel târziu $date';
  }

  @override
  String calendarCheckDaysTooManyIn(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Perioada are doar $countString de zile',
      few: 'Perioada are doar $countString zile',
      one: 'Perioada are doar 1 zi',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckCustomSection => 'Perioade personalizate';

  @override
  String get calendarCheckOnceSection => 'O singură dată';

  @override
  String get calendarCheckEndedSection => 'Încheiate';

  @override
  String get calendarCheckStateEnded => 'Încheiată';

  @override
  String calendarCheckEndedOn(String date) {
    return 'Încheiată pe $date';
  }

  @override
  String get calendarCheckThisPeriod => 'Perioada aceasta';

  @override
  String get calendarCheckPeriodsSection => 'Perioade';

  @override
  String calendarCheckLengthMax(int count, String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(unit, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(unit, {
      'day': 'zi',
      'week': 'săptămână',
      'month': 'lună',
      'year': 'an',
      'other': 'perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cel mult $count de $_temp0',
      few: 'Cel mult $count $_temp1',
      one: 'Cel mult 1 $_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckPerEvery(int count, String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(unit, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(unit, {
      'day': 'în fiecare zi',
      'week': 'în fiecare săptămână',
      'month': 'în fiecare lună',
      'year': 'în fiecare an',
      'other': 'în fiecare perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'la fiecare $count de $_temp0',
      few: 'la fiecare $count $_temp1',
      one: '$_temp2',
    );
    return '$_temp3';
  }

  @override
  String calendarCheckPerBy(String date) {
    return 'până la $date';
  }

  @override
  String get calendarCheckTimeframe => 'Interval';

  @override
  String get calendarCheckFrom => 'De la';

  @override
  String get calendarCheckLength => 'Durată';

  @override
  String calendarCheckLengthDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de zile',
      few: '$countString zile',
      one: '1 zi',
    );
    return '$_temp0';
  }

  @override
  String get calendarCheckWhatCounted => 'Ce s-a numărat';

  @override
  String get calendarCheckReadEnded =>
      'Nu se trimite nimic — verificarea s-a încheiat.';

  @override
  String get settingsHubSearchHint => 'Caută în setări';

  @override
  String get settingsSectionCalendar => 'Calendar';

  @override
  String get settingsSectionNotes => 'Notițe';

  @override
  String get settingsSectionApp => 'Aplicație';

  @override
  String get settingsSectionHowTo => 'Ghiduri';

  @override
  String get settingsRowCalendarDesc => 'Sărbători, filtrare, evenimente';

  @override
  String get settingsRowAppearanceDesc =>
      'Început de săptămână, celule, marcaje, culori';

  @override
  String get settingsRowAlertsDesc =>
      'Valori implicite, sunet, temporizare, permisiuni';

  @override
  String get settingsRowFastingDesc => 'Tradiții, rânduiala ta';

  @override
  String get calendarCategoriesRowDesc => 'Creează, ordonează, arhivează';

  @override
  String get settingsRowEditor => 'Editor și markdown';

  @override
  String get settingsRowEditorDesc =>
      'Scurtături, bară de instrumente, culori, vocabulare, bani';

  @override
  String get settingsRowCountersDesc => 'Contoare fixate și pe notiță';

  @override
  String get settingsRowGeneral => 'General';

  @override
  String get settingsRowGeneralDesc =>
      'Pornire, navigare, editor, salvare automată';

  @override
  String get settingsRowTheme => 'Temă';

  @override
  String get settingsRowDatabases => 'Baze de date și copii de rezervă';

  @override
  String get settingsRowDatabasesDesc => 'Comutare, export, import, ștergere';

  @override
  String get settingsRowSharingDesc =>
      'Cont, sincronizare și dispozitive împerecheate';

  @override
  String get permissionsCalendarRowDesc =>
      'Notificări, oră exactă, alarme pe tot ecranul, baterie';

  @override
  String get permissionsAllSet => 'Totul este în regulă';

  @override
  String get permissionsAllSetBody =>
      'ANTA are tot ce îi trebuie pe acest dispozitiv.';

  @override
  String get permissionsAttentionTitle =>
      'Alarmele și notificările nu pot funcționa încă';

  @override
  String get permissionsEssentialsOk => 'Cele esențiale sunt permise';

  @override
  String get permissionsRecommendedBody =>
      'Cele recomandate fac alarmele mai sigure.';

  @override
  String get permissionsEssentialSection => 'Esențiale';

  @override
  String get permissionsRecommendedSection => 'Recomandate';

  @override
  String get permissionsOptionsSection => 'Opțiuni';

  @override
  String get permissionExactAlarms => 'Alarme și mementouri';

  @override
  String get permissionExactAlarmsDesc =>
      'Permite alertelor să pornească exact la timp';

  @override
  String get permissionsLaunchCheck => 'Verifică la pornire';

  @override
  String get permissionsLaunchCheckDesc =>
      'Întreabă o dată când ceva esențial este oprit';

  @override
  String get permissionsSystemSettings => 'Setări de sistem';

  @override
  String get permissionsSystemSettingsDesc =>
      'Deschide pagina ANTA din setările sistemului';

  @override
  String get permissionsNoneNeeded => 'Nimic de permis';

  @override
  String get permissionsNoneNeededDesc =>
      'ANTA nu are nevoie de permisiuni de sistem pe acest dispozitiv. Alarmele și notificările sună deocamdată doar pe Android.';

  @override
  String get permissionsPromptTitle => 'ANTA are nevoie de permisiunea ta';

  @override
  String get permissionsPromptBody =>
      'Fără ele, alarmele și notificările rămân mute.';

  @override
  String get permissionsPromptContinue => 'Continuă';

  @override
  String get permissionsPromptNotNow => 'Nu acum';

  @override
  String get permissionsSettingsUnavailable =>
      'Setările sistemului nu au putut fi deschise';

  @override
  String get permissionsAlertBlocked =>
      'Nu poate suna până când nu pornești o permisiune';

  @override
  String get permissionsReview => 'Verifică';

  @override
  String get alertsExactAlarmsOffBanner =>
      'Accesul la Alarme și mementouri este oprit. Alertele nu pot fi setate la ora exactă.';

  @override
  String get permissionsUnknownTitle =>
      'Permisiunile nu au putut fi verificate';

  @override
  String get permissionsUnknownBody =>
      'Deschide setările sistemului ca să le vezi.';

  @override
  String permissionsPromptRecommended(String description) {
    return 'Recomandat · $description';
  }

  @override
  String get timePadDone => 'Gata';

  @override
  String get timePadOnTheHour => 'Oră fixă';

  @override
  String get timePadHalfPast => 'Și jumătate';

  @override
  String timePadChoosePeriod(String am, String pm) {
    return '$am sau $pm?';
  }

  @override
  String timePadEndsAt(String time) {
    return 'Se termină la $time';
  }

  @override
  String timePadEndsNextDayAt(String time) {
    return 'Se termină a doua zi la $time';
  }

  @override
  String timePadAfterStart(String duration, String time) {
    return '$duration după $time';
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
  String get quickAlarmTime => 'Ora alarmei';

  @override
  String get eventCategory => 'Categorie';

  @override
  String get eventCategorySuggestion => 'Sugestie';

  @override
  String get eventCategorySuggestionNone => 'Niciuna';

  @override
  String eventCategorySuggestionPutBackHint(String category) {
    return 'Pune înapoi $category';
  }

  @override
  String get eventDateLabel => 'Dată';

  @override
  String get eventStarts => 'Început';

  @override
  String get eventEnds => 'Sfârșit';

  @override
  String get eventEndTimeRemove => 'Elimină ora de sfârșit';

  @override
  String get eventRepeat => 'Repetare';

  @override
  String get recurrenceDoesNotRepeat => 'Nu se repetă';

  @override
  String get recurrenceEnds => 'Se termină';

  @override
  String get never => 'Niciodată';

  @override
  String get recurrenceEndDateRemove => 'Elimină data de final';

  @override
  String get recurrenceBeforeStart => 'Și înainte de data de început';

  @override
  String recurrenceBeforeStartHint(String date) {
    return 'Apare în zilele potrivite dinainte de $date';
  }

  @override
  String get recurrenceBeforeStartYearlyHint => 'Și în anii anteriori';

  @override
  String get recurrenceBeforeStartTemplateHint =>
      'Și în zilele potrivite dinaintea zilei în care este adăugat';

  @override
  String recurrenceUntilSuffix(String rule, String date) {
    return '$rule · până la $date';
  }

  @override
  String get eventLookDefault => 'Implicit';

  @override
  String get eventLookCustom => 'Personalizat';

  @override
  String get eventLinkedNoteNone => 'Niciuna';

  @override
  String get eventLinkedNoteNotFound => 'Nu a fost găsită';

  @override
  String get eventDescriptionResetDayShort => 'Resetează ziua';

  @override
  String eventTitleCount(int count, int limit) {
    return '$count/$limit';
  }

  @override
  String get eventDatesLabel => 'Date';

  @override
  String eventDatesSummary(String count, String range) {
    return '$count · $range';
  }

  @override
  String get datePickerListEmpty => 'Nicio dată încă. Alege-le în Lună sau An.';

  @override
  String datePickerListIndex(int index, int count) {
    return '$index din $count';
  }

  @override
  String get datePickerPreviousYear => 'Anul anterior';

  @override
  String get datePickerNextYear => 'Anul următor';

  @override
  String get datePickerRepeatPicked => 'Repetă datele alese…';

  @override
  String get datePickerRepeatTimes => 'De câte ori';

  @override
  String get datePickerRepeatWeek => 'Săptămână';

  @override
  String get datePickerRepeatMonth => 'Lună';

  @override
  String get datePickerRepeatYear => 'An';

  @override
  String datePickerRepeatTimesValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'încă $count de ori',
      few: 'încă $count ori',
      one: 'încă 1 dată',
    );
    return '$_temp0';
  }

  @override
  String get datePickerRepeatFewer => 'Mai puține';

  @override
  String get datePickerRepeatMore => 'Mai multe';

  @override
  String datePickerRepeatAdds(int count, String last) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Adaugă $count de date',
      few: 'Adaugă $count date',
      one: 'Adaugă 1 dată',
    );
    return '$_temp0 · până la $last';
  }

  @override
  String datePickerRepeatSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sărite, ziua nu există',
      few: '$count sărite, ziua nu există',
      one: '1 sărită, ziua nu există',
    );
    return '$_temp0';
  }

  @override
  String get datePickerRepeatNothing => 'Nimic de adăugat';

  @override
  String datePickerRepeatApply(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Adaugă $count de date',
      few: 'Adaugă $count date',
      one: 'Adaugă 1 dată',
      zero: 'Adaugă date',
    );
    return '$_temp0';
  }

  @override
  String eventDatesNext(String date) {
    return 'Următoarea $date';
  }

  @override
  String eventDatesAhead(int ahead, int total) {
    return '$ahead din $total în viitor';
  }

  @override
  String get eventDatesAllPast => 'Toate în trecut';

  @override
  String get calendarGuideTitle => 'Cum funcționează calendarul';

  @override
  String get calendarGuideSearchHint => 'Caută în ghid';

  @override
  String get calendarGuideIntro => 'Atinge o pagină. Nimic de acolo nu e real.';

  @override
  String get calendarGuideSectionCalendar => 'Ecranul calendarului';

  @override
  String get calendarGuideMarksTitle => 'Barele colorate de sub o zi';

  @override
  String get calendarGuideMarksBody =>
      'O bară sub o zi înseamnă că este ceva planificat acolo, în culoarea categoriei sale. Sărbătorile legale și weekendurile au barele lor.';

  @override
  String get calendarGuideViewsTitle => 'Lună, două săptămâni sau o săptămână';

  @override
  String calendarGuideViewsBody(String month) {
    return 'Dacă zilele se restrâng la unul sau două rânduri, s-a schimbat vederea din meniul titlului: alege din nou „$month” acolo.';
  }

  @override
  String get calendarGuideCategoriesWhereTitle => 'Unde sunt gestionate';

  @override
  String calendarGuideCategoriesWhereBody(String categories) {
    return 'Deschide meniul (☰) și atinge „$categories”, sau atinge ⋮ în calendar, apoi „$categories”.';
  }

  @override
  String get calendarGuideCategoryTitle => 'Categorii';

  @override
  String calendarGuideCategoryBody(String category) {
    return 'Fiecare eveniment are o categorie – rândul „$category” de sub nume – care îi dă culoarea și pictograma. Îți creezi una proprie la capătul acelei liste.';
  }

  @override
  String get calendarGuideDescriptionTitle => 'Notițe la un eveniment';

  @override
  String get calendarGuideDescriptionBody =>
      'Sub nume este loc pentru o adresă, un număr de telefon, ce trebuie luat. Apare când deschizi evenimentul.';

  @override
  String calendarGuideUnsavedTitle(String save) {
    return 'Nimic nu se salvează până la „$save”';
  }

  @override
  String get calendarGuideUnsavedBody =>
      'Dacă închizi un eveniment pe care tocmai îl modificai, aplicația te întreabă dacă vrei să continui editarea sau să renunți. Un eveniment salvat rămâne pe telefon – fără internet.';

  @override
  String get calendarGuideTemplatesTitle => 'Șabloane';

  @override
  String calendarGuideTemplatesBody(String saveAsTemplate) {
    return 'Un eveniment pe care îl adaugi des poate fi salvat cu „$saveAsTemplate” de la capătul editorului. Ține apăsat + ca să-l folosești.';
  }

  @override
  String get calendarGuideAlertKindsTitle => 'Notificare sau alarmă';

  @override
  String calendarGuideAlertKindsBody(
    String reminder,
    String alarm,
    String allDay,
  ) {
    return '„$reminder”: o notificare pe care o poți închide sau amâna. „$alarm”: sună până o oprești, chiar și cu telefonul blocat; ca să sune cu minute înainte, evenimentul are nevoie de o oră de început – oprește „$allDay”.';
  }

  @override
  String get calendarGuidePermissionsTitle => 'Lasă telefonul să sune';

  @override
  String calendarGuidePermissionsBody(
    String battery,
    String settings,
    String permissions,
  ) {
    return 'Prima dată, ANTA cere să afișeze notificări și să seteze alarme: acordă-le pe amândouă, altfel nimic nu sună. Pe un telefon Samsung pornește și „$battery”; dacă mai târziu ceva rămâne mut, „$settings” din meniul principal, apoi „$permissions”, arată ce lipsește.';
  }

  @override
  String get calendarGuideRingTitle => 'Când sună';

  @override
  String calendarGuideRingBody(String done, String snooze, String stop) {
    return 'O notificare apare în bara de notificări cu „$done” și „$snooze”. O alarmă umple ecranul cu „$stop” și „$snooze” și se oprește singură dacă nu răspunde nimeni.';
  }

  @override
  String get calendarGuideOpenOftenTitle => 'Deschide ANTA din când în când';

  @override
  String get calendarGuideOpenOftenBody =>
      'ANTA pregătește următoarele alerte de fiecare dată când o deschizi – cam zece din fiecare. Deschide aplicația cam o dată pe săptămână și ele nu se termină niciodată.';

  @override
  String get calendarGuideOverviewTitle => 'Sumarul';

  @override
  String calendarGuideOverviewBody(String overview, String year, String list) {
    return '„$overview” din meniul titlului arată lunile ca plăcuțe („$year”) sau tot ce este într-o perioadă ca o singură listă („$list”). Săgeata din stânga sus te aduce înapoi.';
  }

  @override
  String get calendarGuideFiltersTitle => 'Filtrele ascund, nu șterg';

  @override
  String calendarGuideFiltersBody(String reset, String apply) {
    return 'Un filtru ascunde, nu șterge niciodată. Dacă par să lipsească evenimente, deschide pâlnia și atinge „$reset”, apoi „$apply”.';
  }

  @override
  String get calendarGuideSettingsTitle => 'Unde sunt setările';

  @override
  String calendarGuideSettingsBody(
    String settings,
    String calendarSettings,
    String save,
  ) {
    return 'Deschide meniul (☰), atinge „$settings”, apoi „$calendarSettings” – sau atinge ⋮ în calendar, apoi „$calendarSettings”. Tot ce este acolo se aplică imediat – nu există un buton „$save”.';
  }

  @override
  String calendarGuideSetupFastingBody(
    String settings,
    String fasting,
    String calendarSettings,
  ) {
    return 'În „$settings” → „$fasting” sau din „$calendarSettings”: tradițiile, cum arată fiecare, rânduiala ta.';
  }

  @override
  String calendarGuideSetupAlertsBody(
    String settings,
    String alerts,
    String alertsPage,
  ) {
    return 'În „$settings” → „$alerts” sau din ⚙ de pe pagina $alertsPage: alertele implicite, sunetul, amânarea și anunțul.';
  }

  @override
  String get calendarGuideLanguageTitle =>
      'Limbă, mod întunecat și mărimea textului';

  @override
  String calendarGuideLanguageBody(
    String settings,
    String language,
    String theme,
  ) {
    return 'În meniul principal (trei linii, stânga sus), deschide „$settings”: „$language” schimbă limba, iar „$theme” alege luminos sau întunecat. Mărimea textului urmează mărimea fontului din telefon.';
  }

  @override
  String get calendarGuideSectionGood => 'Bine de știut';

  @override
  String get calendarGuideOpeningTitle => 'Deschiderea calendarului';

  @override
  String calendarGuideOpeningBody(String calendar, String title) {
    return 'Din primul ecran al aplicației, atinge butonul de meniu din stânga sus, apoi „$calendar”. Ca să revii aici: cele trei puncte din calendar, apoi „$title”.';
  }

  @override
  String get calendarGuideBackTitle => 'Înapoi';

  @override
  String get calendarGuideBackBody =>
      'Săgeata din stânga sus sau gestul de înapoi al telefonului te duce la ecranul anterior. O foaie care a urcat de jos se închide cu X-ul ei sau glisând-o în jos.';

  @override
  String get calendarGuideNotesTitle => 'Restul aplicației ANTA';

  @override
  String calendarGuideNotesBody(String linkedNote) {
    return 'ANTA este și un carnet de notițe: dosarele și notițele din spatele meniului principal. Un eveniment poate trimite la o notiță prin „$linkedNote”.';
  }

  @override
  String get calendarGuideAssumeTitle => 'Prezent, dacă nu spui altfel';

  @override
  String calendarGuideAssumeBody(
    String trackPresence,
    String present,
    String missed,
    String assumeAbsent,
  ) {
    return 'Cu „$trackPresence” pornit, fiecare zi contează ca „$present” până o marchezi „$missed”. „$assumeAbsent” inversează regula pentru lucrurile pe care rar le reușești.';
  }

  @override
  String calendarGuideRailTitle(String dayRail) {
    return 'Ce este „$dayRail”';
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
    return '„$dayRail” este o fâșie subțire la marginea stângă a unei zile, cu câte un semn pentru fiecare eveniment urmărit. Pornește-o în „$settingsRow”, la „$appearance”; după aceea fiecare eveniment poate alege „$railAuto”, „$railAlways” sau „$railNever”.';
  }

  @override
  String get calendarGuidePerDayTitle => 'O notiță doar pentru o zi';

  @override
  String calendarGuidePerDayBody(String perDay, String thisDay) {
    return 'Un eveniment care se repetă are o singură descriere pentru toate zilele lui. Pornește „$perDay” și, deasupra descrierii, „$thisDay” scrie doar pentru ziua aceea.';
  }

  @override
  String calendarGuidePriorityTitle(String priority) {
    return '„$priority” și aspectul';
  }

  @override
  String calendarGuidePriorityBody(String priority, String iconColor) {
    return '„$priority” ordonează o zi plină și decide care evenimente primesc o bară când sunt mai mult de trei. „$iconColor” dă unui eveniment propria pictogramă sau culoare.';
  }

  @override
  String get calendarGuideTryIt => 'Încearcă';

  @override
  String get calendarGuideHowDoI => 'Cum fac să…';

  @override
  String get calendarGuidePagePractice => 'Calendar de exercițiu: evenimente';

  @override
  String get calendarGuidePagePracticeCaption =>
      'Un calendar care nu salvează nimic. Adaugă, modifică și șterge în voie.';

  @override
  String get calendarGuidePagePracticeFiltering =>
      'Calendar de exercițiu: filtre';

  @override
  String get calendarGuidePagePracticeFilteringCaption =>
      'Același calendar, mai plin. Ascunde lucruri cu pâlnia și adu-le înapoi.';

  @override
  String get calendarGuidePageScreenCaption =>
      'Luna, barele, panoul, meniurile';

  @override
  String get calendarGuidePageEvents =>
      'Adaugă, modifică sau șterge un eveniment';

  @override
  String get calendarGuidePageEventsCaption =>
      'Editorul, salvarea, ștergerea, șabloanele';

  @override
  String get calendarGuidePageKinds => 'Evenimente o singură dată și repetate';

  @override
  String get calendarGuidePageKindsCaption =>
      'Cum diferă cele două feluri și ciudățeniile fiecăruia';

  @override
  String get calendarGuidePageAlerts => 'Primește alerte';

  @override
  String get calendarGuidePageAlertsCaption =>
      'Notificări, alarme, permisiuni, alarma rapidă';

  @override
  String get calendarGuidePageAttendance => 'Ține evidența prezenței';

  @override
  String calendarGuidePageAttendanceCaption(
    String present,
    String missed,
    String dayRail,
  ) {
    return '„$present” sau „$missed”, numărarea, „$dayRail”, o notiță pe zi';
  }

  @override
  String get calendarGuidePageCategories => 'Folosește categoriile';

  @override
  String get calendarGuidePageCategoriesCaption =>
      'Ce sunt; creează, modifică, ascunde, șterge';

  @override
  String get calendarGuidePageFinding => 'Găsește un eveniment';

  @override
  String calendarGuidePageFindingCaption(String overview) {
    return 'Căutare, filtre, „$overview”';
  }

  @override
  String get calendarGuidePageSetup => 'Configurează calendarul';

  @override
  String get calendarGuidePageSetupCaption =>
      'Sărbătorile, prima zi a săptămânii, limba și modul întunecat';

  @override
  String get calendarGuidePageGoodCaption =>
      'Deschiderea calendarului, înapoi, restul aplicației ANTA';

  @override
  String get calendarGuideStartHere => 'Pentru început';

  @override
  String get calendarGuideHowItWorks => 'Cum funcționează';

  @override
  String get calendarGuideScreenLead =>
      'Ce vezi când se deschide calendarul și la ce folosește fiecare parte.';

  @override
  String get calendarGuideEventsLead =>
      'Un eveniment este orice are o zi: o programare, o factură, un curs.';

  @override
  String get calendarGuideKindsLead =>
      'Cele mai multe evenimente se întâmplă o dată; unele revin în fiecare săptămână sau lună.';

  @override
  String get calendarGuideAlertsLead =>
      'Nimic nu sună de la sine: adaugi o notificare sau o alarmă acolo unde vrei una.';

  @override
  String get calendarGuideAttendanceLead =>
      'Pentru un curs sau un obicei, calendarul poate număra zilele în care ai reușit.';

  @override
  String get calendarGuideCategoriesLead =>
      'O categorie dă unui eveniment culoarea și pictograma.';

  @override
  String get calendarGuideFindingLead =>
      'Caută după nume, ascunde ce nu-ți trebuie sau privește un an întreg.';

  @override
  String get calendarGuideSetupLead =>
      'Ale cui sărbători, ce zi începe săptămâna, limba și aspectul.';

  @override
  String get calendarGuideKindsOnlyRepeatTitle =>
      'Ce poate doar un eveniment repetat';

  @override
  String calendarGuideKindsOnlyRepeatBody(
    String trackPresence,
    String countOccurrences,
    String skippedDays,
  ) {
    return '„$trackPresence”, „$countOccurrences” și o notiță pe zi apar odată ce un eveniment are mai mult de o zi. „$skippedDays” din editor listează zilele sărite; debifează una ca s-o aduci înapoi.';
  }

  @override
  String get calendarGuideKindsOneChangeTitle => 'O modificare, toate zilele';

  @override
  String get calendarGuideKindsOneChangeBody =>
      'Editarea unui eveniment repetat schimbă toate zilele lui: o oră nouă mută fiecare ședință. Ca să schimbi o zi, sari peste ea și adaugă acolo un eveniment o singură dată.';

  @override
  String get calendarGuideKindsTrickyTitle =>
      'Unde repetarea devine înșelătoare';

  @override
  String calendarGuideKindsTrickyBody(String ends, String repeat) {
    return 'Un eveniment lunar pe 31 sare peste lunile fără 31; unul anual pe 29 februarie apare doar în anii bisecți. „$ends” din „$repeat” oprește o regulă după o dată.';
  }

  @override
  String get calendarGuideKindsBirthdayTitle => 'Zile de naștere';

  @override
  String calendarGuideKindsBirthdayBody(String birthday) {
    return 'Categoria „$birthday” face un eveniment nou anual și îl pune să numere de la 0: setează data reală de naștere și evenimentul arată vârsta persoanei.';
  }

  @override
  String get calendarGuideCatChangeTitle => 'Modifică una';

  @override
  String get calendarGuideCatChangeBody =>
      'Atinge o categorie din listă ca să-i schimbi pictograma sau culoarea. Cele venite cu aplicația își păstrează numele; ale tale pot fi redenumite.';

  @override
  String get calendarGuideCatAlertsTitle =>
      'O alertă pentru o categorie întreagă';

  @override
  String calendarGuideCatAlertsBody(String addAlert, String categoryAlerts) {
    return 'În interiorul unei categorii, „$addAlert” stabilește o alertă pe care o primește automat fiecare eveniment din ea. Un eveniment o poate opri pentru el însuși cu „$categoryAlerts”.';
  }

  @override
  String calendarGuideWouldOpen(String what) {
    return 'În calendarul adevărat, asta ar deschide „$what”.';
  }

  @override
  String get calendarGuideWouldShare =>
      'În calendarul adevărat, asta ar partaja un fișier cu toate evenimentele.';

  @override
  String get calendarGuideYouAreHere => 'Acesta este ghidul – ești deja în el.';

  @override
  String calendarGuideDemoSkipped(String date, String title) {
    return 'Ai sărit peste $date pentru „$title”; celelalte zile rămân.';
  }

  @override
  String get calendarGuideDemoReset => 'De la capăt';

  @override
  String get calendarGuideShowAlarm => 'Arată-mi ecranul alarmei';

  @override
  String calendarGuideDemoHereOnly(String message) {
    return '$message – doar aici.';
  }

  @override
  String calendarGuideDemoHolidays(int count, String year) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de sărbători legale în $year',
      few: '$count sărbători legale în $year',
      one: 'O sărbătoare legală în $year',
    );
    return '$_temp0';
  }

  @override
  String calendarGuideOpenPermissions(String permissions) {
    return 'Deschide „$permissions”';
  }

  @override
  String calendarGuideOpenSettings(String settingsRow) {
    return 'Deschide „$settingsRow”';
  }

  @override
  String get calendarGuidePracticeBanner => 'Nimic de aici nu se salvează.';

  @override
  String get calendarGuideCoachDone =>
      'Gata. Nimic de aici nu a fost real. Încearcă orice sau mergi mai departe.';

  @override
  String get calendarGuideSkipStep => 'Sari peste acest pas';

  @override
  String get calendarGuideStepBack => 'Pasul anterior';

  @override
  String get calendarGuideStepForward => 'Pasul următor';

  @override
  String get calendarGuideStepDone => 'Făcut';

  @override
  String get calendarGuideCoachScreenMore =>
      'Acum atinge cele trei puncte din dreapta sus: meniul calendarului.';

  @override
  String calendarGuideCoachScreenPanel(
    String day,
    String timeline,
    String upcoming,
  ) {
    return 'Schimbă panoul de jos: „$day”, „$timeline”, „$upcoming”.';
  }

  @override
  String calendarGuideCoachScreenOverview(String overview) {
    return 'Atinge titlul de sus și alege „$overview”: titlul e un meniu de vederi.';
  }

  @override
  String calendarGuideCoachScreenReport(String report) {
    return 'Atinge titlul de sus și alege „$report”: numără ce s-a întâmplat.';
  }

  @override
  String calendarGuideCoachOverviewMode(
    String overview,
    String year,
    String month,
    String list,
  ) {
    return 'În „$overview”, atinge „$year”, „$month” sau „$list”: trei feluri de a vedea aceleași evenimente.';
  }

  @override
  String calendarGuideCoachOverviewPeriod(String overview) {
    return 'În „$overview”, săgețile dau înainte și înapoi; butonul dintre ele te aduce la azi.';
  }

  @override
  String calendarGuideCoachEventsAdd(String save) {
    return 'Atinge + ca să adaugi un eveniment. Dă-i un nume, apoi atinge „$save”.';
  }

  @override
  String calendarGuideCoachEventsChange(String edit, String save) {
    return 'Atinge evenimentul de jos, apoi „$edit” din dreapta sus, schimbă numele, apoi „$save”.';
  }

  @override
  String calendarGuideCoachEventsDelete(String edit, String deleteEvent) {
    return 'Ca să-l ștergi: deschide-l, „$edit”, apoi „$deleteEvent” jos.';
  }

  @override
  String calendarGuideCoachKindsRepeat(
    String repeat,
    String weekly,
    String done,
  ) {
    return 'Atinge „$repeat”, alege „$weekly”, apoi „$done”.';
  }

  @override
  String calendarGuideCoachKindsSkip(String skip) {
    return 'Atinge o zi cu punct, apoi „$skip”.';
  }

  @override
  String calendarGuideCoachKindsOnce(String repeat, String doesNotRepeat) {
    return 'Atinge din nou „$repeat” și alege „$doesNotRepeat”.';
  }

  @override
  String calendarGuideCoachKindsAddDate(String addDate) {
    return '„$addDate” dă unui eveniment unic o a doua zi. Încearcă.';
  }

  @override
  String calendarGuideCoachAlertsAdd(String addAlert, String done) {
    return 'Atinge „$addAlert”, alege când să sune, apoi „$done”.';
  }

  @override
  String calendarGuideCoachAlertsShow(String showAlarm) {
    return 'Acum atinge „$showAlarm” ca să vezi cum arată o alarmă.';
  }

  @override
  String get calendarGuideCoachAttendanceMark =>
      'Atinge o zi de mai jos: devine ratată. Atinge-o din nou: prezent.';

  @override
  String calendarGuideCoachAttendanceCount(String countOccurrences) {
    return 'Pornește „$countOccurrences”, apoi alege cum se numără.';
  }

  @override
  String calendarGuideCoachCategoriesCreate(
    String createCategory,
    String save,
  ) {
    return 'Atinge „$createCategory”: un nume, o pictogramă, o culoare, apoi „$save”.';
  }

  @override
  String calendarGuideCoachCategoriesHide(String archive) {
    return 'Atinge cele trei puncte ale unei categorii, apoi „$archive”: dispare din liste; evenimentele și alertele ei rămân.';
  }

  @override
  String calendarGuideCoachCategoriesDelete(String delete, String other) {
    return 'Atinge cele trei puncte ale categoriei tale, apoi „$delete”: evenimentele ei trec la „$other” – sau alege unde să ajungă.';
  }

  @override
  String get calendarGuideCoachFindingSearch =>
      'Scrie un cuvânt, o categorie sau o dată: lista păstrează doar potrivirile.';

  @override
  String calendarGuideCoachFindingFilter(String apply) {
    return 'Atinge pâlnia, ascunde o categorie, apoi „$apply”.';
  }

  @override
  String calendarGuideCoachSetupHolidays(String holidaySet) {
    return 'Atinge „$holidaySet” și alege-ți țara.';
  }

  @override
  String calendarGuideCoachSetupWeek(String weekStart) {
    return 'Alege o zi sub „$weekStart”.';
  }

  @override
  String get calendarGuideTourPick => 'Atinge o zi cu o bară sub ea.';

  @override
  String calendarGuideTourEdit(String edit, String save) {
    return 'Atinge evenimentul de jos, „$edit”, schimbă ceva, apoi „$save”.';
  }

  @override
  String get calendarGuideTourAdd =>
      'Atinge + ca să adaugi un eveniment în ziua aleasă.';

  @override
  String calendarGuideTourFilter(String apply) {
    return 'Pâlnia de sus ascunde categorii. Încearcă, apoi „$apply”.';
  }

  @override
  String get calendarGuideTourDone =>
      'Acesta este tot calendarul. Nimic din ce ai făcut aici nu s-a salvat.';

  @override
  String get calendarGuideDemoEventDentist => 'Dentist';

  @override
  String get calendarGuideDemoEventYoga => 'Yoga';

  @override
  String get calendarGuideDemoEventRent => 'Chirie';

  @override
  String get calendarGuideDemoEventBirthday => 'Ziua mamei';

  @override
  String get calendarGuideDemoEventBookClub => 'Clubul de lectură';

  @override
  String get calendarGuideDemoEventFlight => 'Zbor';

  @override
  String get calendarGuideDemoEventFlightNote =>
      'Poarta se deschide cu două ore înainte.';

  @override
  String calendarGuideTourFilterCategory(String categories, String apply) {
    return 'Atinge pâlnia, apoi „$categories”, debifează una, apoi „$apply”.';
  }

  @override
  String calendarGuideTourFilterTrait(String onlyShow, String apply) {
    return 'Deschide pâlnia din nou: încearcă „$onlyShow”, apoi „$apply”.';
  }

  @override
  String calendarGuideTourFilterReset(String reset, String apply) {
    return 'În pâlnie, atinge „$reset”, apoi „$apply”.';
  }

  @override
  String get calendarGuideTourFilterDone =>
      'Totul e la loc. Un filtru doar ascunde, nu șterge niciodată.';

  @override
  String get calendarGuideDemoEventPilates => 'Pilates';

  @override
  String get calendarGuideDemoEventPiano => 'Lecția de pian';

  @override
  String get calendarGuideDemoEventInsurance => 'Asigurarea mașinii';

  @override
  String get calendarGuideDemoEventTax => 'Declarația de venit';

  @override
  String get calendarGuideDemoEventTaxNote =>
      'Hârtiile sunt în dosarul albastru.';

  @override
  String get calendarGuideDemoEventLunch => 'Prânz cu echipa';

  @override
  String get calendarGuideDemoEventPlants => 'Udă florile';

  @override
  String get calendarGuidePageFasting => 'Zilele de post';

  @override
  String get calendarGuidePageFastingCaption =>
      'Posturile ortodoxe, catolice, musulmane sau evreiești în grilă și în panoul zilei';

  @override
  String get calendarGuideFastingLead =>
      'Calendarul poate marca zilele de post ale tradiției tale, cu rânduiala fiecărei zile.';

  @override
  String get calendarGuideCoachFastingTradition =>
      'Alege o tradiție sub grilă: zilele ei de post se colorează.';

  @override
  String calendarGuideCoachFastingStyle(String appearance) {
    return 'Atinge „$appearance” ca să le arăți ca nuanță, bară sau număr îngroșat.';
  }

  @override
  String calendarGuideCoachFastingPractice(String myPractice) {
    return 'Atinge „$myPractice” ca să păstrezi doar zilele săptămânii în care postești.';
  }

  @override
  String get calendarGuideFastingWhereTitle => 'Unde se pornește';

  @override
  String calendarGuideFastingWhereBody(
    String calendarSettings,
    String fastingSection,
  ) {
    return '„$calendarSettings” → „$fastingSection”, un comutator pentru fiecare tradiție. Mai multe pot fi pornite deodată, fiecare cu aspectul ei.';
  }

  @override
  String get calendarGuideFastingRulesTitle => 'Ce spune rândul';

  @override
  String get calendarGuideFastingRulesBody =>
      'Rândul numește postul și rânduiala zilei: post aspru, dezlegare la vin și ulei, la pește, la lactate, sau de la răsărit până la apus. Datele urmează calendarele tipărite obișnuite; datele musulmane pot diferi cu o zi față de observarea lunii.';

  @override
  String get calendarGuideFastingPracticeTitle => 'Rânduiala ta';

  @override
  String calendarGuideFastingPracticeBody(
    String myPractice,
    String applyTo,
    String allFasts,
  ) {
    return '„$myPractice” păstrează doar zilele săptămânii în care postești, oprește luni întregi și sare sau adaugă zile singure. Posturile lungi marchează în continuare fiecare zi a lor, dacă „$applyTo” nu este pus pe „$allFasts”.';
  }

  @override
  String get calendarGuideFastingHideTitle => 'Ascunderea lor pentru o vreme';

  @override
  String calendarGuideFastingHideBody(String fasting, String apply) {
    return 'În pâlnie, oprește „$fasting” și atinge „$apply”: zilele de post dispar din grilă și din panou până le pornești din nou.';
  }

  @override
  String get reportTitle => 'Raport';

  @override
  String get reportSectionTotals => 'Totaluri';

  @override
  String get reportSectionCategories => 'Categorii';

  @override
  String get reportSectionOverTime => 'În timp';

  @override
  String get reportSectionMissed => 'Ratate';

  @override
  String get reportSectionAhead => 'Urmează';

  @override
  String get reportTileEvents => 'Evenimente';

  @override
  String get reportTileAttended => 'Prezențe';

  @override
  String get reportTileMissed => 'Ratate';

  @override
  String get reportTileHours => 'Ore';

  @override
  String get reportTileTasks => 'Sarcini';

  @override
  String get reportTilePlanned => 'Planificate';

  @override
  String reportOfTotal(String value, String total) {
    return '$value din $total';
  }

  @override
  String reportTasksOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de deschise',
      few: '$count deschise',
      one: '1 deschisă',
    );
    return '$_temp0';
  }

  @override
  String reportPercent(String percent) {
    return '$percent %';
  }

  @override
  String reportPercentSpoken(String percent) {
    return '$percent la sută';
  }

  @override
  String reportHours(String hours) {
    return '$hours h';
  }

  @override
  String reportCaptionTo(String date) {
    return 'Până la $date';
  }

  @override
  String reportCaptionAgainst(String period) {
    return 'față de $period';
  }

  @override
  String reportSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de sărite',
      few: '$count sărite',
      one: '1 sărită',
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
      other: '$countString de rămase',
      few: '$countString rămase',
      one: '1 rămas',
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
      other: '$countString de evenimente',
      few: '$countString evenimente',
      one: '1 eveniment',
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
      other: '$countString de planificate',
      few: '$countString planificate',
      one: '1 planificat',
    );
    return '$_temp0';
  }

  @override
  String get reportCaptionNothing => 'Nu s-a întâmplat nimic';

  @override
  String reportDeltaMore(String delta, String period) {
    return 'cu $delta mai mult decât $period';
  }

  @override
  String reportDeltaLess(String delta, String period) {
    return 'cu $delta mai puțin decât $period';
  }

  @override
  String reportDeltaMoreCount(int delta, String period) {
    final intl.NumberFormat deltaNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String deltaString = deltaNumberFormat.format(delta);

    String _temp0 = intl.Intl.pluralLogic(
      delta,
      locale: localeName,
      other: 'cu $deltaString mai multe decât $period',
      few: 'cu $deltaString mai multe decât $period',
      one: 'cu $deltaString mai mult decât $period',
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
      other: 'cu $deltaString mai puține decât $period',
      few: 'cu $deltaString mai puține decât $period',
      one: 'cu $deltaString mai puțin decât $period',
    );
    return '$_temp0';
  }

  @override
  String reportDeltaSame(String period) {
    return 'la fel ca $period';
  }

  @override
  String get reportTileNone => 'nimic';

  @override
  String get reportPeriodLastWeek => 'Săptămâna trecută';

  @override
  String get reportPeriodNextWeek => 'Săptămâna viitoare';

  @override
  String get reportPeriodLastMonth => 'Luna trecută';

  @override
  String get reportPeriodNextMonth => 'Luna viitoare';

  @override
  String get reportShowAsList => 'Arată ca listă';

  @override
  String get reportShare => 'Distribuie raportul';

  @override
  String get exportingReport => 'Se exportă raportul...';

  @override
  String get reportExported => 'Raport exportat';

  @override
  String get reportExportError => 'Raportul nu a putut fi exportat';

  @override
  String get reportSendWeekly => 'Trimite raportul săptămânal';

  @override
  String get reportSendMonthly => 'Trimite raportul lunar';

  @override
  String get reportLegendHappened => 'Au avut loc';

  @override
  String reportTrendBusiest(String weekday) {
    return 'Cel mai des: $weekday';
  }

  @override
  String reportTrendUsual(String from, String to) {
    return 'de obicei $from – $to';
  }

  @override
  String reportTrendUsualAt(String time) {
    return 'de obicei la $time';
  }

  @override
  String reportTrendPeak(String peak, String date) {
    return 'Maxim $peak pe $date';
  }

  @override
  String reportTrendSpoken(String summary) {
    return 'În timp. $summary';
  }

  @override
  String reportTrendPeakWeek(String peak, String date) {
    return 'Maxim $peak în săptămâna din $date';
  }

  @override
  String reportTrendPeakMonth(String peak, String month) {
    return 'Maxim $peak în $month';
  }

  @override
  String reportOfTotalOnly(String total) {
    return 'din $total';
  }

  @override
  String reportGroupMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Încă $countString',
      few: 'Încă $countString',
      one: 'Încă 1',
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
      other: '$countString de categorii în plus',
      few: '$countString categorii în plus',
      one: '1 categorie în plus',
    );
    return '$_temp0';
  }

  @override
  String get reportMoreCategoriesTitle => 'Mai multe categorii';

  @override
  String reportGroupMoreSpoken(int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Încă $count în $category',
      few: 'Încă $count în $category',
      one: 'Încă 1 în $category',
    );
    return '$_temp0';
  }

  @override
  String get reportGroupLess => 'Arată mai puțin';

  @override
  String reportGroupLessSpoken(String category) {
    return 'Arată mai puțin din $category';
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
      other: '$attendedString din $totalString de prezențe',
      few: '$attendedString din $totalString prezențe',
      one: '$attendedString din 1 prezență',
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
      other: '$tickedString din $totalString de sarcini',
      few: '$tickedString din $totalString sarcini',
      one: '$tickedString din 1 sarcină',
    );
    return '$_temp0';
  }

  @override
  String reportHoursSpoken(String hours) {
    return '$hours ore';
  }

  @override
  String reportWholeHoursSpoken(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de ore',
      few: '$countString ore',
      one: '1 oră',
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
      other: '$countString de minute',
      few: '$countString minute',
      one: '1 minut',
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
    return 'Arată $category ca listă';
  }

  @override
  String get calendarGuidePageReport => 'Vezi ce s-a întâmplat';

  @override
  String get calendarGuidePageReportCaption =>
      'Totaluri, zile ratate și ce urmează';

  @override
  String calendarGuideReportLead(String report) {
    return '„$report” numără o săptămână, o lună sau un an, categorie cu categorie.';
  }

  @override
  String get calendarGuideReportOpenTitle => 'Cum o deschizi';

  @override
  String calendarGuideReportOpenBody(
    String calendar,
    String overview,
    String report,
    String thisWeek,
    String lastMonth,
    String custom,
  ) {
    return 'Deschide pagina din titlu: „$calendar” · „$overview” · „$report”. Titlul dintre săgeți alege perioada — „$thisWeek”, „$lastMonth”, „$custom”; săgețile avansează cu lungimea perioadei.';
  }

  @override
  String get calendarGuideReportCategoriesTitle => 'Ce categorii';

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

    return 'Butonul „$categories” restrânge pagina la cele pe care le alegi; dedesubt e câte un grup pentru fiecare categorie, cu o bară față de cea mai mare — peste $maxString categorii, restul stau sub „$moreCategories”, care deschide o foaie. Un grup se deschide cu $rowsString rânduri; „$more” arată restul pe loc, o atingere pe antetul lui îl strânge.';
  }

  @override
  String get calendarGuideReportMissedTitle => 'Ce ai ratat';

  @override
  String calendarGuideReportMissedBody(String missed, String markPresent) {
    return '„$missed” arată ședințele pe care le-ai marcat absente sau care se consideră absente; atinge „$markPresent” lângă o ședință, iar cifrele se actualizează.';
  }

  @override
  String get calendarGuideReportDigestTitle =>
      'În fiecare săptămână sau lună, de la sine';

  @override
  String calendarGuideReportDigestBody(
    String weekly,
    String monthly,
    String shows,
    String weekReport,
    String monthReport,
    String share,
  ) {
    return 'Pe o săptămână „$weekly”, pe o lună „$monthly” deschide un rezumat al perioadei tocmai încheiate — salvează-l și îl primești în prima zi a săptămânii sau a lunii următoare: un rezumat cu „$shows” setat pe „$weekReport” sau „$monthReport”. „$share” scrie pagina ca Markdown.';
  }

  @override
  String get calendarGuidePageChecks => 'Verifică ce ți-ai propus';

  @override
  String get calendarGuidePageChecksCaption =>
      'Reguli pentru o zi, o săptămână, o lună sau un an, serii, numere din text, notificări';

  @override
  String calendarGuideChecksLead(String checks) {
    return '„$checks” pune aceeași întrebare fiecărei perioade — ai făcut ce ți-ai propus? — și răspunde pe baza evenimentelor tale.';
  }

  @override
  String get calendarGuideChecksOpenTitle => 'Cum o deschizi';

  @override
  String calendarGuideChecksOpenBody(
    String calendar,
    String overview,
    String report,
    String checks,
  ) {
    return 'Deschide pagina din titlu: „$calendar” · „$overview” · „$report” · „$checks”. Lista arată toate verificările pentru perioada afișată; săgețile merg înapoi și înainte, iar titlul dintre ele comută între săptămâni, luni și ani.';
  }

  @override
  String get calendarGuideChecksRulesTitle => 'Ce întreabă o verificare';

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

    return '„$add” deschide formularul. O verificare are cel mult $maxRulesString reguli; fiecare numără ceva din categoriile pe care le alegi — de câte ori, zile, ore, minute, ședințe ratate, sarcini bifate sau un număr scris în descriere — și îl compară cu o țintă: „$atLeast” sau „$atMost”. „$every” stabilește cât de des e evaluată; cu mai multe reguli, „$keptWhen” spune dacă trebuie respectate toate sau ajunge una.';
  }

  @override
  String get calendarGuideChecksNumberTitle => 'Un număr din text';

  @override
  String calendarGuideChecksNumberBody(
    String numberItem,
    String customPattern,
  ) {
    return 'O regulă care numără „$numberItem” citește numere din descrierile tale. Scrie cuvântul de lângă număr — „minute” găsește „minute: 15” și „15 minute” — sau pornește „$customPattern” și scrie un tipar al tău; foaia îți arată ce găsește în evenimentele tale înainte să salvezi.';
  }

  @override
  String get calendarGuideChecksHistoryTitle => 'Cum a mers';

  @override
  String calendarGuideChecksHistoryBody(String leaveOut) {
    return 'Atinge o verificare ca să-i deschizi pagina: unde a ajuns perioada în curs, seria, cât de des ai respectat-o și fiecare perioadă a anului. Atinge o perioadă ca să vezi ce s-a numărat în ea; „$leaveOut” o scoate din socoteală — o săptămână în care ai lipsit.';
  }

  @override
  String get calendarGuideChecksNoticesTitle => 'Primește vești';

  @override
  String calendarGuideChecksNoticesBody(String result, String reminder) {
    return 'În formular, „$result” îți spune cum s-a încheiat o perioadă, iar „$reminder” te avertizează înainte de final, cât timp mai e ceva de făcut. Amândouă rămân oprite până le pornești.';
  }

  @override
  String get calendarGuideChecksGoalsTitle => 'Verificări și obiective';

  @override
  String calendarGuideChecksGoalsBody(String goal, String report) {
    return 'Rândul „$goal” al unei categorii ține doar de acea categorie și apare în „$report”. O verificare e de sine stătătoare: poate cuprinde mai multe categorii și mai multe reguli și își păstrează propriul istoric.';
  }

  @override
  String get calendarGuideChecksTimeframeTitle => 'O perioadă a ta';

  @override
  String calendarGuideChecksTimeframeBody(
    String repeats,
    String custom,
    String until,
    String once,
  ) {
    return 'În formular, „$repeats” stabilește cât ține o perioadă: cu „$custom” ea poate ține 2 săptămâni, 10 zile sau cât vrei tu. „$until” îi dă unei verificări o ultimă zi; după ea verificarea s-a încheiat și își păstrează istoricul. „$once” judecă un interval ca un întreg — de cel puțin 60 de ori în următoarele 3 luni.';
  }

  @override
  String get markVerbDone => 'Făcut';

  @override
  String get markVerbAttended => 'Prezent';

  @override
  String get markVerbTaken => 'Luat';

  @override
  String get markVerbPaid => 'Plătit';

  @override
  String get markVerbReceived => 'Primit';

  @override
  String get markVerbMet => 'Văzut';

  @override
  String get markVerbRenewed => 'Reînnoit';

  @override
  String get eventMarkDone => 'Marchează ca făcut';

  @override
  String get eventMarkAttended => 'Marchează ca prezent';

  @override
  String get eventMarkTaken => 'Marchează ca luat';

  @override
  String get eventMarkPaid => 'Marchează ca plătit';

  @override
  String get eventMarkReceived => 'Marchează ca primit';

  @override
  String get eventMarkMet => 'Marchează ca văzut';

  @override
  String get eventMarkRenewed => 'Marchează ca reînnoit';

  @override
  String eventMarkAsVerb(String verb) {
    return 'Marchează ca $verb';
  }

  @override
  String get eventCancelEvent => 'Contramandează evenimentul';

  @override
  String get eventCancelledState => 'Contramandat';

  @override
  String get eventRestoreEvent => 'Restaurează';

  @override
  String get eventCancelled => 'Eveniment contramandat';

  @override
  String get categoryReportSection => 'Raport';

  @override
  String get categoryMeasureGoalSection => 'Măsură și obiectiv';

  @override
  String get categoryKindLabel => 'Tip';

  @override
  String get categoryKindRoutine => 'Rutină';

  @override
  String get categoryKindWorkout => 'Antrenament';

  @override
  String get categoryKindMedication => 'Medicație';

  @override
  String get categoryKindSleep => 'Somn';

  @override
  String get categoryKindEpisode => 'Episod';

  @override
  String get categoryKindAppointment => 'Programare';

  @override
  String get categoryKindWork => 'Muncă';

  @override
  String get categoryKindMeeting => 'Ședință';

  @override
  String get categoryKindTask => 'Sarcină';

  @override
  String get categoryKindDeadline => 'Termen';

  @override
  String get categoryKindStudy => 'Studiu';

  @override
  String get categoryKindBill => 'Factură';

  @override
  String get categoryKindIncome => 'Venit';

  @override
  String get categoryKindSocial => 'Social';

  @override
  String get categoryKindAnniversary => 'Aniversare';

  @override
  String get categoryKindChore => 'Treburi';

  @override
  String get categoryKindMaintenance => 'Întreținere';

  @override
  String get categoryKindExpiry => 'Expirare';

  @override
  String get categoryKindTrip => 'Călătorie';

  @override
  String get categoryKindLeave => 'Concediu';

  @override
  String get categoryKindCustom => 'Personalizat';

  @override
  String get categoryKindExampleRoutine => 'Întinderi, jurnal';

  @override
  String get categoryKindExampleWorkout => 'Sală, alergare, curs';

  @override
  String get categoryKindExampleMedication => 'Pastile, suplimente';

  @override
  String get categoryKindExampleSleep => 'Noaptea și durata ei';

  @override
  String get categoryKindExampleEpisode => 'Boală, migrenă, ciclu';

  @override
  String get categoryKindExampleAppointment => 'Medic, dentist, veterinar';

  @override
  String get categoryKindExampleWork => 'Ture, zile de lucru';

  @override
  String get categoryKindExampleMeeting => 'Apeluri, ședințe scurte';

  @override
  String get categoryKindExampleTask => 'De făcut, comisioane';

  @override
  String get categoryKindExampleDeadline => 'Predări, depuneri';

  @override
  String get categoryKindExampleStudy => 'Cursuri, exercițiu, citit';

  @override
  String get categoryKindExampleBill => 'Chirie, facturi, abonamente';

  @override
  String get categoryKindExampleIncome => 'Salariu, facturi încasate';

  @override
  String get categoryKindExampleSocial => 'Cine, vizite, întâlniri';

  @override
  String get categoryKindExampleAnniversary => 'Zile de naștere, onomastici';

  @override
  String get categoryKindExampleChore => 'Curățenie, rufe, cumpărături';

  @override
  String get categoryKindExampleMaintenance => 'Service auto, centrală';

  @override
  String get categoryKindExampleExpiry => 'Pașaport, buletin, garanție';

  @override
  String get categoryKindExampleTrip => 'Călătorii, weekenduri';

  @override
  String get categoryKindExampleLeave => 'Vacanță, zile libere';

  @override
  String get categoryKindExampleCustom => 'Orice altceva';

  @override
  String get lifeAreaHealth => 'Sănătate';

  @override
  String get lifeAreaWork => 'Muncă';

  @override
  String get lifeAreaMoney => 'Bani';

  @override
  String get lifeAreaPeople => 'Oameni';

  @override
  String get lifeAreaHome => 'Casă';

  @override
  String get lifeAreaLeisure => 'Timp liber';

  @override
  String get lifeAreaOther => 'Altele';

  @override
  String get categoryMarkLabel => 'Marcaj';

  @override
  String get categoryMarkOff => 'Oprit';

  @override
  String get categoryMarkOwn => 'Cuvânt propriu…';

  @override
  String get categoryMarkOwnTitle => 'Cuvânt de marcaj';

  @override
  String get categoryMarkOwnHint => 'ex. Plimbat';

  @override
  String get categoryAreaLabel => 'Domeniu';

  @override
  String get categoryMeasureLabel => 'Măsură';

  @override
  String get categoryMeasureAuto => 'Automat';

  @override
  String categoryMeasureAutoIs(String measure) {
    return 'Automat: $measure';
  }

  @override
  String get categoryMeasureAutoPerPeriod => 'Ales automat pe perioadă';

  @override
  String categoryMeasureAutoWith(String measure) {
    return 'Automat · $measure';
  }

  @override
  String get categoryMeasureCount => 'Număr';

  @override
  String get categoryMeasureEvents => 'Evenimente';

  @override
  String get categoryMeasureHours => 'Ore';

  @override
  String get categoryMeasureAttendance => 'Prezență';

  @override
  String get categoryMeasureTasks => 'Sarcini';

  @override
  String get categoryMeasureMoney => 'Bani';

  @override
  String get categoryMeasureLastSeen => 'Ultima dată';

  @override
  String get categoryMeasureDaysUntil => 'Zile rămase';

  @override
  String get categoryMeasureCancelled => 'Contramandate';

  @override
  String get categoryMeasureLeadTime => 'Timp în avans';

  @override
  String get categoryMeasureTiming => 'Ora din zi';

  @override
  String get categoryCountsAsLabel => 'Contează ca';

  @override
  String get categoryCountsAsOff => 'Oprit';

  @override
  String categoryCountsAsSuggested(String duration) {
    return 'Sugerat: $duration';
  }

  @override
  String categoryCountsAsSuggestedItem(String duration) {
    return '$duration · sugerat';
  }

  @override
  String get categoryCountsAsScope => 'Pentru evenimente fără oră';

  @override
  String get categoryCountsAsSleep => 'Somnul își numără orele';

  @override
  String get categoryCountsAsRepeats => 'Repetările nu adună ore';

  @override
  String get categoryGoalLabel => 'Obiectiv';

  @override
  String get categoryGoalNone => 'Fără obiectiv';

  @override
  String get categoryGoalNeedsMeasure => 'Alege întâi o măsură';

  @override
  String categoryGoalNotFor(String measure) {
    return 'Fără obiectiv pentru $measure';
  }

  @override
  String get categoryGoalTitle => 'Obiectiv';

  @override
  String get categoryGoalTypeSection => 'Tip';

  @override
  String get categoryGoalTargetSection => 'Țintă';

  @override
  String get categoryGoalTypeAtLeast => 'Cel puțin';

  @override
  String get categoryGoalTypeAtMost => 'Cel mult';

  @override
  String get categoryGoalTypeBudget => 'Buget';

  @override
  String get categoryGoalTypeMaxGap => 'Interval în zile';

  @override
  String get categoryGoalTypeNotForMeasure => 'Nu pentru această măsură';

  @override
  String get categoryGoalUnitCount => 'Număr';

  @override
  String get categoryGoalUnitHours => 'Ore';

  @override
  String get categoryGoalUnitTasks => 'Sarcini';

  @override
  String get categoryGoalUnitAmount => 'Sumă';

  @override
  String get categoryGoalUnitDays => 'Zile';

  @override
  String categoryGoalHours(String hours) {
    return '$hours h';
  }

  @override
  String categoryGoalTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de sarcini',
      few: '$count sarcini',
      one: '1 sarcină',
    );
    return '$_temp0';
  }

  @override
  String get categoryGoalLess => 'Mai puțin';

  @override
  String get categoryGoalMore => 'Mai mult';

  @override
  String get categoryGoalPeriodDay => 'Zi';

  @override
  String get categoryGoalPeriodWeek => 'Săptămână';

  @override
  String get categoryGoalPeriodMonth => 'Lună';

  @override
  String get categoryGoalPeriodYear => 'An';

  @override
  String categoryGoalAtLeast(String amount, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'pe zi',
      'week': 'pe săptămână',
      'month': 'pe lună',
      'year': 'pe an',
      'other': '',
    });
    return 'Cel puțin $amount $_temp0';
  }

  @override
  String categoryGoalAtMost(String amount, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'pe zi',
      'week': 'pe săptămână',
      'month': 'pe lună',
      'year': 'pe an',
      'other': '',
    });
    return 'Cel mult $amount $_temp0';
  }

  @override
  String categoryGoalBudget(String amount, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'pe zi',
      'week': 'pe săptămână',
      'month': 'pe lună',
      'year': 'pe an',
      'other': '',
    });
    return 'Buget $amount $_temp0';
  }

  @override
  String categoryGoalGap(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Cel mult $days de zile între ele',
      few: 'Cel mult $days zile între ele',
      one: 'Cel mult 1 zi între ele',
    );
    return '$_temp0';
  }

  @override
  String get categoryGoalRemove => 'Șterge obiectivul';

  @override
  String get reportSectionGoals => 'Obiective';

  @override
  String get reportSectionInsights => 'Observații';

  @override
  String get reportSectionDueSoon => 'Scadențe';

  @override
  String reportGoalMoreBy(int count, String day) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'încă $count până la $day',
      one: 'încă 1 până la $day',
    );
    return '$_temp0';
  }

  @override
  String reportGoalMoreToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'încă $count azi',
      one: 'încă 1 azi',
    );
    return '$_temp0';
  }

  @override
  String reportGoalAmountMoreBy(String amount, String day) {
    return 'încă $amount până la $day';
  }

  @override
  String reportGoalAmountMoreToday(String amount) {
    return 'încă $amount azi';
  }

  @override
  String reportGoalDone(String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'gata pentru azi',
      'week': 'gata pe săptămâna asta',
      'month': 'gata pe luna asta',
      'year': 'gata pe anul ăsta',
      'other': 'gata',
    });
    return '$_temp0';
  }

  @override
  String reportGoalLeft(String amount) {
    return 'rămân $amount';
  }

  @override
  String reportGoalLeftIn(String amount, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'azi',
      'week': 'săptămâna asta',
      'month': 'luna asta',
      'year': 'anul ăsta',
      'other': '',
    });
    return 'rămân $amount $_temp0';
  }

  @override
  String reportGoalOver(String amount) {
    return 'depășit cu $amount';
  }

  @override
  String get reportGoalMet => 'Atins';

  @override
  String get reportGoalMissed => 'Ratat';

  @override
  String get reportGoalWithin => 'În limită';

  @override
  String get reportGoalOverWord => 'Depășit';

  @override
  String reportGoalPeriodsMet(int met, int total, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(period, {
      'day': 'zi',
      'week': 'săptămână',
      'month': 'lună',
      'year': 'an',
      'other': 'perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'atins în $met din $total de $_temp0',
      few: 'atins în $met din $total $_temp1',
      one: 'atins în $met din 1 $_temp2',
    );
    return '$_temp3';
  }

  @override
  String reportGoalPlanned(String value, String target) {
    return '$value din $target în plan';
  }

  @override
  String reportGoalGapDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days de zile',
      few: '$days zile',
      one: '1 zi',
    );
    return '$_temp0';
  }

  @override
  String get reportGoalGapNone => 'Încă nimic';

  @override
  String get reportGoalGapLong => 'Peste un an';

  @override
  String reportGoalLimit(int limit) {
    return 'limită $limit';
  }

  @override
  String reportGoalStreak(int count) {
    return '$count la rând';
  }

  @override
  String reportGoalStreakSpoken(int count, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(period, {
      'day': 'zi',
      'week': 'săptămână',
      'month': 'lună',
      'year': 'an',
      'other': 'perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de $_temp0 la rând',
      few: '$count $_temp1 la rând',
      one: '1 $_temp2 la rând',
    );
    return '$_temp3';
  }

  @override
  String get reportGoalStateMet => 'atins';

  @override
  String get reportGoalStateOnPace => 'în ritm';

  @override
  String get reportGoalStateBehind => 'în urmă';

  @override
  String get reportGoalStateOver => 'depășit';

  @override
  String get reportGoalStateMissed => 'ratat';

  @override
  String get reportGoalStateNotStarted => 'neînceput';

  @override
  String get reportGoalStatePlanned => 'planificat';

  @override
  String get reportGoalStateWithin => 'în limită';

  @override
  String get reportGoalStateDueSoon => 'scadent curând';

  @override
  String get reportGoalStatePastLimit => 'peste limită';

  @override
  String reportGoalsOnPace(int onPace, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$onPace/$total de obiective în ritm',
      few: '$onPace/$total obiective în ritm',
      one: '$onPace/1 obiectiv în ritm',
    );
    return '$_temp0';
  }

  @override
  String reportGoalsMet(int met, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$met/$total de obiective atinse',
      few: '$met/$total obiective atinse',
      one: '$met/1 obiectiv atins',
    );
    return '$_temp0';
  }

  @override
  String get reportInsightAttention => 'Necesită atenție';

  @override
  String get reportInsightNotable => 'Merită o privire';

  @override
  String get reportInsightObservation => 'Bine de știut';

  @override
  String get reportInsightInfo => 'Informativ';

  @override
  String get reportInsightBills => 'Facturi';

  @override
  String get reportInsightNextTrip => 'Următoarea călătorie';

  @override
  String reportInsightBehind(String progress, String more) {
    return '$progress, $more';
  }

  @override
  String reportInsightOver(String progress, String period, String over) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'azi',
      'week': 'săptămâna asta',
      'month': 'luna asta',
      'year': 'anul ăsta',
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
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'zile',
      'week': 'săptămâni',
      'month': 'luni',
      'year': 'ani',
      'other': 'perioade',
    });
    String _temp2 = intl.Intl.selectLogic(period, {
      'day': 'zi',
      'week': 'săptămână',
      'month': 'lună',
      'year': 'an',
      'other': 'perioadă',
    });
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'seria de $count de $_temp0 s-a încheiat',
      few: 'seria de $count $_temp1 s-a încheiat',
      one: 'seria de 1 $_temp2 s-a încheiat',
    );
    return '$_temp3';
  }

  @override
  String reportInsightAllowance(String left, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'rămân $left din $total de zile',
      few: 'rămân $left din $total zile',
      one: 'rămân $left din 1 zi',
    );
    return '$_temp0';
  }

  @override
  String reportInsightMonthsToGo(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: 'mai sunt $months de luni',
      few: 'mai sunt $months luni',
      one: 'mai e 1 lună',
    );
    return '$_temp0';
  }

  @override
  String reportInsightAllowanceUnused(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days de zile nefolosite',
      few: '$days zile nefolosite',
      one: '1 zi nefolosită',
    );
    return '$_temp0';
  }

  @override
  String reportInsightDaysLeftInYear(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days de zile până la final de an',
      few: '$days zile până la final de an',
      one: '1 zi până la final de an',
    );
    return '$_temp0';
  }

  @override
  String reportInsightGapOverdue(int days, int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days de zile de la ultima dată',
      few: '$days zile de la ultima dată',
      one: '1 zi de la ultima dată',
    );
    return '$_temp0, limita e $limit';
  }

  @override
  String reportInsightGapOverdueLong(int limit) {
    return 'peste un an de la ultima dată, limita e $limit';
  }

  @override
  String reportInsightGapDue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'scadent în $days de zile',
      few: 'scadent în $days zile',
      one: 'scadent în 1 zi',
    );
    return '$_temp0';
  }

  @override
  String reportInsightExpires(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'expiră în $days de zile',
      few: 'expiră în $days zile',
      one: 'expiră în 1 zi',
      zero: 'expiră azi',
    );
    return '$_temp0';
  }

  @override
  String reportInsightExpired(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'a expirat acum $days de zile',
      few: 'a expirat acum $days zile',
      one: 'a expirat acum 1 zi',
      zero: 'a expirat azi',
    );
    return '$_temp0';
  }

  @override
  String reportInsightUnmarked(String day, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile nemarcate, ultima pe $day',
      few: '$count zile nemarcate, ultima pe $day',
      one: 'nemarcat pe $day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightEpisodeNext(String day) {
    return 'după intervalul obișnuit, următorul pe la $day';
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
      other: '$count de seri târzii',
      few: '$count seri târzii',
      one: '1 seară târzie',
    );
    return '$_temp0 într-o săptămână';
  }

  @override
  String reportInsightWeekend(String hours) {
    return '$hours în weekend';
  }

  @override
  String reportInsightShortNights(int count, String hours) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de nopți',
      few: '$count nopți',
      one: '1 noapte',
    );
    return '$_temp0 sub $hours într-o săptămână';
  }

  @override
  String reportInsightBedtimeSpread(String spread) {
    return 'orele de culcare variază cu $spread';
  }

  @override
  String reportInsightMeetingShare(String hours, String percent) {
    return '$hours, $percent % din orele de lucru';
  }

  @override
  String reportInsightCancelled(int cancelled, int planned) {
    String _temp0 = intl.Intl.pluralLogic(
      planned,
      locale: localeName,
      other: '$cancelled din $planned anulate',
      few: '$cancelled din $planned anulate',
      one: '$cancelled din 1 anulat',
    );
    return '$_temp0';
  }

  @override
  String reportInsightRestGap(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'o pauză de $days de zile',
      few: 'o pauză de $days zile',
      one: 'o pauză de 1 zi',
    );
    return '$_temp0';
  }

  @override
  String reportInsightBillsAhead(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$amount de plătit în următoarele $days de zile',
      few: '$amount de plătit în următoarele $days zile',
      one: '$amount de plătit în ziua următoare',
    );
    return '$_temp0';
  }

  @override
  String reportInsightBillsYear(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$amount pe an pentru $count de facturi',
      few: '$amount pe an pentru $count facturi',
      one: '$amount pe an pentru 1 factură',
    );
    return '$_temp0';
  }

  @override
  String reportInsightTagGapLong(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days de zile de la ultima dată, mai mult ca de obicei',
      few: '$days zile de la ultima dată, mai mult ca de obicei',
      one: '1 zi de la ultima dată, mai mult ca de obicei',
    );
    return '$_temp0';
  }

  @override
  String reportInsightTagTop(String category, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'cel mai des în $category, în $days de zile',
      few: 'cel mai des în $category, în $days zile',
      one: 'cel mai des în $category, într-o zi',
    );
    return '$_temp0';
  }

  @override
  String reportInsightLeadTime(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'de obicei programat cu $days de zile înainte',
      few: 'de obicei programat cu $days zile înainte',
      one: 'de obicei programat cu o zi înainte',
      zero: 'de obicei programat în aceeași zi',
    );
    return '$_temp0';
  }

  @override
  String reportInsightOpenPast(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de deschise după termen',
      few: '$count deschise după termen',
      one: '1 deschis după termen',
    );
    return '$_temp0';
  }

  @override
  String reportInsightAhead(int count, String day) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count urmează până la $day',
      one: '1 urmează până la $day',
    );
    return '$_temp0';
  }

  @override
  String reportInsightTrip(String title, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$title peste $days de zile',
      few: '$title peste $days zile',
      one: '$title mâine',
      zero: '$title azi',
    );
    return '$_temp0';
  }

  @override
  String reportInsightUpOn(String value, String percent, String period) {
    return '$value, cu $percent % mai mult față de $period';
  }

  @override
  String reportInsightDownOn(String value, String percent, String period) {
    return '$value, cu $percent % mai puțin față de $period';
  }

  @override
  String reportDueOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile întârziere',
      few: '$count zile întârziere',
      one: '1 zi întârziere',
      zero: 'Termen depășit azi',
    );
    return '$_temp0';
  }

  @override
  String reportDueIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Scadent în $count de zile',
      few: 'Scadent în $count zile',
      one: 'Scadent în 1 zi',
      zero: 'Scadent azi',
    );
    return '$_temp0';
  }

  @override
  String reportDueExpires(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Expiră în $count de zile',
      few: 'Expiră în $count zile',
      one: 'Expiră în 1 zi',
      zero: 'Expiră azi',
    );
    return '$_temp0';
  }

  @override
  String reportDueExpired(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Expirat de $count de zile',
      few: 'Expirat de $count zile',
      one: 'Expirat de 1 zi',
      zero: 'Expirat azi',
    );
    return '$_temp0';
  }

  @override
  String get reportDueNotMarked => 'nemarcat';

  @override
  String get reportDueLong => 'Acum peste un an';

  @override
  String reportLastSeenAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'acum $count de zile',
      few: 'acum $count zile',
      one: 'ieri',
      zero: 'azi',
    );
    return '$_temp0';
  }

  @override
  String reportCancelledCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de anulate',
      few: '$count anulate',
      one: '1 anulat',
    );
    return '$_temp0';
  }

  @override
  String reportLeadTime(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'programat cu $count de zile înainte',
      few: 'programat cu $count zile înainte',
      one: 'programat cu 1 zi înainte',
      zero: 'programat în aceeași zi',
    );
    return '$_temp0';
  }

  @override
  String reportDaysUntil(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'peste $count de zile',
      few: 'peste $count zile',
      one: 'mâine',
      zero: 'azi',
    );
    return '$_temp0';
  }

  @override
  String reportWorkingDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile lucrătoare',
      few: '$count zile lucrătoare',
      one: '1 zi lucrătoare',
    );
    return '$_temp0';
  }

  @override
  String reportPublicHolidays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de sărbători legale',
      few: '$count sărbători legale',
      one: '1 sărbătoare legală',
    );
    return '$_temp0';
  }

  @override
  String reportCaptionCountedAs(String hours) {
    return 'Ore incl. $hours socotite fix';
  }

  @override
  String reportCountedAsSpoken(String hours) {
    return 'inclusiv $hours socotite fix';
  }

  @override
  String get reportSectionTags => 'După tag';

  @override
  String get reportSectionWhen => 'Când';

  @override
  String get reportSectionBalance => 'Echilibru';

  @override
  String reportTagCount(String kind, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de seri',
      few: '$count seri',
      one: '1 seară',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de călătorii',
      few: '$count călătorii',
      one: '1 călătorie',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de revizii',
      few: '$count revizii',
      one: '1 revizie',
    );
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de ședințe',
      few: '$count ședințe',
      one: '1 ședință',
    );
    String _temp4 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'de $count de ori',
      few: 'de $count ori',
      one: 'o dată',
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
      other: '$count de zile',
      few: '$count zile',
      one: '1 zi',
    );
    return '$_temp0';
  }

  @override
  String reportTagLastSeen(String when, String day) {
    String _temp0 = intl.Intl.selectLogic(when, {
      'today': 'azi',
      'yesterday': 'ieri',
      'other': 'ultima dată $day',
    });
    return '$_temp0';
  }

  @override
  String reportTagSpoken(String name, String facts) {
    return 'tagul $name, $facts';
  }

  @override
  String reportTagName(String name) {
    return 'tagul $name';
  }

  @override
  String reportTagsMoreSpoken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Încă $count de taguri',
      few: 'Încă $count taguri',
      one: 'Încă un tag',
    );
    return '$_temp0';
  }

  @override
  String get reportTagsLessSpoken => 'Arată mai puține taguri';

  @override
  String reportWhenBusiest(String weekday, String hours) {
    return 'Cel mai des: $weekday · $hours';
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
      other: '$count de zile cu oră',
      few: '$count zile cu oră',
      one: '1 zi cu oră',
    );
    return 'Când. Cea mai plină zi $weekday, cea mai plină oră de la $from la $to, din $_temp0.';
  }

  @override
  String reportBalanceSpoken(String area, String hours, String percent) {
    return '$area, $hours, $percent din ore';
  }

  @override
  String get reportCompareWith => 'Compară cu';

  @override
  String get reportComparePrevious => 'Perioada anterioară';

  @override
  String get reportCompareLastYear => 'Aceeași perioadă anul trecut';

  @override
  String get reportCompareNoViews => 'Nicio vizualizare salvată';

  @override
  String reportCaptionBeside(String view) {
    return 'alături de $view';
  }

  @override
  String get reportLegendLastYear => 'Anul trecut';

  @override
  String reportTrendLastYearSpoken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de evenimente',
      few: '$count evenimente',
      one: '1 eveniment',
    );
    return 'aceeași perioadă anul trecut, $_temp0';
  }

  @override
  String get reportPeriodLastYear => 'Anul trecut';

  @override
  String get reportSectionRecords => 'Recorduri';

  @override
  String get reportSectionMonths => 'Luni';

  @override
  String get reportDetailOpensHint => 'Deschide detaliile';

  @override
  String reportDetailOverTimeOf(String name) {
    return '$name în timp';
  }

  @override
  String get calendarSettingsReportTitle => 'Cardurile raportului';

  @override
  String get calendarSettingsReportDescription =>
      'Ce carduri arată raportul și în ce ordine';

  @override
  String get reportCardsSectionTitle => 'Carduri';

  @override
  String get reportCardsReset => 'Resetează la implicit';

  @override
  String get reportCardsResetDone => 'Ordinea și cardurile au fost resetate';

  @override
  String get reportRecordBusiestMonth => 'Luna de vârf';

  @override
  String get reportRecordBusiestWeek => 'Săptămâna de vârf';

  @override
  String get reportRecordSocialMonth => 'Socializare maximă';

  @override
  String get reportRecordMoneyMonth => 'Cheltuieli maxime';

  @override
  String get reportRecordLongestTrip => 'Călătorie maximă';

  @override
  String get reportRecordLongestStreak => 'Serie maximă';

  @override
  String get reportRecordLongestGap => 'Pauză maximă';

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
    return '$first–$last $month';
  }

  @override
  String reportYearSpanSpoken(String first, String last) {
    return 'de la $first până la $last';
  }

  @override
  String reportYearDaySpoken(String day) {
    return 'pe $day';
  }

  @override
  String reportYearMonthsSpoken(String category, String span, String months) {
    return '$category, $span. Pe luni: $months.';
  }

  @override
  String reportYearMonthValue(String month, String value) {
    return '$month $value';
  }

  @override
  String reportGoalLongestStreak(int count) {
    return 'serie maximă $count';
  }

  @override
  String reportGoalLongestStreakSpoken(String period, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de zile',
      few: '$count zile',
      one: '1 zi',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de săptămâni',
      few: '$count săptămâni',
      one: '1 săptămână',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de luni',
      few: '$count luni',
      one: '1 lună',
    );
    String _temp3 = intl.Intl.selectLogic(period, {
      'day': 'serie maximă de $_temp0',
      'week': 'serie maximă de $_temp1',
      'month': 'serie maximă de $_temp2',
      'other': 'serie maximă $count',
    });
    return '$_temp3';
  }

  @override
  String reportBalanceLastYear(String hours) {
    return 'anul trecut $hours';
  }

  @override
  String reportBalanceLastYearSpoken(
    String area,
    String hours,
    String lastHours,
  ) {
    return '$area, $hours, anul trecut $lastHours';
  }

  @override
  String get howToUseAntaDesc => 'Calendar, notițe, copii de rezervă și setări';

  @override
  String get guideHubIntro =>
      'Patru ghiduri scurte. Căutarea de aici caută în toate patru deodată.';

  @override
  String get guideHubSectionGuides => 'Ghiduri';

  @override
  String get guideBookCalendarCaption =>
      'Ecranul, evenimentele, alertele, prezența, sumarul, un calendar de exercițiu';

  @override
  String get guideBookNotesTitle => 'Notițele și editorul';

  @override
  String get guideBookNotesCaption =>
      'Dosare, scris, markdown, liste, scurtăturile tale, registrul de bani, autocompletare, contoare';

  @override
  String get guideBookSyncTitle => 'Sincronizare și partajare';

  @override
  String get guideBookSyncCaption =>
      'Telefoanele la zi, împerecherea, partajarea evenimentelor, categoriilor și folderelor, oprirea';

  @override
  String get syncGuideIntro =>
      'Ține-ți telefoanele la zi și partajează ce alegi cu o singură persoană.';

  @override
  String get guideBookAppTitle => 'Copii de rezervă și setări';

  @override
  String get guideBookAppCaption =>
      'Meniul principal, o copie a notițelor tale, setările';

  @override
  String get notesGuideIntro =>
      'Atinge o pagină. Fiecare exemplu arată ce scrii și ce obții.';

  @override
  String get appGuideIntro =>
      'Atinge o pagină. Nimic de aici nu schimbă o setare.';

  @override
  String get guideExampleTyped => 'Scrii';

  @override
  String get guideExampleShown => 'Obții';

  @override
  String get notesGuidePageBasics => 'Dosare și notițe';

  @override
  String get notesGuidePageBasicsCaption =>
      'Cum creezi, regăsești, muți, etichetezi și ștergi o notiță';

  @override
  String get notesGuideBasicsLead =>
      'ANTA ține notițele în dosare, ca foile în bibliorafturi. Pe primul ecran sunt dosarele tale: creează unul acolo, iar notițele merg înăuntru.';

  @override
  String get notesGuideBasicsCreateTitle => 'Cum faci o notiță';

  @override
  String notesGuideBasicsCreateBody(String newNote) {
    return 'Deschide un dosar și atinge „$newNote” din partea de jos. Notița se deschide pe loc și e păstrată de la prima literă. Titlul poate veni mai târziu: atinge titlul de sus pentru a-l scrie.';
  }

  @override
  String get notesGuideBasicsFoldersTitle => 'Dosare în dosare';

  @override
  String notesGuideBasicsFoldersBody(String newFolder) {
    return '„$newFolder” face un dosar acolo unde ești. Dosarele pot ține dosare, așa că un biblioraft poate avea secțiuni. Atinge un dosar pentru a intra; săgeata de sus te scoate înapoi.';
  }

  @override
  String get notesGuideBasicsSavedTitle => 'Nu există buton de salvare';

  @override
  String notesGuideBasicsSavedBody(String saveStatusSaved) {
    return 'O notiță se salvează singură la câteva secunde după ce te oprești din scris, și încă o dată când o părăsești. Cuvântul din partea de sus a notiței spune „$saveStatusSaved” când s-a terminat.';
  }

  @override
  String get notesGuideBasicsReopenTitle => 'ANTA se deschide unde ai rămas';

  @override
  String get notesGuideBasicsReopenBody =>
      'Închide aplicația în mijlocul unei notițe și ea revine la notița aceea, pe același rând. Și dosarele își țin minte locul.';

  @override
  String get notesGuideBasicsMenuTitle => 'Meniul ⋮ al unui dosar';

  @override
  String notesGuideBasicsMenuBody(
    String renameFolder,
    String moveToFolder,
    String sortBy,
    String shareFolder,
    String importNoteOrFolder,
    String select,
  ) {
    return '„$renameFolder”, „$moveToFolder”, „$sortBy”, „$shareFolder” și „$importNoteOrFolder” stau în ⋮ din partea de sus a unui dosar; meniul ⋮ de pe primul ecran are doar „$sortBy”, „$select” și „$importNoteOrFolder”. „$select” începe alegerea mai multor notițe deodată.';
  }

  @override
  String get notesGuideBasicsHoldTitle =>
      'Ține apăsat pentru a alege mai multe';

  @override
  String notesGuideBasicsHoldBody(
    String moveSelected,
    String labelSelected,
    String shareSelected,
    String deleteSelected,
  ) {
    return 'Ține apăsat pe o notiță sau pe un dosar pentru a-l selecta, apoi atinge altele pentru a le adăuga. Apare o bară cu „$moveSelected”, „$labelSelected”, „$shareSelected” și „$deleteSelected” pentru toată selecția.';
  }

  @override
  String get notesGuideBasicsSortTitle => 'Sortare și aranjare';

  @override
  String notesGuideBasicsSortBody(String sortNotes, String sortByCustom) {
    return '„$sortNotes” ordonează un dosar după titlu, după dată sau după eticheta de culoare. Alege „$sortByCustom” pentru a aranja singur notițele și dosarele, trăgându-le.';
  }

  @override
  String get notesGuideBasicsLabelsTitle => 'Etichete de culoare';

  @override
  String notesGuideBasicsLabelsBody(String labelAction, String sortByLabel) {
    return '„$labelAction” dă unei notițe sau unui dosar o culoare, desenată ca o dungă pe margine. Sortarea după „$sortByLabel” le grupează după culoare.';
  }

  @override
  String get notesGuideBasicsDeleteTitle => 'Ștergerea';

  @override
  String notesGuideBasicsDeleteBody(String guideBookAppTitle) {
    return 'Ștergerea întreabă mai întâi, apoi e definitivă: nu există un coș din care să iei notița înapoi. Un dosar șters își ia notițele cu el. Calea înapoi e o copie de rezervă – ghidul „$guideBookAppTitle” arată cum să ții una.';
  }

  @override
  String get notesGuideBasicsSearchTitle => 'Cum găsești o notiță';

  @override
  String get notesGuideBasicsSearchBody =>
      'Lupa de sus caută în toate dosarele: în titluri și în textul din notițe. Atinge un rezultat pentru a deschide notița.';

  @override
  String get notesGuideBasicsAllTitle => 'Toate notițele, cele recente';

  @override
  String notesGuideBasicsAllBody(String allNotes, String recent) {
    return 'Primul dosar are două rânduri care nu sunt dosare: „$allNotes” arată fiecare notiță într-un singur loc, iar „$recent” pe cele atinse ultima dată.';
  }

  @override
  String get notesGuidePageEditor => 'Cum scrii o notiță';

  @override
  String get notesGuidePageEditorCaption =>
      'Ecranul, bara de deasupra tastaturii, meniul ⋮, anulare, căutare';

  @override
  String get notesGuideEditorLead =>
      'O notiță e o pagină de text. Câteva semne îi dau formă, iar bara de deasupra tastaturii le scrie pentru tine.';

  @override
  String get notesGuideEditorLiveTitle => 'Vezi rezultatul în timp ce scrii';

  @override
  String get notesGuideEditorLiveBody =>
      'Scrie **îngroșat** și stelele dispar, lăsând text îngroșat. Semnele reapar doar pe rândul pe care te afli, ca să le poți schimba; pleci mai departe și se ascund.';

  @override
  String get notesGuideEditorBarTitle => 'Bara de deasupra tastaturii';

  @override
  String notesGuideEditorBarBody(
    String headers,
    String bulletList,
    String checkbox,
  ) {
    return 'Fiecare buton scrie o formă pentru tine – „$headers”, „$bulletList”, „$checkbox” – așa că nu trebuie să ții minte niciun semn. Selectează mai întâi un text și forma îl îmbracă. Bara se derulează lateral; mai sunt butoane spre dreapta.';
  }

  @override
  String get notesGuideEditorUndoTitle => 'Anulare și refacere';

  @override
  String get notesGuideEditorUndoBody =>
      'Cele două săgeți de pe bară iau înapoi sau refac ultimele schimbări, de câți pași ai nevoie.';

  @override
  String get notesGuideEditorTitleTitle => 'Titlul';

  @override
  String get notesGuideEditorTitleBody =>
      'Atinge titlul de sus pentru a-l schimba. Două notițe din același dosar nu pot purta același titlu; ANTA îți spune când s-ar întâmpla.';

  @override
  String get notesGuideEditorMenuTitle => 'Meniul ⋮';

  @override
  String notesGuideEditorMenuBody(
    String shareNote,
    String moveToFolder,
    String labelAction,
    String openFolder,
    String deleteNote,
  ) {
    return '„$shareNote” dă textul notiței altei aplicații, „$moveToFolder” o mută în alt dosar, „$labelAction” o colorează, „$openFolder” arată unde stă, iar „$deleteNote” o șterge – după ce întreabă.';
  }

  @override
  String get notesGuideEditorFindTitle => 'Căutare în această notiță';

  @override
  String get notesGuideEditorFindBody =>
      'Lupa de sus caută doar în această notiță. Săgețile sar din potrivire în potrivire, o atingere pe numărul de potriviri le listează pe toate, iar meniul de opțiuni al barei adaugă un câmp de înlocuire.';

  @override
  String get notesGuideEditorFontTitle => 'Text mai mare sau mai mic';

  @override
  String notesGuideEditorFontBody(
    String decreaseFontSize,
    String increaseFontSize,
  ) {
    return '„$decreaseFontSize” și „$increaseFontSize” de pe bară schimbă mărimea textului în toate notițele. Mărimea textului din telefon se aplică peste.';
  }

  @override
  String get notesGuideEditorTapTitle => 'Ce poți atinge';

  @override
  String get notesGuideEditorTapBody =>
      'Atinge o casetă de bifat ca să o bifezi, un #tag ca să găsești fiecare notiță care îl are, un [[link către o notiță]] ca să o deschizi, un total \$\$ ca să vezi ce a intrat în el, un link web ca să îl deschizi.';

  @override
  String get notesGuidePageMarkdown => 'Bazele markdown';

  @override
  String get notesGuidePageMarkdownCaption =>
      'Titluri, îngroșat, liste, casete de bifat, citate, linkuri, tabele';

  @override
  String get notesGuideMarkdownLead =>
      'Markdown e un pumn de semne care dau formă textului simplu. Le scrii tu, sau le scrie bara.';

  @override
  String get notesGuideExHeadingSource =>
      '# Zi de picioare\n## Încălzire\nCinci minute pe bicicletă';

  @override
  String get notesGuideExHeadingCaption =>
      'Un # și un spațiu încep un titlu. Două fac unul mai mic.';

  @override
  String get notesGuideExEmphasisSource =>
      'Zi **grea**, *a mers bine*, ~~ramat~~ sărit, ==record nou==';

  @override
  String get notesGuideExEmphasisCaption =>
      'Două stele fac textul îngroșat, una cursiv, două tilde îl taie, două semne egal îl evidențiază.';

  @override
  String get notesGuideExListSource =>
      '- Genuflexiuni\n- Împins din culcat\n- Ramat';

  @override
  String get notesGuideExListCaption =>
      'O liniuță și un spațiu fac o bulină. Enter la capătul unui element începe următorul; Enter pe un element gol încheie lista.';

  @override
  String get notesGuideExNumberedSource =>
      '1. Încălzire\n2. Seturi de lucru\n3. Întindere';

  @override
  String get notesGuideExNumberedCaption =>
      'Un număr și un punct fac o listă numerotată. Enter continuă numărătoarea pentru tine.';

  @override
  String get notesGuideExTaskSource => '- [ ] Apă\n- [x] Proteină';

  @override
  String notesGuideExTaskCaption(String checkbox) {
    return 'Liniuță, spațiu și [ ] fac o casetă de bifat. Atinge-o ca să o bifezi; butonul „$checkbox” al barei începe una.';
  }

  @override
  String get notesGuideExQuoteSource => '> Tehnica înaintea greutății';

  @override
  String get notesGuideExQuoteCaption =>
      'Un > separă un rând ca citat, cu o bară în stânga lui.';

  @override
  String get notesGuideExLinkSource => '[Program](https://example.com)';

  @override
  String get notesGuideExLinkCaption =>
      'Textul în paranteze drepte, adresa în paranteze rotunde. Atinge textul pentru a deschide adresa.';

  @override
  String get notesGuideMarkdownTableTitle => 'Tabele, în varianta simplă';

  @override
  String notesGuideMarkdownTableBody(String shortcutTable) {
    return 'Celulele dintre bare verticale fac un rând de tabel. ANTA afișează un astfel de rând într-un font cu lățime fixă, ca să se alinieze coloanele; butonul „$shortcutTable” al barei scrie unul gol.';
  }

  @override
  String get notesGuidePageLists => 'Liste și imbricare';

  @override
  String get notesGuidePageListsCaption =>
      'Continuarea unei liste, indentarea elementelor și readucerea lor, casete de bifat';

  @override
  String get notesGuideListsLead =>
      'Cele mai multe notițe sunt liste: exerciții, seturi, cumpărături. ANTA le ține în ordine în timp ce scrii.';

  @override
  String get notesGuideExNestedSource =>
      '- Picioare\n  - Genuflexiuni 5×5\n  - Fandări\n- Spate\n  - Îndreptări';

  @override
  String get notesGuideExNestedCaption =>
      'Un element împins înăuntru sub altul e imbricat. Primește o bulină goală; un al treilea nivel, un pătrat.';

  @override
  String get notesGuideListsEnterTitle => 'Enter continuă lista';

  @override
  String get notesGuideListsEnterBody =>
      'Enter la capătul unui element începe următorul la aceeași adâncime – la o casetă de bifat, o casetă nouă goală; la un număr, numărul următor. Enter pe un element gol îl scoate cu un nivel în afară; pe un element de pe primul nivel, încheie lista și lasă un rând simplu.';

  @override
  String get notesGuideListsNestTitle => 'Trei feluri de a imbrica';

  @override
  String get notesGuideListsNestBody =>
      'Pe un element gol, apasă Spațiu o dată ca să-l împingi sub elementul de deasupra. Sau glisează spre dreapta rândul pe care ești. Sau atinge săgeata de indentare a barei. Glisarea spre stânga, săgeata de reducere a indentării sau Enter pe un element gol îl scoate înapoi.';

  @override
  String get notesGuideListsCapTitle => 'Câte o treaptă';

  @override
  String get notesGuideListsCapBody =>
      'Un element poate sta cu un nivel mai adânc decât elementul de deasupra lui, niciodată mai mult, așa că o listă nu poate fugi de pe ecran.';

  @override
  String get notesGuideListsTaskTitle => 'Bifatul';

  @override
  String get notesGuideListsTaskBody =>
      'Atinge o casetă de bifat ca să o bifezi și încă o dată ca să o debifezi. Tastatura rămâne unde e, așa că o listă de seturi se poate bifa în mijlocul antrenamentului.';

  @override
  String get notesGuidePageOwn => 'Markdown-ul propriu al ANTA';

  @override
  String get notesGuidePageOwnCaption =>
      'Taguri, casete, culori, text fantomă, linkuri între notițe, data de azi';

  @override
  String get notesGuideOwnLead =>
      'Câteva forme sunt doar ale ANTA. Fiecare are și un buton pe bară.';

  @override
  String get notesGuideExTagSource => 'Îndreptări 140 kg #record #picioare';

  @override
  String get notesGuideExTagCaption =>
      'Un cuvânt după # e un tag. Atinge-l ca să găsești fiecare notiță care îl poartă.';

  @override
  String get notesGuideExCalloutSource =>
      '> [!TIP]\n> Încălzește-te înainte de seturile grele';

  @override
  String get notesGuideExCalloutCaption =>
      'Un citat care începe cu [!TIP] devine o casetă colorată cu o pictogramă. NOTE, WARNING, IMPORTANT, SUCCESS și QUESTION merg la fel, în locul lui TIP.';

  @override
  String notesGuideExColourSource(String open, String close) {
    return '${open}red:Efort maxim$close și ==green:gata==';
  }

  @override
  String notesGuideExColourCaption(String markdownColorsTitle) {
    return 'Un nume de culoare înaintea textului îl colorează; între două semne egal, colorează evidențierea. Numele sunt red, orange, yellow, green, teal, blue, purple, pink și gray – sau ale tale, din „$markdownColorsTitle”.';
  }

  @override
  String notesGuideExGhostSource(String open, String close) {
    return 'Genuflexiuni $open${open}greutate$close$close kg × $open${open}repetări$close$close';
  }

  @override
  String notesGuideExGhostCaption(String shortcutGhostText) {
    return 'Textul între acolade duble e text fantomă, un loc de completat afișat estompat. Atinge-l și scrie ca să-l completezi – un șablon pentru un antrenament pe care îl repeți. Butonul „$shortcutGhostText” al barei face unul.';
  }

  @override
  String get notesGuideExWikiSource =>
      'Aceeași încălzire ca la [[Zi de picioare]]';

  @override
  String get notesGuideExWikiCaption =>
      'Titlul unei notițe între paranteze drepte duble face un link către ea. Atinge-l ca să deschizi notița; dacă nicio notiță nu are titlul acela, ANTA îți spune.';

  @override
  String get notesGuideOwnDateTitle => 'Data de azi';

  @override
  String notesGuideOwnDateBody(String currentDate) {
    return 'Butonul „$currentDate” al barei scrie data de azi, așa că un rând de jurnal începe de la sine.';
  }

  @override
  String get notesGuidePageMoney => 'Registrul de bani';

  @override
  String get notesGuidePageMoneyCaption =>
      'Rândurile care încep cu \$ se adună';

  @override
  String notesGuideMoneyLead(
    String moneyLedgerEnabledLabel,
    String settingsRowEditor,
    String moneySection,
  ) {
    return 'Orice notiță poate ține un total cumulat. Pornește mai întâi „$moneyLedgerEnabledLabel” din „$settingsRowEditor” › „$moneySection”; apoi rândurile care încep cu \$ sunt registrul, iar restul rămâne text obișnuit.';
  }

  @override
  String get notesGuideExMoneyBasicSource =>
      '\$= 500 buget\n\$- 40 sală\n\$+ 25 rambursare\n\$\$ rămas';

  @override
  String get notesGuideExMoneyBasicCaption =>
      '\$= stabilește suma inițială, \$- cheltuie, \$+ adaugă – fiecare dintre ele arată soldul de după el, în gri. \$\$ arată totalul de până aici ca un jeton colorat.';

  @override
  String get notesGuideExMoneyMonthsSource =>
      '## Martie\n\$= 500\n\$- 120 pantofi\n\$? Martie';

  @override
  String get notesGuideExMoneyMonthsCaption =>
      '\$? arată cât s-a schimbat de la ultimul \$=. Un \$= sub titlul fiecărei luni face un registru lunar.';

  @override
  String get notesGuideExMoneyTargetSource =>
      '\$= 500\n\$! 300 cumpărături\n\$- 120 cumpărături\n\$!';

  @override
  String get notesGuideExMoneyTargetCaption =>
      '\$! cu o sumă pune o țintă. Un \$! singur arată cât a mai rămas din ea după cheltuielile de atunci – verde cât ești sub ea, roșu când ai trecut peste. Niciunul nu schimbă soldul.';

  @override
  String get notesGuideMoneyTapTitle => 'Atinge un total';

  @override
  String get notesGuideMoneyTapBody =>
      'Atinge o valoare \$\$ sau \$? ca să vezi fiecare rând care a intrat în ea.';

  @override
  String get notesGuideMoneyMoreTitle => 'Înmulțire și împărțire';

  @override
  String get notesGuideMoneyMoreBody =>
      '\$* 1.19 înmulțește soldul, pentru o taxă; \$/ 2 îl împarte, pentru o notă de plată împărțită la doi.';

  @override
  String get notesGuideMoneySettingsTitle => 'Moneda și soldul inițial';

  @override
  String notesGuideMoneySettingsBody(
    String settingsRowEditor,
    String moneySection,
    String moneyLedgerEnabledLabel,
  ) {
    return '„$settingsRowEditor” › „$moneySection” stabilește și simbolul, locul lui și un sold inițial de la care începe fiecare notiță; fiecare notiță poate avea și propria monedă. Dacă rândurile cu \$ apar ca text simplu, „$moneyLedgerEnabledLabel” e încă oprit acolo.';
  }

  @override
  String get notesGuideMoneyCalendarTitle => 'În calendar';

  @override
  String get notesGuideMoneyCalendarBody =>
      'Notița asociată unui eveniment își arată banii în calendar: o bară sub zi și totalul lunii în antet.';

  @override
  String get notesGuideMoneyButtonsTitle => 'Pe bară';

  @override
  String notesGuideMoneyButtonsBody(
    String shortcutMoneyAdd,
    String shortcutMoneySubtract,
    String shortcutMoneyStart,
    String shortcutMoneyTotal,
    String shortcutMoneyChange,
    String shortcutMoneyTarget,
  ) {
    return 'Fiecare rând de registru are un buton: „$shortcutMoneyAdd”, „$shortcutMoneySubtract”, „$shortcutMoneyStart”, „$shortcutMoneyTotal”, „$shortcutMoneyChange”, „$shortcutMoneyTarget”.';
  }

  @override
  String get notesGuidePageBar => 'Bara';

  @override
  String get notesGuidePageBarCaption =>
      'Rearanjarea butoanelor, scurtăturile tale, mai multe bare';

  @override
  String notesGuideBarLead(String settingsRowEditor) {
    return 'Bara de deasupra tastaturii e a ta, s-o aranjezi. Tot ce ține de ea se află în „$settingsRowEditor”.';
  }

  @override
  String get notesGuideBarShortcutsTitle => 'Scurtături';

  @override
  String notesGuideBarShortcutsBody(String shortcuts) {
    return 'Fiecare buton e o scurtătură: un text pe care îl scrie sau îl pune în jurul selecției tale. Sub „$shortcuts”, trage-le ca să le reordonezi și ascunde-le pe cele pe care nu le folosești.';
  }

  @override
  String get notesGuideBarOwnTitle => 'Scurtătura ta';

  @override
  String notesGuideBarOwnBody(String shortcuts, String page) {
    return 'Atinge + pe pagina „$shortcuts” ca să faci una: un rând pe care îl scrii des – un format de set, titlul cu care începi fiecare zi – devine un buton. „$page” din acest ghid arată cum.';
  }

  @override
  String get notesGuideBarUtilityTitle => 'Butoane utilitare';

  @override
  String notesGuideBarUtilityBody(String utilityButtons) {
    return 'Anulare, refacere, indentare, lipire, mărimea textului, partajare, contoare, salt la început sau la sfârșit: „$utilityButtons” alege care dintre ele apar și în ce ordine.';
  }

  @override
  String get notesGuideBarReorderTitle => 'Rearanjare din notiță';

  @override
  String notesGuideBarReorderBody(String reorderShortcuts) {
    return 'Butonul „$reorderShortcuts” al barei transformă butoanele în jetoane pe care le poți trage, chiar acolo, în notiță.';
  }

  @override
  String get notesGuideBarProfilesTitle => 'Mai multe bare';

  @override
  String notesGuideBarProfilesBody(
    String manageBarProfiles,
    String switchBar,
    String perNoteBarAssignment,
  ) {
    return '„$manageBarProfiles” păstrează mai mult de o bară – una pentru antrenamente, una pentru bani. De la două în sus, butonul „$switchBar” al barei schimbă bara pentru notița în care ești, iar „$perNoteBarAssignment” listează aceste alegeri.';
  }

  @override
  String get notesGuideBarLayoutTitle => 'Două fâșii sau una';

  @override
  String notesGuideBarLayoutBody(String splitToolbar, String pinUndoRedo) {
    return '„$splitToolbar” ține butoanele utilitare într-o fâșie a lor, în dreapta, care se derulează separat de scurtăturile tale; „$pinUndoRedo” ține anularea și refacerea la vedere cât timp restul barei se derulează.';
  }

  @override
  String get notesGuidePageAutocomplete => 'Autocompletare';

  @override
  String get notesGuidePageAutocompleteCaption =>
      'Listele tale de cuvinte, oferite în timp ce scrii';

  @override
  String get notesGuideAutocompleteLead =>
      'Dă-i aplicației ANTA listele tale – exerciții, mese, clienți – și le oferă în timp ce scrii, așa că un nume lung e o singură atingere.';

  @override
  String get notesGuideAutoListsTitle => 'Fă o listă';

  @override
  String notesGuideAutoListsBody(
    String settingsRowEditor,
    String vocabularySection,
    String vocabularyOptions,
    String vocabularies,
    String vocabularyEditAs,
    String vocabularyViewText,
  ) {
    return '„$settingsRowEditor” › „$vocabularySection” › „$vocabularyOptions” › „$vocabularies”. Adaugă termeni rând cu rând sau pune „$vocabularyEditAs” pe „$vocabularyViewText” și scrie un termen pe rând – e aceeași listă.';
  }

  @override
  String get notesGuideAutoTriggerTitle => 'Scrie @ și câteva litere';

  @override
  String notesGuideAutoTriggerBody(String vocabularyTriggerLabel) {
    return 'După un spațiu, scrie caracterul declanșator („$vocabularyTriggerLabel”, @ dacă nu îl schimbi) și câteva litere: @gen oferă Genuflexiuni – la fel și @flex și o greșeală de tastare ca @gneu. Atinge sugestia și e scrisă pentru tine, ca text simplu.';
  }

  @override
  String get notesGuideAutoKeywordsTitle => 'Alte nume pentru un termen';

  @override
  String get notesGuideAutoKeywordsBody =>
      'După un termen, adaugă ;; și cuvintele pe care le-ai scrie tot pentru el: Genuflexiuni ;; gf, squat. Ele găsesc termenul și nu sunt scrise niciodată în notiță.';

  @override
  String get notesGuideAutoSectionsTitle => 'Secțiuni';

  @override
  String get notesGuideAutoSectionsBody =>
      'Un rând care începe cu ;; e un titlu, iar termenii de sub el sunt secțiunea lui. Dacă dezactivezi o secțiune, termenii ei rămân în listă, dar nu mai sunt oferiți.';

  @override
  String get notesGuideAutoScopeTitle => 'O listă sau o secțiune';

  @override
  String get notesGuideAutoScopeBody =>
      'Numește o listă înaintea celor două puncte – @exerciții:gen – și se caută doar în ea. Numele unei secțiuni merge la fel, iar @exerciții/picioare: numește o secțiune dintr-o singură listă. Două nume cu virgulă între ele caută în amândouă.';

  @override
  String get notesGuideAutoGhostTitle => 'Textul fantomă îți știe listele';

  @override
  String notesGuideAutoGhostBody(String open, String close) {
    return 'Atinge un text fantomă al cărui nume se potrivește cu una dintre listele sau secțiunile tale – $open${open}exerciții$close$close pentru o listă numită Exerciții – și termenii ei sunt oferiți. Un șablon se completează din două atingeri.';
  }

  @override
  String get notesGuideAutoLearnedTitle => 'Ce alegi vine primul';

  @override
  String notesGuideAutoLearnedBody(
    String vocabularyOrder,
    String vocabularyOrderListed,
    String vocabularyForgetUsage,
  ) {
    return 'ANTA ține minte termenii pe care îi alegi și îi oferă primii; cel ales pentru câteva litere vine în față data viitoare când scrii aceleași litere. „$vocabularyOrder” pe „$vocabularyOrderListed” păstrează ordinea listelor tale, iar „$vocabularyForgetUsage” o ia de la capăt.';
  }

  @override
  String get notesGuideAutoByNameTitle => 'O listă doar când o ceri';

  @override
  String notesGuideAutoByNameBody(String vocabularyByNameOnly) {
    return 'Marchează o listă „$vocabularyByNameOnly” și termenii ei nu te încurcă până nu o numești: @persoane: sau un text fantomă numit Persoane.';
  }

  @override
  String get notesGuideAutoPlainTitle => 'Fără caracter declanșator';

  @override
  String notesGuideAutoPlainBody(String vocabularySuggestWithoutTrigger) {
    return '„$vocabularySuggestWithoutTrigger” oferă un termen de îndată ce un cuvânt începe ca el, de la trei litere. E oprit până îl pornești.';
  }

  @override
  String get notesGuideAutoIgnoreTitle => 'Să le ignori nu costă nimic';

  @override
  String notesGuideAutoIgnoreBody(String vocabularySuggestTerms) {
    return 'Scrie mai departe și sugestiile se închid; ce ai scris rămâne exact așa. „$vocabularySuggestTerms” oprește funcția de tot.';
  }

  @override
  String get notesGuidePageCounters => 'Contoare';

  @override
  String get notesGuidePageCountersCaption =>
      'Numere pe care le crești cu o atingere: seturi, pahare de apă, zile la rând';

  @override
  String get notesGuideCountersLead =>
      'Un contor e un număr cu propriul lui +. Ține unul pentru toată aplicația, sau unul per notiță.';

  @override
  String get notesGuideCountersMakeTitle => 'Fă unul';

  @override
  String notesGuideCountersMakeBody(String counterSettings, String addCounter) {
    return '„$counterSettings” din meniul principal listează contoarele tale. „$addCounter” face unul nou: dă-i un nume, o valoare de pornire și un pas.';
  }

  @override
  String get notesGuideCountersNoteTitle => 'Din interiorul unei notițe';

  @override
  String notesGuideCountersNoteBody(String counterInsertTooltip) {
    return 'Butonul „$counterInsertTooltip” al barei listează contoarele tale. Alege unul: crește cu un pas, iar numărul nou e scris acolo unde ești.';
  }

  @override
  String get notesGuideCountersScopeTitle =>
      'Pentru toată aplicația sau per notiță';

  @override
  String notesGuideCountersScopeBody(
    String counterScope,
    String counterScopeGlobalDesc,
    String counterScopePerNoteDesc,
  ) {
    return '„$counterScope” decide: „$counterScopeGlobalDesc” sau „$counterScopePerNoteDesc” – o numărătoare care e doar a acelei notițe.';
  }

  @override
  String get notesGuideCountersPinTitle => 'Fixarea';

  @override
  String notesGuideCountersPinBody(String pinCounter) {
    return '„$pinCounter” ține un contor în capul listei, ca cele folosite zilnic să fie primele.';
  }

  @override
  String get notesGuideCountersShortcutTitle => 'Un buton care numără';

  @override
  String notesGuideCountersShortcutBody(
    String shortcuts,
    String counterBindingsTitle,
  ) {
    return 'În „$shortcuts”, o scurtătură poate fi legată de un contor („$counterBindingsTitle”): fiecare atingere îl poate crește și îi poate scrie numărul – un buton pentru fiecare set.';
  }

  @override
  String get notesGuidePageSettings => 'Unde sunt setările';

  @override
  String get notesGuidePageSettingsCaption => 'Ce găsești pe fiecare pagină';

  @override
  String notesGuideSettingsLead(String settingsHubTitle) {
    return '„$settingsHubTitle” din meniul principal listează fiecare pagină de setări cu un rând despre ce conține; căutarea ei găsește pagina care conține o secțiune, după numele secțiunii.';
  }

  @override
  String notesGuideSettingsGeneralTitle(String settingsRowGeneral) {
    return '„$settingsRowGeneral”';
  }

  @override
  String notesGuideSettingsGeneralBody(String settingsRowGeneralDesc) {
    return '$settingsRowGeneralDesc: ce se deschide la pornire, cum își arată un dosar notițele, încadrarea rândurilor și numerele de rând din editor.';
  }

  @override
  String notesGuideSettingsEditorTitle(String settingsRowEditor) {
    return '„$settingsRowEditor”';
  }

  @override
  String get notesGuideSettingsEditorBody =>
      'Scurtături și bare, butoane utilitare, culori de text, registrul de bani, autocompletarea – fiecare o secțiune pe care o poți plia.';

  @override
  String notesGuideSettingsCountersTitle(String counterSettings) {
    return '„$counterSettings”';
  }

  @override
  String get notesGuideSettingsCountersBody =>
      'Contoarele tale, fixările lor și care dintre ele diferă per notiță.';

  @override
  String notesGuideSettingsLookTitle(
    String settingsRowTheme,
    String languageSettings,
  ) {
    return '„$settingsRowTheme” și „$languageSettings”';
  }

  @override
  String notesGuideSettingsLookBody(String themeSettingsDesc) {
    return '$themeSettingsDesc; engleză, germană sau română. Mărimea textului urmează setarea telefonului.';
  }

  @override
  String get notesGuideSettingsPerNoteTitle =>
      'Ce poate avea fiecare notiță în parte';

  @override
  String get notesGuideSettingsPerNoteBody =>
      'Bara ei, moneda ei și valorile ei de contor. Tot restul e comun tuturor notițelor.';

  @override
  String get notesGuidePageSafe => 'Nimic nu se pierde';

  @override
  String get notesGuidePageSafeCaption =>
      'Salvarea automată, cuvântul de sus, calea înapoi';

  @override
  String get notesGuideSafeLead =>
      'ANTA e făcută ca o notiță să supraviețuiască oricărui lucru, în afară de pierderea telefonului.';

  @override
  String get notesGuideSafeAutosaveTitle => 'Salvat pe măsură ce scrii';

  @override
  String get notesGuideSafeAutosaveBody =>
      'Textul se salvează la câteva secunde după ce te oprești din scris și la fiecare jumătate de minut cât timp continui; o salvare eșuată se reîncearcă. Cel mult ultimul moment s-ar putea pierde.';

  @override
  String get notesGuideSafeStatusTitle => 'Cuvântul de sus';

  @override
  String notesGuideSafeStatusBody(
    String saveStatusSaved,
    String saveStatusSaving,
    String saveStatusUnsaved,
    String saveStatusError,
  ) {
    return '„$saveStatusSaved”, „$saveStatusSaving” sau „$saveStatusUnsaved” – o privire spune cum stau lucrurile. „$saveStatusError” înseamnă că telefonul a refuzat scrierea; continuă, ANTA încearcă din nou.';
  }

  @override
  String get notesGuideSafeEventTitle => 'O notiță la un eveniment';

  @override
  String notesGuideSafeEventBody(String eventLinkedNote) {
    return 'Un eveniment din calendar poate arăta spre o notiță („$eventLinkedNote”): planul unui antrenament, cât a costat. Deschide notița din eveniment.';
  }

  @override
  String get notesGuideSafeBackupTitle => 'Calea înapoi';

  @override
  String notesGuideSafeBackupBody(
    String guideBookAppTitle,
    String guideBookSyncTitle,
  ) {
    return 'Ștergerea e definitivă, iar acest telefon ține singura copie până când mai faci una. Ghidul „$guideBookAppTitle” arată cum faci o copie de rezervă, iar „$guideBookSyncTitle”, cum sincronizezi.';
  }

  @override
  String get notesGuideSafeShareTitle => 'Cum scoți textul afară';

  @override
  String notesGuideSafeShareBody(String shareNote) {
    return '„$shareNote” dă o notiță oricărei alte aplicații – un mesaj, un e-mail, un spațiu de stocare – ca fișier în formatul pe care îl alegi.';
  }

  @override
  String get appGuidePageMenu => 'Meniul principal';

  @override
  String get appGuidePageMenuCaption => 'Ce conține ☰ din stânga sus';

  @override
  String get appGuideMenuLead =>
      '☰ din stânga sus deschide meniul principal. El listează locuri, nu setări: fiecare rând e un loc unde mergi.';

  @override
  String get appGuideMenuAccountTitle => 'Rândul de sus';

  @override
  String appGuideMenuAccountBody(
    String drawerAccountNotSyncing,
    String sharingSettings,
  ) {
    return 'Odată conectat, rândul de sus arată cine ești și când s-au sincronizat ultima dată notițele – sau „$drawerAccountNotSyncing” cât timp sincronizarea e oprită. Atinge-l ca să deschizi „$sharingSettings”.';
  }

  @override
  String appGuideMenuCalendarTitle(String calendar) {
    return '„$calendar”';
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
    return '„$calendar” e luna; „$calendarOverview” listează ce urmează; „$reportTitle” numără ce ai făcut; „$checks” arată dacă ai respectat ce ți-ai propus; „$calendarCategories” și „$alertsTitle” gestionează culorile și alertele. Ghidul „$calendarGuideTitle”, de sub „$howToUseAnta”, le explică pe toate.';
  }

  @override
  String appGuideMenuNotesTitle(String notes) {
    return '„$notes”';
  }

  @override
  String appGuideMenuNotesBody(String counterSettings) {
    return '„$counterSettings”: contoarele tale și fixările lor. Notițele propriu-zise nu sunt în meniu: ele sunt dosarele pe care se deschide ANTA.';
  }

  @override
  String appGuideMenuAppTitle(String appGroupLabel) {
    return '„$appGroupLabel”';
  }

  @override
  String appGuideMenuAppBody(
    String settingsHubTitle,
    String howToUseAnta,
    String about,
  ) {
    return '„$settingsHubTitle” conține toate setările; „$howToUseAnta” e acest ghid; „$about” arată versiunea.';
  }

  @override
  String get appGuideMenuBackTitle => 'Înapoi';

  @override
  String get appGuideMenuBackBody =>
      'Săgeata din stânga sus sau gestul de înapoi al telefonului te întoarce de unde ai venit – până la urmă, la dosarele tale.';

  @override
  String get appGuidePageSettings => 'Setări bune de știut';

  @override
  String get appGuidePageSettingsCaption =>
      'Mod întunecat, limbă, permisiuni, unde se deschide ANTA';

  @override
  String appGuideSettingsLead(String settingsHubTitle) {
    return 'Totul e în „$settingsHubTitle”. Acestea sunt primele setări de care dai.';
  }

  @override
  String appGuideSettingsThemeTitle(String settingsRowTheme) {
    return '„$settingsRowTheme”';
  }

  @override
  String appGuideSettingsThemeBody(String themeSettingsDesc) {
    return '$themeSettingsDesc. Mărimea textului urmează setarea telefonului.';
  }

  @override
  String appGuideSettingsLanguageTitle(String languageSettings) {
    return '„$languageSettings”';
  }

  @override
  String get appGuideSettingsLanguageBody =>
      'Engleză, germană sau română, pentru toată aplicația.';

  @override
  String appGuideSettingsPermissionsTitle(String permissionsTitle) {
    return '„$permissionsTitle”';
  }

  @override
  String appGuideSettingsPermissionsBody(String settingsHubTitle) {
    return 'Ce îi permite telefonul aplicației ANTA să facă: să sune o alarmă, să arate o notificare și așa mai departe. Când lipsește ceva necesar, rândul „$settingsHubTitle” din meniul principal o spune cu roșu.';
  }

  @override
  String get appGuideSettingsStartupTitle => 'Unde se deschide ANTA';

  @override
  String appGuideSettingsStartupBody(
    String settingsRowGeneral,
    String startupSection,
    String restoreLocation,
  ) {
    return '„$settingsRowGeneral” › „$startupSection”: „$restoreLocation” alege ce redeschide ANTA după o repornire – tot, doar dosarele și notițele tale, sau nimic, ca să pornească mereu la dosarele tale.';
  }

  @override
  String get appGuideSettingsSearchTitle => 'Cum găsești o setare';

  @override
  String appGuideSettingsSearchBody(
    String settingsHubTitle,
    String autoSaveSection,
    String languageSettings,
  ) {
    return 'Căutarea din capul paginii „$settingsHubTitle” trece prin secțiunile fiecărei pagini: scrie „$autoSaveSection” sau „$languageSettings” și apare pagina care o conține.';
  }

  @override
  String get appGuidePageBackup => 'Copii de rezervă și restaurare';

  @override
  String get appGuidePageBackupCaption =>
      'Cum ții o copie a notițelor și cum o aduci înapoi';

  @override
  String get appGuideBackupLead =>
      'Notițele tale se află pe acest telefon. O copie în alt loc face dintr-un telefon pierdut o neplăcere, nu o pierdere.';

  @override
  String get appGuideBackupFolderTitle => 'Partajează un dosar';

  @override
  String appGuideBackupFolderBody(String shareFolder) {
    return '„$shareFolder” din meniul ⋮ al unui dosar îl împachetează – notițe și subdosare – într-un singur fișier și îl dă altei aplicații: trimite-ți-l pe e-mail sau pune-l într-un spațiu de stocare.';
  }

  @override
  String get appGuideBackupSelectionTitle => 'Partajează o selecție';

  @override
  String appGuideBackupSelectionBody(String shareSelected) {
    return 'Ține apăsat ca să selectezi notițe și dosare, apoi „$shareSelected” le împachetează doar pe acelea.';
  }

  @override
  String get appGuideBackupImportTitle => 'Adu o copie înapoi';

  @override
  String appGuideBackupImportBody(String importNoteOrFolder) {
    return '„$importNoteOrFolder” din meniul ⋮ al unui dosar ia un asemenea fișier – sau un singur fișier markdown – și îi pune notițele în dosarul acela.';
  }

  @override
  String get appGuideBackupDatabaseTitle => 'Toată baza de date';

  @override
  String appGuideBackupDatabaseBody(
    String settingsRowDatabases,
    String settingsHubTitle,
    String shareDatabase,
    String importDatabase,
  ) {
    return '„$settingsRowDatabases” din „$settingsHubTitle” lucrează cu tot deodată: „$shareDatabase” trimite un singur fișier cu fiecare dosar, notiță, contor și eveniment; „$importDatabase” încarcă un asemenea fișier ca bază de date nouă.';
  }

  @override
  String get appGuideBackupSwitchTitle => 'Mai mult de o bază de date';

  @override
  String get appGuideBackupSwitchBody =>
      'Poți ține mai multe baze de date – serviciu și acasă – și poți trece de la una la alta pe aceeași pagină. ANTA repornește pe cea pe care o alegi.';

  @override
  String get appGuideBackupFirstRunTitle => 'Pe un telefon nou';

  @override
  String appGuideBackupFirstRunBody(String restoreFromBackup) {
    return 'Primul ecran oferă „$restoreFromBackup”: alege o copie de rezervă și totul revine înainte să fi făcut o singură notiță.';
  }

  @override
  String get syncGuidePageSync => 'Sincronizare între telefoanele tale';

  @override
  String get syncGuidePageSyncCaption =>
      'Te conectezi o dată, aceleași notițe pe fiecare telefon';

  @override
  String get syncGuideSyncLead =>
      'Un singur cont, aceleași notițe și același calendar pe fiecare telefon pe care te conectezi. E oprită până o pornești.';

  @override
  String get syncGuideSignInTitle => 'Te conectezi o dată';

  @override
  String syncGuideSignInBody(
    String sharingSettings,
    String settingsHubTitle,
    String signInWithGoogle,
  ) {
    return '„$sharingSettings” din „$settingsHubTitle”: „$signInWithGoogle”. Notițele rămân pe telefon; conectarea singură nu trimite nimic.';
  }

  @override
  String get syncGuideOnTitle => 'O pornești pentru fiecare bază de date';

  @override
  String syncGuideOnBody(String syncThisDatabase, String syncThisDatabaseDesc) {
    return '„$syncThisDatabase” de pe aceeași pagină sincronizează baza de date pe care o folosești; fiecare bază de date are comutatorul ei. $syncThisDatabaseDesc.';
  }

  @override
  String get syncGuideStatusTitle => 'Citește rândul de stare';

  @override
  String syncGuideStatusBody(
    String syncUpToDate,
    String syncOffline,
    String syncNow,
  ) {
    return 'Pagina spune „$syncUpToDate”, „$syncOffline” sau câte schimbări așteaptă; rândul de sus al meniului principal arată când s-a sincronizat ultima dată. „$syncNow” nu așteaptă.';
  }

  @override
  String get syncGuideCadenceTitle => 'Cât de des';

  @override
  String syncGuideCadenceBody(String syncAutomatic, String syncNow) {
    return '„$syncAutomatic” e pornită la început: o schimbare pleacă în câteva minute cât timp aplicația e deschisă și când o părăsești. Oprește-o și nimic nu se mișcă până nu atingi „$syncNow”.';
  }

  @override
  String get syncGuideOtherTitle => 'Un al doilea telefon';

  @override
  String syncGuideOtherBody(String syncThisDatabase) {
    return 'Conectează-te acolo cu același cont și pornește „$syncThisDatabase”. Alege-ți baza de date din listă și ea sosește ca bază de date separată; după aceea circulă doar schimbările.';
  }

  @override
  String get syncGuidePagePair => 'Împerechează-te cu cineva';

  @override
  String get syncGuidePagePairCaption =>
      'O altă persoană, legată printr-un cod';

  @override
  String get syncGuidePairLead =>
      'Partajarea e între tine și o singură altă persoană. Prin împerechere, cele două telefoane se găsesc unul pe altul.';

  @override
  String get syncGuidePairOneTitle => 'O singură persoană';

  @override
  String syncGuidePairOneBody(String unpair) {
    return 'O pereche înseamnă două conturi. Ca să te împerechezi cu altcineva, atinge mai întâi „$unpair”.';
  }

  @override
  String get syncGuidePairCodeTitle => 'Codul';

  @override
  String syncGuidePairCodeBody(
    String pairingSection,
    String sharingSettings,
    String createCode,
    String enterCode,
  ) {
    return '„$pairingSection” din „$sharingSettings”: unul dintre voi atinge „$createCode”, celălalt îl scrie la „$enterCode”. Un cod merge o singură dată, timp de zece minute; dacă expiră, fă altul.';
  }

  @override
  String get syncGuidePairSyncTitle => 'Amândoi sincronizați';

  @override
  String syncGuidePairSyncBody(String syncThisDatabase) {
    return 'Fiecare telefon are nevoie de „$syncThisDatabase” pornit ca să poată partaja sau primi: ce partajezi circulă odată cu sincronizarea.';
  }

  @override
  String get syncGuidePairEmptyTitle => 'Împerecherea nu partajează nimic';

  @override
  String get syncGuidePairEmptyBody =>
      'O pereche nouă începe goală: celălalt îți vede numele și poza, și nimic altceva până nu partajezi ceva.';

  @override
  String get syncGuidePageOffline => 'Fără semnal, și două telefoane deodată';

  @override
  String get syncGuidePageOfflineCaption =>
      'Scrisul offline și o notiță schimbată de două ori';

  @override
  String get syncGuideOfflineLead =>
      'Nimic nu așteaptă rețeaua. Ce scrii se salvează întâi pe telefon.';

  @override
  String get syncGuideOfflineNormalTitle => 'Offline e normal';

  @override
  String syncGuideOfflineNormalBody(String syncOffline) {
    return 'Fiecare schimbare se salvează pe telefon și pleacă de îndată ce revine conexiunea. Între timp, pagina spune „$syncOffline”.';
  }

  @override
  String get syncGuideOfflineConflictTitle =>
      'Două modificări ale aceleiași notițe';

  @override
  String get syncGuideOfflineConflictBody =>
      'Dacă aceeași notiță se schimbă pe două telefoane, modificarea mai recentă rămâne în notiță, iar cealaltă e pusă lângă ea, ca o copie, așa că nu se pierde niciun text. Șterge-o pe cea de care nu ai nevoie.';

  @override
  String get syncGuideOfflineCloseTitle => 'Închiderea aplicației';

  @override
  String get syncGuideOfflineCloseBody =>
      'ANTA trimite ce așteaptă când o părăsești. Ce mai așteaptă pleacă la următoarea sincronizare.';

  @override
  String get syncGuidePageEvent => 'Partajează un singur eveniment';

  @override
  String get syncGuidePageEventCaption =>
      'Un comutator în editorul evenimentului';

  @override
  String get syncGuideEventLead => 'Un singur comutator, chiar pe eveniment.';

  @override
  String get syncGuideEventSwitchTitle => 'Unde e comutatorul';

  @override
  String syncGuideEventSwitchBody(String shareWith) {
    return 'În editorul evenimentului: „$shareWith”. Apare după ce v-ați împerecheat.';
  }

  @override
  String get syncGuideEventTheirsTitle => 'Ce poate face celălalt';

  @override
  String get syncGuideEventTheirsBody =>
      'Să-l vadă, să-l deschidă, să-l copieze și să-și adauge alerte proprii. Nu-l poate modifica niciodată.';

  @override
  String get syncGuideEventFollowTitle => 'Îți urmează modificările';

  @override
  String get syncGuideEventFollowBody =>
      'Îl muți sau îl redenumești, și ce vede celălalt urmează. Îl ștergi, și dispare de pe telefonul lui.';

  @override
  String get syncGuideEventCopyTitle => 'Copia lui e a lui';

  @override
  String syncGuideEventCopyBody(String copy) {
    return '„$copy” îi face un eveniment al lui. Modificările tale ulterioare nu ajung în acea copie, iar ea rămâne când oprești partajarea.';
  }

  @override
  String get syncGuidePageCategory => 'Partajează o categorie întreagă';

  @override
  String get syncGuidePageCategoryCaption =>
      'Fiecare eveniment din ea, și cele noi';

  @override
  String get syncGuideCategoryLead =>
      'Tot ce e în categorie, acum și mai târziu.';

  @override
  String get syncGuideCategoryWhereTitle => 'Unde e comutatorul';

  @override
  String syncGuideCategoryWhereBody(
    String shareWith,
    String calendarCategories,
    String sharingPage,
    String categories,
  ) {
    return '„$shareWith” în editorul unei categorii sau în meniul ei ⋮ din pagina „$calendarCategories”. „$sharingPage” › „$categories” bifează mai multe deodată.';
  }

  @override
  String get syncGuideCategoryAllTitle => 'Tot ce e în ea';

  @override
  String get syncGuideCategoryAllBody =>
      'Fiecare eveniment al categoriei e partajat, și fiecare pe care îl adaugi mai târziu.';

  @override
  String get syncGuideCategoryOutTitle => 'Un eveniment scos';

  @override
  String syncGuideCategoryOutBody(String through) {
    return 'Un eveniment dintr-o categorie partajată nu are comutator propriu: scrie „$through”. Mută-l în altă categorie, și comutatorul lui decide din nou.';
  }

  @override
  String get syncGuideCategoryTheirsTitle => 'La celălalt';

  @override
  String syncGuideCategoryTheirsBody(String calendarCategories) {
    return 'Apare în pagina lui „$calendarCategories”, sub numele tău. El alege dacă se vede în calendarul lui.';
  }

  @override
  String get syncGuidePageFolder => 'Partajează un folder cu notițele lui';

  @override
  String get syncGuidePageFolderCaption =>
      'Tot ce e înăuntru, doar pentru citire la celălalt';

  @override
  String get syncGuideFolderLead => 'Un folder partajează tot ce e în el.';

  @override
  String get syncGuideFolderWhereTitle => 'Unde e comutatorul';

  @override
  String syncGuideFolderWhereBody(
    String shareWith,
    String addFolder,
    String sharingPage,
    String folders,
  ) {
    return '„$shareWith” în meniul ⋮ al unui folder, sau „$addFolder” în „$sharingPage” › „$folders”.';
  }

  @override
  String get syncGuideFolderInsideTitle => 'Ce merge cu el';

  @override
  String get syncGuideFolderInsideBody =>
      'Notițele lui, folderele din el și tot ce muți înăuntru mai târziu. O notiță pe care o muți afară e din nou doar a ta.';

  @override
  String get syncGuideFolderReadOnlyTitle => 'Doar pentru citire la celălalt';

  @override
  String syncGuideFolderReadOnlyBody(String copy) {
    return 'Îi citește notițele și poate păstra una cu „$copy”. Nu poate scrie în folderul tău.';
  }

  @override
  String get syncGuideFolderNoteTitle => 'O singură notiță';

  @override
  String get syncGuideFolderNoteBody =>
      'O notiță e partajată prin folderul în care se află. Ca s-o partajezi, pune-o într-un folder partajat.';

  @override
  String get syncGuidePageLook => 'Cum arată ce e partajat';

  @override
  String get syncGuidePageLookCaption =>
      'Să deosebești ce e al lui de ce e al tău';

  @override
  String get syncGuideLookLead =>
      'Ce partajează partenerul tău stă printre ale tale. Tu alegi cum le deosebești.';

  @override
  String get syncGuideLookEventsTitle => 'Trei aspecte pentru evenimente';

  @override
  String syncGuideLookEventsBody(
    String eventLook,
    String sharingPage,
    String outlined,
    String avatar,
    String plain,
  ) {
    return '„$eventLook” din „$sharingPage”: „$outlined”, „$avatar” sau „$plain”.';
  }

  @override
  String get syncGuideLookNotesTitle => 'Și pentru notițe';

  @override
  String syncGuideLookNotesBody(String noteLook, String avatar, String plain) {
    return '„$noteLook” de pe aceeași pagină: „$avatar” sau „$plain”.';
  }

  @override
  String get syncGuideLookMarkBody =>
      'Un semn mic pe categoriile, evenimentele și folderele tale pe care partenerul le poate vedea.';

  @override
  String get syncGuideLookHideTitle => 'Ascunde ce nu-ți trebuie';

  @override
  String syncGuideLookHideBody(String sharingPage, String categories) {
    return 'În „$sharingPage”, la ce partajează el, „$categories” oprește una dintre categoriile lui: evenimentele ei ies din calendarul tău și nu sună. Doar pe acest telefon; el nu vede asta niciodată.';
  }

  @override
  String get syncGuidePageAlerts => 'Alerte pentru ce e partajat';

  @override
  String get syncGuidePageAlertsCaption => 'Ce sună pe telefonul tău';

  @override
  String get syncGuideAlertsLead =>
      'Alertele lui nu sună niciodată pe telefonul tău. Ale tale sună când spui tu.';

  @override
  String get syncGuideAlertsChoicesTitle => 'Trei variante';

  @override
  String syncGuideAlertsChoicesBody(
    String shareAlerts,
    String sharingPage,
    String off,
    String own,
    String category,
  ) {
    return '„$shareAlerts” din „$sharingPage”: „$off” le oprește pe toate, „$own” sună doar alertele pe care le adaugi, „$category” lasă evenimentele partajate să urmeze și alertele categoriilor tale.';
  }

  @override
  String get syncGuideAlertsOwnTitle => 'Adaugă-ți propriile alerte';

  @override
  String get syncGuideAlertsOwnBody =>
      'Deschide un eveniment partajat și adaugă o alertă din foaia lui. E doar a ta: pe telefonul lui nu sună niciodată.';

  @override
  String get syncGuideAlertsFollowTitle => 'Îi urmează modificările';

  @override
  String get syncGuideAlertsFollowFreshBody =>
      'Alerta ta urmează modificările pe care partenerul le face evenimentului, chiar și când ANTA este închisă.';

  @override
  String get syncGuideAlertsFollowLastReceivedBody =>
      'Alerta ta urmează ce a primit ultima dată acest telefon.';

  @override
  String get syncGuideAlertsFromTitle => 'De la cine e';

  @override
  String get syncGuideAlertsFromBody =>
      'Alerta îl numește pe partenerul tău. O poți amâna, dar nu o poți sări.';

  @override
  String get syncGuidePageStop => 'Oprește partajarea';

  @override
  String get syncGuidePageStopCaption => 'Un lucru, totul sau perechea';

  @override
  String get syncGuideStopLead =>
      'Fiecare cale de ieșire, de la un lucru până la tot.';

  @override
  String get syncGuideStopOneTitle => 'Un singur lucru';

  @override
  String get syncGuideStopOneBody => 'Oprește-l acolo unde l-ai pornit.';

  @override
  String get syncGuideStopAllTitle => 'Totul';

  @override
  String syncGuideStopAllBody(String stopAll, String sharingPage) {
    return '„$stopAll” din „$sharingPage” retrage tot și vă lasă împerecheați.';
  }

  @override
  String syncGuideStopUnpairBody(String sharingPage) {
    return 'Din „$sharingPage”, oprește partajarea în ambele sensuri: fiecare telefon renunță la ce a partajat celălalt. Lucrurile tale rămân ale tale.';
  }

  @override
  String get syncGuideStopWhenTitle => 'Când are efect';

  @override
  String get syncGuideStopWhenBody =>
      'Telefonul tău trimite schimbarea la următoarea sincronizare, iar ea dispare de pe telefonul partenerului la următoarea lui. Offline, schimbarea așteaptă ca oricare alta.';

  @override
  String get syncGuideStopSyncTitle => 'Oprește sincronizarea sau pleacă';

  @override
  String syncGuideStopSyncBody(
    String syncStop,
    String deleteCloud,
    String deleteAccount,
    String sharingSettings,
  ) {
    return '„$syncStop” păstrează lucrurile tale pe acest telefon; ce partajează partenerul pleacă de pe el. Partenerul păstrează ce partajezi așa cum e acum, deci oprește mai întâi partajarea. „$deleteCloud” și „$deleteAccount” din „$sharingSettings” spun ce elimină.';
  }

  @override
  String get syncGuidePagePrivate => 'Ce rămâne privat';

  @override
  String get syncGuidePagePrivateCaption =>
      'Ce nu se partajează niciodată și unde e păstrat';

  @override
  String get syncGuidePrivateLead =>
      'Se partajează doar ce pornești tu. Restul nu părăsește niciodată contul tău.';

  @override
  String get syncGuidePrivateNeverTitle => 'Niciodată partajate';

  @override
  String get syncGuidePrivateNeverBody =>
      'Contoarele, alertele, marcajele de prezență, șabloanele și setările tale, și orice categorie, eveniment sau folder pe care nu l-ai pornit.';

  @override
  String get syncGuidePrivateReadOnlyTitle => 'Nu poate modifica nimic';

  @override
  String get syncGuidePrivateReadOnlyBody =>
      'Partajarea e doar pentru citire în ambele sensuri, așa că o listă nu poate fi bifată de amândoi.';

  @override
  String get syncGuidePrivateBackupsTitle =>
      'Nu intră în copiile tale de rezervă';

  @override
  String get syncGuidePrivateBackupsBody =>
      'Copiile de rezervă și exporturile calendarului lasă deoparte ce partajează partenerul tău, iar un export de notițe care include ceva de-al lui e refuzat. Rapoartele, obiectivele și prezența numără doar evenimentele tale.';

  @override
  String syncGuidePrivateDataBody(String dataNotice, String sharingSettings) {
    return 'O bază de date pe care o sincronizezi are o copie în cloudul Google. Acolo este criptată, dar nu de la un capăt la altul: cei care administrează serviciul cloud al ANTA o pot citi. „$dataNotice” din „$sharingSettings” spune unde este păstrată și cum o elimini.';
  }

  @override
  String get syncGuideDemoPartner => 'Sam';

  @override
  String get syncGuideDemoYou => 'tine';

  @override
  String get syncGuidePhoneYours => 'Telefonul tău';

  @override
  String syncGuidePhoneTheirs(String name) {
    return 'Telefonul lui $name';
  }

  @override
  String get syncGuidePhoneThis => 'Acest telefon';

  @override
  String get syncGuidePhoneOther => 'Celălalt telefon al tău';

  @override
  String syncGuidePhoneChanged(String phone) {
    return '$phone, modificat';
  }

  @override
  String syncGuidePhoneSyncing(String phone) {
    return '$phone, se sincronizează';
  }

  @override
  String syncGuidePhoneBar(String phone, String area) {
    return '$phone · $area';
  }

  @override
  String get syncGuideEmptyFromYou => 'Nimic de la tine încă';

  @override
  String get syncGuideTryEvent => 'Încearcă: partajează un eveniment';

  @override
  String syncGuideCoachEventShare(String shareWith) {
    return 'Pornește „$shareWith”.';
  }

  @override
  String syncGuideCoachEventLook(String name) {
    return 'Deschide telefonul lui $name.';
  }

  @override
  String get syncGuideCoachEventOpen =>
      'Imaginea conturată înseamnă că e de la tine. Atinge evenimentul acolo.';

  @override
  String syncGuideCoachEventUnshare(String shareWith) {
    return 'Revino la telefonul tău și oprește „$shareWith”.';
  }

  @override
  String syncGuideReportEventCopy(String name) {
    return 'Copia e evenimentul lui $name. Al tău rămâne al tău.';
  }

  @override
  String syncGuideSharedEventCaption(String name) {
    return '$name nu îl poate modifica. Doar tu.';
  }

  @override
  String get syncGuideTryCategory => 'Încearcă: partajează o categorie';

  @override
  String syncGuideCoachCategoryShare(String category, String shareWith) {
    return 'Deschide ⋮ la $category și alege „$shareWith”.';
  }

  @override
  String syncGuideCoachCategoryAdd(String add) {
    return 'Imaginea conturată înseamnă că e de la tine. Revino la telefonul tău și atinge „$add”.';
  }

  @override
  String syncGuideCoachCategoryFollow(String name) {
    return 'Deschide din nou telefonul lui $name.';
  }

  @override
  String syncGuideAddEventTo(String category) {
    return 'Adaugă un eveniment în $category';
  }

  @override
  String get syncGuideTryFolder => 'Încearcă: partajează un folder';

  @override
  String syncGuideCoachFolderShare(String folder, String shareWith) {
    return 'Deschide ⋮ la $folder și alege „$shareWith”.';
  }

  @override
  String syncGuideCoachFolderOpen(String folder) {
    return 'Atinge $folder acolo.';
  }

  @override
  String syncGuideCoachFolderCopy(String copy) {
    return 'Atinge o notiță acolo și alege „$copy”.';
  }

  @override
  String get syncGuideDemoFolderTrips => 'Călătorii';

  @override
  String get syncGuideDemoFolderRecipes => 'Rețete';

  @override
  String get syncGuideDemoFolderIdeas => 'Idei';

  @override
  String get syncGuideDemoNoteLisbon => 'Lisabona în mai';

  @override
  String get syncGuideDemoNotePacking => 'Listă de bagaje';

  @override
  String get syncGuideDemoNotePancakes => 'Clătite';

  @override
  String syncGuideSharedNoteCaption(String name) {
    return '$name nu o poate modifica. Doar tu.';
  }

  @override
  String syncGuideReportFolderCopy(String name, String folder) {
    return 'Copia e în folderul „$folder” al lui $name. A ta rămâne neschimbată.';
  }

  @override
  String get syncGuideTryStop => 'Încearcă: retrage partajarea';

  @override
  String syncGuideCoachStopOne(String event) {
    return 'Atinge ✕ la $event.';
  }

  @override
  String syncGuideCoachStopAll(String stopAll) {
    return 'Revino la telefonul tău și atinge „$stopAll”.';
  }

  @override
  String syncGuideCoachStopUnpair(String unpair) {
    return 'Acum atinge „$unpair”.';
  }

  @override
  String syncGuideReportStopUnpair(String name) {
    return 'Nu mai sunteți împerecheați. Ce a partajat $name a dispărut și de pe telefonul tău; lucrurile tale rămân ale tale.';
  }

  @override
  String get syncGuideTryStopNotShared => 'Nu se mai partajează';

  @override
  String get syncGuideTryStopFromYou =>
      'O imagine conturată arată un eveniment de la tine.';

  @override
  String syncGuideTryStopCategoryPicker(String categories) {
    return 'În aplicație, debifezi categoria la „$categories”.';
  }

  @override
  String syncGuideCoachChooseNext(String choice) {
    return 'Acum alege „$choice”.';
  }

  @override
  String get syncGuideTryLook => 'Încearcă: alege aspectul';

  @override
  String syncGuideCoachLookAvatar(String setting, String look) {
    return 'Setează „$setting” pe „$look”.';
  }

  @override
  String syncGuideCoachLookMark(String mark) {
    return 'Pornește „$mark”.';
  }

  @override
  String get syncGuideTryAlerts => 'Încearcă: alege ce sună';

  @override
  String syncGuideCoachAlertsOff(String alerts, String off) {
    return 'Atinge „$alerts” și alege „$off”.';
  }

  @override
  String get syncGuideDemoCategoryTravel => 'Călătorii';

  @override
  String get syncGuideRingsNothing => 'Nu sună nimic.';

  @override
  String get syncGuideRingsOwn => 'Sună alerta ta.';

  @override
  String syncGuideRingsBoth(String category) {
    return 'Sună alerta ta și alarma categoriei $category.';
  }

  @override
  String syncGuideTryAlertsFlightCaption(
    String from,
    String own,
    String category,
    String alarm,
  ) {
    return '$from · Alerta ta: $own · Alarma categoriei $category: $alarm';
  }

  @override
  String get syncGuideEmptyNotes => 'Încă nicio notiță';

  @override
  String get syncGuideTrySync => 'Încearcă: vezi cum se sincronizează';

  @override
  String syncGuideCoachSyncOn(String sync) {
    return 'Atinge „$sync”.';
  }

  @override
  String syncGuideCoachSyncWrite(String newNote) {
    return 'Adaugă o notiță cu „$newNote”.';
  }

  @override
  String get syncGuideCoachSyncLook => 'Deschide celălalt telefon al tău.';

  @override
  String get syncGuideCoachSyncEdit =>
      'Bifează acolo primul rând, apoi revino.';

  @override
  String get syncGuideReportSyncNow =>
      'Nimic de trimis: ambele telefoane sunt deja la fel.';

  @override
  String get syncGuideDemoNoteGroceries => 'Cumpărături';

  @override
  String get syncGuideDemoTaskMilk => 'Lapte';

  @override
  String syncGuideCoachSyncWriteStatus(String upToDate, String newNote) {
    return 'Când starea arată „$upToDate”, atinge „$newNote”.';
  }

  @override
  String get syncGuideTryOffline => 'Încearcă: scrie fără semnal';

  @override
  String get syncGuideAirplaneMode => 'Mod avion';

  @override
  String get syncGuideCoachOfflineOff =>
      'Activează modul avion: atinge avionul din bară.';

  @override
  String get syncGuideCoachOfflineOn =>
      'Revino și atinge avionul ca să oprești modul avion.';

  @override
  String get syncGuideTryConflict =>
      'Încearcă: aceeași notiță pe ambele telefoane';

  @override
  String get syncGuideAddLine => 'Adaugă un rând';

  @override
  String get syncGuideCoachConflictHere => 'Adaugă un rând pe acest telefon.';

  @override
  String get syncGuideCoachConflictThere =>
      'Deschide celălalt telefon și adaugă acolo un rând.';

  @override
  String get syncGuideCoachConflictOnline =>
      'Oprește modul avion: atinge avionul pe ambele telefoane.';

  @override
  String get syncGuideReportConflict =>
      'Nu s-a pierdut niciun text: rândul mai nou, de pe celălalt telefon, e în notiță, cel de pe acest telefon în copia de lângă ea. Șterge-o pe cea de care nu ai nevoie.';

  @override
  String get syncGuideDemoLinePassport => 'Pașaport';

  @override
  String get syncGuideDemoLineSunscreen => 'Cremă de soare';

  @override
  String get syncGuideDemoLineUmbrella => 'Umbrelă';

  @override
  String get syncGuideReportConflictHere =>
      'Nu s-a pierdut niciun text: rândul mai nou, de pe acest telefon, e în notiță, cel de pe celălalt telefon în copia de lângă ea. Șterge-o pe cea de care nu ai nevoie.';

  @override
  String get syncGuideTryPair => 'Încearcă: un cod, introdus o dată';

  @override
  String syncGuideReportPairSharing(String page) {
    return 'În aplicație, asta deschide „$page”.';
  }

  @override
  String syncGuideCoachPairInvite(String create) {
    return 'Atinge „$create”.';
  }

  @override
  String syncGuideCoachPairRedeem(String connect) {
    return 'Introdu codul acolo și atinge „$connect”.';
  }

  @override
  String get syncGuideCoachPairBack => 'Revino la telefonul tău.';

  @override
  String get syncGuidePairFill => 'Completează codul';

  @override
  String syncGuideReportPairCopy(String name) {
    return 'Pe telefonul tău, asta copiază codul ca să i-l poți trimite lui $name.';
  }

  @override
  String get syncGuideHowPairingWorks => 'Cum funcționează împerecherea';

  @override
  String get syncGuideSetupTitle => 'Ce ai configurat';

  @override
  String syncGuideSetupAccountDone(String name) {
    return 'Conectat ca $name';
  }

  @override
  String get syncGuideSetupAccountDoneUnnamed => 'Conectat';

  @override
  String get syncGuideSetupAccountTodo => 'Conectează-te';

  @override
  String get syncGuideSetupAccountFirst => 'Conectează-te mai întâi';

  @override
  String get syncGuideSetupSyncDone => 'Baza de date se sincronizează';

  @override
  String syncGuideSetupSyncTodo(String label) {
    return 'Pornește „$label”';
  }

  @override
  String get syncGuideSetupSyncFirst => 'Pornește mai întâi sincronizarea';

  @override
  String syncGuideSetupPairDone(String name) {
    return 'Împerecheat cu $name';
  }

  @override
  String get syncGuideSetupPairTodo => 'Împerechează-te cu cineva';

  @override
  String get syncGuideSetupPairFirst => 'Împerechează-te mai întâi';

  @override
  String syncGuideSetupShareDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Partajezi $count de lucruri',
      few: 'Partajezi $count lucruri',
      one: 'Partajezi un lucru',
    );
    return '$_temp0';
  }

  @override
  String get syncGuideSetupShareTodo => 'Partajează ceva';

  @override
  String get syncGuideSetupOpensSharing => 'Deschide Partajare';

  @override
  String get syncGuideHowSyncWorks =>
      'Cum funcționează sincronizarea și partajarea';

  @override
  String get syncGuideSetupSyncPausedFirst => 'Sincronizarea e în pauză';

  @override
  String get moneyNoTarget => 'fără țintă';

  @override
  String get notesGuideSeedMarkdown =>
      'Zi de picioare\nGenuflexiuni 5×5\nÎmpins la bancă 3×8\nM-am simțit puternic azi';

  @override
  String get notesGuideSeedLists =>
      '- Picioare\n- Genuflexiuni\n- Fandări\n- Spate';

  @override
  String get notesGuideSeedOwn =>
      'Îndreptări 140 kg\nSăptămâna viitoare: genuflexiuni\nAceeași încălzire ca data trecută';

  @override
  String get notesGuideSeedMoney => '\$= 500 buget\n\$- 40 sală\n';

  @override
  String notesGuideCoachMarkdownHeading(String headers) {
    return 'Atinge „Zi de picioare”, apoi „$headers” din bară și alege un nivel: un # în față îl face titlu.';
  }

  @override
  String notesGuideCoachMarkdownBold(String bold) {
    return 'Atinge „$bold” și scrie un cuvânt: două steluțe de fiecare parte îl îngroașă.';
  }

  @override
  String notesGuideCoachMarkdownList(String bulletList) {
    return 'Atinge alt rând, apoi „$bulletList”: o liniuță și un spațiu în față îl fac punct de listă.';
  }

  @override
  String notesGuideCoachMarkdownTask(String checkbox) {
    return 'Atinge încă un rând, apoi „$checkbox” – și atinge căsuța ca să o bifezi.';
  }

  @override
  String get notesGuideCoachListsEnter =>
      'Atinge după „Spate” și apasă Enter: următorul punct e gata.';

  @override
  String notesGuideCoachListsNest(String indentLine) {
    return 'Atinge „Genuflexiuni”, apoi glisează spre dreapta sau atinge „$indentLine” din bară: intră sub Picioare.';
  }

  @override
  String notesGuideCoachListsOutdent(String outdentLine) {
    return 'Glisează spre stânga sau atinge „$outdentLine”: iese înapoi.';
  }

  @override
  String get notesGuideCoachListsEnd =>
      'Apasă Enter pe un punct gol: lista se încheie cu un rând simplu.';

  @override
  String get notesGuideCoachOwnTag =>
      'Adaugă #pr la capătul primului rând: un cuvânt după # e un tag.';

  @override
  String notesGuideCoachOwnGhost(String shortcutGhostText) {
    return 'Atinge după „genuflexiuni”, apoi „$shortcutGhostText” din bară: un loc gol de completat mai târziu.';
  }

  @override
  String notesGuideCoachOwnColour(String shortcutColorText) {
    return 'Atinge alt rând, apoi „$shortcutColorText”, și scrie „greu”: cuvântul devine roșu.';
  }

  @override
  String get notesGuideCoachOwnWiki =>
      'Pe un rând separat scrie [[Zi de picioare]]: parantezele drepte duble leagă notița cu acel nume.';

  @override
  String notesGuideCoachMoneySpend(String shortcutMoneySubtract) {
    return 'Atinge rândul gol, apoi „$shortcutMoneySubtract”, și scrie 25 pantofi: încă o cheltuială.';
  }

  @override
  String notesGuideCoachMoneyAdd(String shortcutMoneyAdd) {
    return 'Apasă Enter, apoi „$shortcutMoneyAdd”, și scrie 25 rambursare: bani care intră.';
  }

  @override
  String notesGuideCoachMoneyTotal(String shortcutMoneyTotal) {
    return 'Apasă Enter și atinge „$shortcutMoneyTotal”: cât a rămas, ca un jeton.';
  }

  @override
  String get notesGuideReportTag =>
      'Într-o notiță, atingerea unui tag arată fiecare notiță care îl poartă.';

  @override
  String get notesGuideReportWiki =>
      'Într-o notiță, atingerea linkului deschide notița aceea.';

  @override
  String get notesGuideReportLink =>
      'Într-o notiță, atingerea unui link web îl deschide în browser.';

  @override
  String get notesGuideReportMoney =>
      'Într-o notiță, atingerea unui total arată fiecare rând care a intrat în el.';

  @override
  String notesGuideReportEmptyButton(String markdownStart) {
    return 'Butonul tău nu are încă nimic de scris: completează întâi „$markdownStart”.';
  }

  @override
  String get notesGuidePageShortcuts => 'Scurtăturile tale';

  @override
  String get notesGuidePageShortcutsCaption =>
      'Butoane care scriu rândurile tale: un set, o dată, un contor';

  @override
  String get notesGuideShortcutsLead =>
      'O scurtătură e un buton din bară care scrie în locul tău. ANTA vine cu câteva; cele pe care le faci tu transformă rândurile pe care le repeți într-o singură atingere.';

  @override
  String get notesGuideSeedShortcuts => 'Zi de picioare\n';

  @override
  String get notesGuideShortcutSetLabel => 'Set';

  @override
  String notesGuideShortcutSetText(String count, String open, String close) {
    return '- [ ] Setul $count: $open${open}greutate$close$close kg × $open${open}repetări$close$close';
  }

  @override
  String get notesGuideShortcutTodayLabel => 'Azi';

  @override
  String get notesGuideShortcutMineLabel => 'Butonul tău';

  @override
  String notesGuideCoachShortcutsLine(String set) {
    return 'Atinge rândul gol, apoi „$set” din bară: o atingere scrie un rând întreg, cu tot cu locuri goale.';
  }

  @override
  String notesGuideCoachShortcutsCount(String set) {
    return 'Atinge din nou „$set”: numărul crește singur.';
  }

  @override
  String notesGuideCoachShortcutsDate(String today) {
    return 'Atinge „$today”: data de azi, scrisă ca titlu.';
  }

  @override
  String notesGuideCoachShortcutsWrite(String markdownStart) {
    return 'Acum al tău: în „$markdownStart”, deasupra notiței, scrie un rând pe care îl scrii des.';
  }

  @override
  String notesGuideCoachShortcutsPress(String mine) {
    return 'Atinge steaua din bară, „$mine”: îți scrie rândul, de fiecare dată.';
  }

  @override
  String get notesGuideShortcutsMakeTitle => 'Fă una';

  @override
  String notesGuideShortcutsMakeBody(
    String settingsRowEditor,
    String newShortcut,
    String save,
  ) {
    return 'În Setări, deschide „$settingsRowEditor” și atinge + în josul paginii: se deschide „$newShortcut”. Alege o pictogramă, dă-i butonului un nume, spune ce scrie și atinge „$save”. Ajunge la capătul barei.';
  }

  @override
  String get notesGuideShortcutsTextTitle => 'Ce scrie';

  @override
  String notesGuideShortcutsTextBody(String markdownStart, String markdownEnd) {
    return '„$markdownStart” se scrie înaintea cursorului sau a textului pe care l-ai selectat; „$markdownEnd”, după. Pentru un rând întreg – un set, o masă, un titlu – pune totul în „$markdownStart” și lasă „$markdownEnd” gol.';
  }

  @override
  String get notesGuideShortcutsKindsTitle => 'Trei feluri';

  @override
  String notesGuideShortcutsKindsBody(
    String insertType,
    String wrapSelectedText,
    String insertCurrentDate,
    String insertCounter,
    String beforeDate,
    String afterDate,
  ) {
    return '„$insertType” hotărăște ce stă între cele două: „$wrapSelectedText” păstrează acolo selecția ta, „$insertCurrentDate” scrie data în formatul ales – cele două câmpuri se numesc atunci „$beforeDate” și „$afterDate” – iar „$insertCounter”, următoarea valoare a unui contor.';
  }

  @override
  String get notesGuideShortcutsPreviewTitle => 'Vezi înainte să salvezi';

  @override
  String notesGuideShortcutsPreviewBody(String preview) {
    return '„$preview”, în josul acelei pagini, arată ce va scrie butonul, desenat așa cum îl desenează o notiță.';
  }

  @override
  String get notesGuideShortcutsBlanksTitle => 'Lasă locuri goale';

  @override
  String notesGuideShortcutsBlanksBody(String open, String close) {
    return 'Acoladele duble lasă un loc gol în rând: Genuflexiuni $open${open}greutate$close$close kg scrie un „greutate” estompat, de atins și de scris peste el. Un singur buton, de fiecare dată alt număr.';
  }

  @override
  String get notesGuideShortcutsRepeatTitle => 'Mai multe deodată';

  @override
  String notesGuideShortcutsRepeatBody(
    String advancedOptions,
    String repeatSettings,
    String incrementDateOnRepeat,
  ) {
    return 'Pornește „$advancedOptions”: „$repeatSettings” scrie textul de mai multe ori dintr-o atingere – trei seturi, șapte zile. Cu „$incrementDateOnRepeat”, data avansează cu fiecare copie, așa că o atingere scrie toată săptămâna.';
  }

  @override
  String get notesGuideShortcutsDateTitle => 'Mâine, săptămâna viitoare';

  @override
  String notesGuideShortcutsDateBody(
    String dateOffset,
    String advancedOptions,
  ) {
    return '„$dateOffset”, sub „$advancedOptions”, mută data pe care o scrie un buton: o zi pentru planul de mâine, șapte pentru cel de săptămâna viitoare.';
  }

  @override
  String get notesGuideShortcutsCountersTitle => 'Numără în timp ce scrie';

  @override
  String notesGuideShortcutsCountersBody(
    String counterBindingsTitle,
    String advancedOptions,
    String open,
    String close,
  ) {
    return '„$counterBindingsTitle”, tot sub „$advancedOptions”, leagă până la două contoare de buton. Unde textul spune ${open}c1$close sau ${open}c2$close, se scrie următoarea valoare a contorului – Setul 1, Setul 2, Setul 3 –, un pas la fiecare atingere.';
  }

  @override
  String get notesGuideShortcutsTidyTitle => 'Ține bara scurtă';

  @override
  String notesGuideShortcutsTidyBody(String setCategory) {
    return 'În lista de scurtături, ochiul ascunde un buton fără să-l șteargă, iar o apăsare lungă îl trage în alt loc. ⋮ › „$setCategory” grupează butoanele, iar jetoanele de deasupra listei o filtrează apoi după grup. Tot din ⋮ editezi sau ștergi un buton făcut de tine; cele incluse pot fi doar ascunse.';
  }

  @override
  String get notesGuideShortcutsBarsTitle => 'Fiecare bară cu ale ei';

  @override
  String notesGuideShortcutsBarsBody(String manageBarProfiles) {
    return 'O scurtătură ține de bara în care ai făcut-o. Dacă ai mai multe bare în „$manageBarProfiles”, alege întâi bara, apoi adaugă butonul.';
  }

  @override
  String get notesGuideRecipeShown => 'O atingere scrie';

  @override
  String notesGuideExRecipeSetSource(String open, String close) {
    return '- [ ] $open${open}greutate$close$close kg × $open${open}repetări$close$close';
  }

  @override
  String get notesGuideExRecipeSetCaption =>
      'Un set de bifat, cu două locuri goale de completat.';

  @override
  String notesGuideExRecipeLabelSource(String open, String close) {
    return '**Încălzire:** $open${open}minute$close$close min pe bicicletă';
  }

  @override
  String get notesGuideExRecipeLabelCaption =>
      'Un rând care începe mereu la fel: începutul îngroșat, numărul lăsat gol.';

  @override
  String get notesGuideMarkdownCodeTitle => 'Cod și linii';

  @override
  String notesGuideMarkdownCodeBody(
    String inlineCode,
    String codeBlock,
    String shortcutHorizontalRule,
  ) {
    return 'Un apostrof invers (`) de fiecare parte păstrează un cuvânt exact cum e scris, într-un font cu lățime fixă; trei apostrofuri inverse pe un rând separat încep un bloc care rămâne cum e scris până când alte trei îl încheie. Trei liniuțe pe un rând separat trag o linie de-a latul notiței. Bara are pentru ele „$inlineCode”, „$codeBlock” și „$shortcutHorizontalRule”.';
  }

  @override
  String get notesGuideMoneyBackTitle => 'Privind înapoi';

  @override
  String notesGuideMoneyBackBody(
    String shortcutMoneyDiff,
    String shortcutMoneySpan,
  ) {
    return '\$^ 3 arată cu cât au schimbat soldul ultimele trei intrări; \$~ 2, schimbarea de-a lungul ultimelor două rânduri \$=. Amândouă arată doar un număr – soldul rămâne cum e. În bară se numesc „$shortcutMoneyDiff” și „$shortcutMoneySpan”.';
  }

  @override
  String get dataNoticeSection => 'Confidențialitate';

  @override
  String get dataNoticeTitle => 'Unde sunt stocate datele tale';

  @override
  String get dataNoticeDesc =>
      'Pe acest dispozitiv și, pentru o bază de date sincronizată, în cloudul Google';

  @override
  String get dataNoticeKeywords =>
      'confidențialitate, intimitate, date, locație, server, stocare, regiune, țară, criptare, criptat, google, gdpr';

  @override
  String get dataNoticeLocal =>
      'Notițele, evenimentele și contoarele tale sunt stocate pe acest dispozitiv. Îl părăsesc doar când pornești sincronizarea pentru o bază de date.';

  @override
  String get dataNoticeCloudUs =>
      'O bază de date sincronizată are o copie în cloudul Google, pe servere din Statele Unite.';

  @override
  String get dataNoticeCloudEu =>
      'O bază de date sincronizată are o copie în cloudul Google, pe servere din Uniunea Europeană.';

  @override
  String get dataNoticeReadable =>
      'Copia este criptată pe drum și acolo unde este stocată, dar nu de la un capăt la altul: cei care administrează serviciul cloud al ANTA o pot citi.';

  @override
  String get dataNoticeAccount =>
      'La conectare, numele tău Google, adresa de e-mail și fotografia de profil sunt păstrate împreună cu contul. Serviciul de conectare Google le stochează în Statele Unite.';

  @override
  String get dataNoticePartner =>
      'După împerechere, partenerul tău îți vede numele și fotografia de profil — și nimic altceva, dacă nu partajezi cu el.';

  @override
  String get dataNoticeShared =>
      'Ce partajezi cu partenerul tău — categorii, evenimente și foldere cu notițele lor — poate fi citit de contul lui din copia ta din cloud, iar telefonul lui păstrează o copie doar pentru citire. Copia aceea dispare de pe telefonul lui la următoarea sincronizare după ce oprești partajarea.';

  @override
  String dataNoticeRemove(String deleteCopy, String deleteAccount) {
    return '„$deleteCopy” elimină din cloud copia unei baze de date; „$deleteAccount” elimină tot ce păstrează contul tău acolo. Niciuna nu șterge nimic de pe acest dispozitiv.';
  }

  @override
  String get sharePartnerFallback => 'partenerul tău';

  @override
  String shareWithPartner(String name) {
    return 'Partajează cu $name';
  }

  @override
  String sharedWithPartner(String name) {
    return 'Partajat cu $name';
  }

  @override
  String shareFromPartner(String name) {
    return 'De la $name';
  }

  @override
  String sharingWithTitle(String name) {
    return 'Partajare cu $name';
  }

  @override
  String get shareYouShare => 'Tu partajezi';

  @override
  String sharePartnerShares(String name) {
    return '$name partajează cu tine';
  }

  @override
  String get shareRowCategories => 'Categorii';

  @override
  String get shareRowEvents => 'Evenimente individuale';

  @override
  String get shareRowFolders => 'Foldere';

  @override
  String get shareFoldersEmpty => 'Niciun folder nu e partajat încă.';

  @override
  String get shareAddFolder => 'Partajează un folder';

  @override
  String shareFolderNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de notițe',
      few: '$count notițe',
      one: 'o notiță',
    );
    return '$_temp0';
  }

  @override
  String shareNowThrough(String inner, String outer) {
    return '$inner e acum partajat prin $outer';
  }

  @override
  String shareFolderAlready(String folder) {
    return '$folder e deja partajat';
  }

  @override
  String pickShareAlready(String folder) {
    return 'Deja partajat: $folder';
  }

  @override
  String shareStoppedWithInner(String folder, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Nu se mai partajează: $folder și $count de foldere din el',
      few: 'Nu se mai partajează: $folder și $count foldere din el',
      one: 'Nu se mai partajează: $folder și un folder din el',
    );
    return '$_temp0';
  }

  @override
  String shareSummaryFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de foldere',
      few: '$count foldere',
      one: 'un folder',
    );
    return '$_temp0';
  }

  @override
  String get shareNoteLook => 'Notițe partajate cu tine';

  @override
  String get shareNone => 'Nimic';

  @override
  String shareYouShareCaption(String name) {
    return '$name le vede și nu le poate modifica.';
  }

  @override
  String get shareChangeFailed =>
      'Partajarea nu a putut fi modificată — încearcă din nou';

  @override
  String get shareLoadFailed => 'Partajarea nu a putut fi încărcată';

  @override
  String get shareOpensSyncHint => 'Deschide Sincronizare și partajare';

  @override
  String sharePartnerSharesCaption(String name) {
    return 'Doar pentru citire. Dispar când $name oprește partajarea.';
  }

  @override
  String get shareSending => 'Se trimite…';

  @override
  String get shareWaitingToSend => 'Așteaptă trimiterea';

  @override
  String shareUpdated(String when) {
    return 'Actualizat $when';
  }

  @override
  String get shareNeedsSync => 'Pornește sincronizarea ca să partajezi';

  @override
  String get shareNeedsSyncReceive => 'Pornește sincronizarea ca să primești';

  @override
  String get shareCheckFailed => 'Verificare eșuată';

  @override
  String get shareMaybeStale => 'Poate să nu fie la zi';

  @override
  String shareUpdateApp(String name) {
    return 'Actualizează ANTA ca să vezi tot ce partajează $name';
  }

  @override
  String shareNotShown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de elemente nu au putut fi afișate',
      few: '$count elemente nu au putut fi afișate',
      one: 'Un element nu a putut fi afișat',
    );
    return '$_temp0';
  }

  @override
  String get shareEventOff => 'Doar tu vezi acest eveniment';

  @override
  String shareEventOn(String name) {
    return '$name îl vede, doar pentru citire';
  }

  @override
  String shareThroughCategory(String category) {
    return 'Activ pentru tot ce e în $category';
  }

  @override
  String shareStaysThroughCategory(String title, String category) {
    return '$title rămâne partajat prin $category';
  }

  @override
  String get shareCategoryOff => 'Doar tu vezi aceste evenimente';

  @override
  String shareCategoryOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Toate cele $count de evenimente și cele noi',
      few: 'Toate cele $count evenimente și cele noi',
      one: 'Evenimentul din ea și cele noi',
    );
    return '$_temp0';
  }

  @override
  String get shareCategoryNewOnly => 'Evenimentele noi sunt partajate';

  @override
  String get shareCategoriesTitle => 'Partajează categorii';

  @override
  String shareCategoriesCaption(String name) {
    return '$name vede fiecare eveniment dintr-o categorie bifată, și pe cele noi. Doar tu le poți modifica.';
  }

  @override
  String shareTheirCategoriesTitle(String name) {
    return 'Categorii de la $name';
  }

  @override
  String shareTheirCategoriesCaption(String name) {
    return 'Cele oprite nu apar în calendarul tău; $name nu vede niciodată ce ascunzi.';
  }

  @override
  String get shareShowOnCalendar => 'Arată în calendarul meu';

  @override
  String shareShowCategoryOnCalendar(String category) {
    return 'Arată $category în calendarul meu';
  }

  @override
  String get shareHiddenCategoryAlertsCaption =>
      'Ascunsă din calendarul tău, deci acestea nu sună niciodată';

  @override
  String shareJoinsYours(String category) {
    return 'intră în categoria ta $category';
  }

  @override
  String shareStarted(String what, String name) {
    return 'Partajezi $what cu $name';
  }

  @override
  String shareStopped(String what) {
    return 'Nu se mai partajează: $what';
  }

  @override
  String shareStoppedSomeStay(String what, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Nu se mai partajează: $what. $count de evenimente rămân partajate separat.',
      few:
          'Nu se mai partajează: $what. $count evenimente rămân partajate separat.',
      one: 'Nu se mai partajează: $what. Un eveniment rămâne partajat separat.',
    );
    return '$_temp0';
  }

  @override
  String shareDeleteImpactStops(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name nu mai vede cele $count de evenimente din ea',
      few: '$name nu mai vede cele $count evenimente din ea',
      one: '$name nu mai vede evenimentul din ea',
    );
    return '$_temp0';
  }

  @override
  String shareDeleteImpactStays(String category) {
    return 'Rămân partajate prin $category';
  }

  @override
  String shareDeleteImpactStarts(String name, int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name va vedea cele $count de evenimente din ea prin $category',
      few: '$name va vedea cele $count evenimente din ea prin $category',
      one: '$name va vedea evenimentul din ea prin $category',
    );
    return '$_temp0';
  }

  @override
  String get shareStopAll => 'Oprește toată partajarea';

  @override
  String get shareStopAllDesc => 'Rămâneți împerecheați';

  @override
  String shareStopAllConfirmTitle(String name) {
    return 'Oprești toată partajarea cu $name?';
  }

  @override
  String shareStopAllConfirm(String name) {
    return 'Categoriile, evenimentele și folderele tale dispar de pe celălalt telefon. Ce partajează $name cu tine rămâne.';
  }

  @override
  String get shareUnpairDesc => 'Oprește partajarea în ambele sensuri';

  @override
  String get pairingRepairHint =>
      'Dacă vă împerecheați din nou, alegi din nou ce partajezi.';

  @override
  String syncStopSharingLine(String name) {
    return '$name păstrează ce partajezi așa cum este acum, fără modificările ulterioare. Ca să retragi, oprește mai întâi partajarea.';
  }

  @override
  String get shareNothingYet => 'Încă nu se partajează nimic';

  @override
  String shareSummaryCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de categorii',
      few: '$count categorii',
      one: 'o categorie',
    );
    return '$_temp0';
  }

  @override
  String shareSummaryEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de evenimente',
      few: '$count evenimente',
      one: 'un eveniment',
    );
    return '$_temp0';
  }

  @override
  String get shareSectionLabel => 'Partajare';

  @override
  String get categoryCaptionShared => 'Partajată';

  @override
  String get shareStopSharingTooltip => 'Oprește partajarea';

  @override
  String get shareEventsEmpty => 'Partajează un eveniment din editorul lui.';

  @override
  String get shareLookSection => 'Cum arată ce e partajat';

  @override
  String get shareEventLook => 'Evenimente partajate cu tine';

  @override
  String get shareLookOutlined => 'Contur';

  @override
  String get shareLookAvatar => 'Avatar';

  @override
  String get shareLookPlain => 'Ca ale mele';

  @override
  String get shareMarkMine => 'Marchează ce partajezi';

  @override
  String get shareMarkMineDesc =>
      'Un semn pe categoriile, evenimentele și folderele pe care le partajezi';

  @override
  String get shareAlertsSection => 'Alerte';

  @override
  String get shareAlerts => 'Alerte pentru evenimente partajate';

  @override
  String get shareAlertsOff => 'Oprite';

  @override
  String get shareAlertsOffDesc => 'Nimic din ce e partajat cu tine nu sună';

  @override
  String get shareAlertsOwn => 'Doar alertele pe care le adaug';

  @override
  String get shareAlertsOwnDesc => 'Pe un eveniment, din fișa lui';

  @override
  String get shareAlertsCategory => 'Și alertele categoriei';

  @override
  String get shareAlertsCategoryDesc =>
      'Evenimentele partajate urmează alertele categoriilor tale, inclusiv alarmele';

  @override
  String get shareAlertsOffCaption =>
      'Alertele pentru evenimente partajate sunt oprite';

  @override
  String get shareCategoryAlertsOffCaption =>
      'Alertele categoriei sunt oprite pentru evenimentele partajate';

  @override
  String shareAlertNoticeTitle(String title, String name) {
    return '$title · De la $name';
  }

  @override
  String get sharedEventYours => 'Ale tale';

  @override
  String get sharedEventCopy => 'Copiază în calendarul meu';

  @override
  String sharedEventCopied(String name) {
    return 'Copiat. Modificările ulterioare făcute de $name nu ajung în copia ta.';
  }

  @override
  String sharedNoteLine(String name) {
    return 'De la $name · Doar citire';
  }

  @override
  String get sharedNoteCopy => 'Copiază în notițele mele';

  @override
  String sharedNoteReadOnly(String name) {
    return 'Doar citire. Numai $name poate modifica această notiță.';
  }

  @override
  String sharedNoteCopied(String name) {
    return 'Copiat. Modificările ulterioare făcute de $name nu ajung în copia ta.';
  }

  @override
  String get sharedNoteCopyFolderGone =>
      'Folderul acesta nu mai există. Nu s-a copiat nimic.';

  @override
  String shareGoneNote(String name) {
    return '$name nu mai partajează această notiță';
  }

  @override
  String get sharedNoteTaskDone => 'Sarcină, făcută';

  @override
  String sharedNoteTaskDoneNamed(String task) {
    return 'Sarcină, făcută: $task';
  }

  @override
  String get sharedNoteTaskOpen => 'Sarcină, nefăcută';

  @override
  String sharedNoteTaskOpenNamed(String task) {
    return 'Sarcină, nefăcută: $task';
  }

  @override
  String sharedEventCaption(String name) {
    return 'Doar $name poate modifica acest eveniment. Alertele tale urmează ce a primit ultima dată acest telefon.';
  }

  @override
  String sharedEventCaptionMac(String name) {
    return 'Doar $name poate modifica acest eveniment. Alertele tale urmează ce a primit ultima dată acest Mac.';
  }

  @override
  String sharedEventCaptionFresh(String name) {
    return 'Doar $name poate modifica acest eveniment. Alertele tale îi urmează modificările, chiar și când ANTA este închisă.';
  }

  @override
  String shareNewFromPartner(String name, String what) {
    return '$name partajează $what cu tine';
  }

  @override
  String shareNewManyFromPartner(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name partajează $count de categorii cu tine',
      few: '$name partajează $count categorii cu tine',
      one: '$name partajează o categorie cu tine',
    );
    return '$_temp0';
  }

  @override
  String get shareView => 'Vezi';

  @override
  String shareGoneEvent(String name) {
    return '$name nu mai partajează acest eveniment';
  }

  @override
  String shareGoneWithAlert(String name, String what) {
    return '$name nu mai partajează $what. Alerta ta este oprită.';
  }

  @override
  String shareGoneWithAlerts(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$name nu mai partajează $count de evenimente. Alertele tale pentru ele sunt oprite.',
      few:
          '$name nu mai partajează $count evenimente. Alertele tale pentru ele sunt oprite.',
      one:
          '$name nu mai partajează un eveniment. Alerta ta pentru el este oprită.',
    );
    return '$_temp0';
  }

  @override
  String shareHiddenAlertsOff(String category) {
    return 'Categoria $category este ascunsă. Alertele tale pentru ea rămân oprite până când categoria este afișată din nou.';
  }

  @override
  String shareAlertsTurnOffLine(String name) {
    return 'Alertele tale pentru ce partajează $name se opresc.';
  }

  @override
  String syncStopReceivedLine(String name) {
    return 'Ce partajează $name cu tine dispare de pe acest telefon.';
  }

  @override
  String syncStopReceivedLineMac(String name) {
    return 'Ce partajează $name cu tine dispare de pe acest Mac.';
  }

  @override
  String shareMarkMineLabel(String name) {
    return 'Partajat cu $name';
  }

  @override
  String shareMarkPartnerLabel(String name) {
    return 'De la $name';
  }

  @override
  String get reportDetailShow => 'Arată';

  @override
  String get reportDetailBy => 'Pe';

  @override
  String get reportDetailMeasureAttendance => 'Prezență';

  @override
  String get reportDetailMeasureMoney => 'Bani';

  @override
  String get reportDetailUnitDay => 'Zi';

  @override
  String get reportDetailUnitWeek => 'Săptămână';

  @override
  String get reportDetailUnitMonth => 'Lună';

  @override
  String get reportDetailDays => 'Zile';

  @override
  String get reportDetailWeeks => 'Săptămâni';

  @override
  String get reportDetailMonths => 'Luni';

  @override
  String get reportDetailTotal => 'Total';

  @override
  String get reportDetailAverage => 'Medie';

  @override
  String reportDetailPerDay(String value) {
    return '$value pe zi';
  }

  @override
  String reportDetailPerWeek(String value) {
    return '$value pe săptămână';
  }

  @override
  String reportDetailPerMonth(String value) {
    return '$value pe lună';
  }

  @override
  String reportDetailMissed(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de ratate',
      few: '$countString ratate',
      one: '1 ratat',
    );
    return '$_temp0';
  }

  @override
  String reportDetailAttended(String part) {
    return '$part prezențe';
  }

  @override
  String reportDetailTasksTotal(String done, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de sarcini',
      few: '$countString sarcini',
      one: '1 sarcină',
    );
    return '$done din $_temp0';
  }

  @override
  String reportDetailSpent(String amount) {
    return '$amount cheltuiți';
  }

  @override
  String reportDetailReceived(String amount) {
    return '$amount primiți';
  }

  @override
  String get reportDetailNothing => 'Nimic';

  @override
  String get reportDetailNotTracked => 'Neurmărit';

  @override
  String reportDetailEmpty(String subject) {
    return '$subject nu are nimic în această perioadă.';
  }

  @override
  String reportDetailPeriodSpoken(String period, String facts) {
    return '$period: $facts';
  }

  @override
  String get reportDetailGoal => 'Obiectiv';

  @override
  String get reportDetailYearTally => 'Anul acesta';

  @override
  String get reportDetailGapLastLabel => 'Ultima dată';

  @override
  String reportDetailGapLast(String date, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'acum $countString de zile',
      few: 'acum $countString zile',
      one: 'acum 1 zi',
      zero: 'azi',
    );
    return '$date · $_temp0';
  }

  @override
  String get reportDetailGapOverYear => 'acum peste un an';

  @override
  String get reportDetailGapLongestLabel => 'Cea mai lungă pauză';

  @override
  String reportDetailGapLongest(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString de zile',
      few: '$countString zile',
      one: '1 zi',
    );
    return '$_temp0';
  }

  @override
  String get reportDetailByWeekday => 'După ziua săptămânii';

  @override
  String get reportDetailByHour => 'După oră';

  @override
  String get reportDetailUnderOnePercent => '< 1 %';

  @override
  String get reportDetailYear => 'An';

  @override
  String reportDetailEventsAhead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de evenimente rămase',
      few: '$count evenimente rămase',
      one: '1 eveniment rămas',
    );
    return '$_temp0';
  }

  @override
  String get reportDetailEmptyNameless => 'Nimic în această perioadă.';

  @override
  String get linkedViewsTitle => 'Vizualizări legate';

  @override
  String get linkedViewsDescription =>
      'Filtre sau perioadă comune pentru paginile calendarului';

  @override
  String get linkedViewsSection => 'Legături';

  @override
  String get linkedViewsIntro =>
      'Paginile legate au în comun filtrele, perioada sau ambele. O schimbare pe o pagină se vede și pe cealaltă.';

  @override
  String linkPair(String first, String second) {
    return '$first și $second';
  }

  @override
  String get linkPartFilters => 'Filtre';

  @override
  String get linkPartPeriod => 'Perioadă';

  @override
  String get linkPartsBoth => 'Filtre · Perioadă';

  @override
  String get linkPartFiltersInline => 'filtre';

  @override
  String get linkPartPeriodInline => 'perioadă';

  @override
  String get linkPartsBothInline => 'filtre și perioadă';

  @override
  String get linkedViewsAdd => 'Adaugă o legătură';

  @override
  String get linkedViewsAllLinked => 'Toate perechile de pagini sunt legate.';

  @override
  String get linkSheetNew => 'Legătură nouă';

  @override
  String get linkSheetEdit => 'Editează legătura';

  @override
  String get linkSheetPages => 'Pagini';

  @override
  String get linkSheetPickTwo => 'Alege două pagini.';

  @override
  String get linkSheetPickOne => 'Mai alege o pagină.';

  @override
  String get linkSheetPickPart => 'Bifează Filtre sau Perioadă.';

  @override
  String linkSheetAlreadyLinked(String page, String pages) {
    return 'Deja legate cu $page: $pages.';
  }

  @override
  String linkSheetLinkedWithAll(String pages) {
    return 'Deja legate cu toate paginile: $pages.';
  }

  @override
  String get linkSheetTwoPages => 'O legătură unește două pagini.';

  @override
  String get linkSheetShare => 'În comun';

  @override
  String get linkSheetBothWays =>
      'O schimbare pe o pagină se vede și pe cealaltă.';

  @override
  String get linkSheetChecksPeriodOnly =>
      'Verificări are în comun doar perioada.';

  @override
  String get linkSheetNoOtherPage => 'Nicio altă pagină nu se alătură.';

  @override
  String linkSheetAlsoJoins(String pages) {
    return 'Leagă și $pages.';
  }

  @override
  String linkSheetJoinedPage(String page, String parts) {
    return '$page ($parts)';
  }

  @override
  String get linkSheetStartWith => 'Preia filtrele de la';

  @override
  String get linkSheetNoFilters => 'Fără filtre';

  @override
  String get linkSheetRemove => 'Elimină legătura';

  @override
  String get linkRemoveConfirmTitle => 'Elimini această legătură?';

  @override
  String linkRemoveConfirmBody(String pair) {
    return '$pair nu mai sunt legate. Fiecare pagină păstrează ce arată acum.';
  }

  @override
  String calendarViewLinkedCaption(String parts) {
    return 'Legată · $parts';
  }

  @override
  String get linkedViewsSaveFailed => 'Legăturile nu au putut fi salvate';

  @override
  String get menuFile => 'Fișier';

  @override
  String get menuEdit => 'Editare';

  @override
  String get menuFormat => 'Format';

  @override
  String get menuView => 'Vizualizare';

  @override
  String get menuGo => 'Accesare';

  @override
  String get menuWindow => 'Fereastră';

  @override
  String get menuHelp => 'Ajutor';

  @override
  String get menuAboutAnta => 'Despre ANTA';

  @override
  String get menuSettings => 'Configurări…';

  @override
  String get menuHideAnta => 'Ascundeți ANTA';

  @override
  String get menuHideOthers => 'Ascundeți restul';

  @override
  String get menuQuitAnta => 'Închideți aplicația ANTA';

  @override
  String get menuNewNote => 'Notiță nouă';

  @override
  String get menuNewFolder => 'Folder nou';

  @override
  String get menuNewEvent => 'Eveniment nou';

  @override
  String get menuNewEventFromTemplate => 'Eveniment nou din șablon';

  @override
  String get menuNewCheck => 'Verificare nouă';

  @override
  String get menuCloseWindow => 'Închideți fereastra';

  @override
  String get menuSave => 'Salvați';

  @override
  String get menuRename => 'Redenumiți…';

  @override
  String get menuMoveToFolder => 'Mutați în folder…';

  @override
  String get menuLabel => 'Etichetă';

  @override
  String get menuImport => 'Importați…';

  @override
  String get menuSendCopy => 'Trimiteți o copie…';

  @override
  String get menuExportEvents => 'Exportați evenimentele (.ics)…';

  @override
  String get menuUndo => 'Infirmați';

  @override
  String get menuRedo => 'Refaceți';

  @override
  String get menuCut => 'Tăiați';

  @override
  String get menuCopy => 'Copiați';

  @override
  String get menuPaste => 'Lipiți';

  @override
  String get menuDelete => 'Ștergeți';

  @override
  String get menuSelectAll => 'Selectați tot';

  @override
  String get menuSearchAllNotes => 'Căutați în toate notițele…';

  @override
  String get menuFind => 'Găsiți…';

  @override
  String get menuFindInNote => 'Găsiți în notiță…';

  @override
  String get menuFindAndReplace => 'Găsiți și înlocuiți…';

  @override
  String get menuFindNext => 'Găsiți următorul';

  @override
  String get menuFindPrevious => 'Găsiți anteriorul';

  @override
  String get menuBold => 'Aldin';

  @override
  String get menuItalic => 'Cursiv';

  @override
  String get menuCheckbox => 'Casetă de bifat';

  @override
  String get menuBulletedList => 'Listă cu marcatori';

  @override
  String get menuNumberedList => 'Listă numerotată';

  @override
  String get menuYourShortcuts => 'Scurtăturile tale';

  @override
  String get menuHideSidebar => 'Ascundeți bara laterală';

  @override
  String get menuShowSidebar => 'Afișați bara laterală';

  @override
  String get menuHideDayColumn => 'Ascundeți coloana zilei';

  @override
  String get menuShowDayColumn => 'Afișați coloana zilei';

  @override
  String get menuHideYearColumn => 'Ascundeți coloana anului';

  @override
  String get menuShowYearColumn => 'Afișați coloana anului';

  @override
  String calendarMoreEvents(int count) {
    return '+încă $count';
  }

  @override
  String get menuTwoWeeks => '2 săptămâni';

  @override
  String get menuSortNotesBy => 'Sortați notițele după';

  @override
  String get menuSortFoldersBy => 'Sortați folderele după';

  @override
  String get menuRefresh => 'Reîmprospătați';

  @override
  String get menuPreviewNote => 'Previzualizați notița';

  @override
  String get menuZoomIn => 'Zoom înainte';

  @override
  String get menuZoomOut => 'Zoom înapoi';

  @override
  String get menuActualSize => 'Dimensiune efectivă';

  @override
  String get menuEnterFullScreen => 'Afișați pe tot ecranul';

  @override
  String get menuExitFullScreen => 'Opriți afișarea pe tot ecranul';

  @override
  String get menuAllNotes => 'Toate notițele';

  @override
  String get menuForward => 'Înainte';

  @override
  String get menuPrevious => 'Perioada anterioară';

  @override
  String get menuNext => 'Perioada următoare';

  @override
  String get menuGoToDate => 'Afișați data de…';

  @override
  String get menuMinimize => 'Minimizați';

  @override
  String get menuZoomWindow => 'Zoom';

  @override
  String get menuBringAllToFront => 'Aduceți tot în față';

  @override
  String get generatorTitle => 'Generator';

  @override
  String get generatorInsert => 'Inserează';

  @override
  String generatorLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de rânduri',
      few: '$count rânduri',
      one: '1 rând',
    );
    return '$_temp0';
  }

  @override
  String generatorItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de elemente',
      few: '$count elemente',
      one: '1 element',
    );
    return '$_temp0';
  }

  @override
  String generatorPreviewCut(String count) {
    return '$count · limită';
  }

  @override
  String get generatorBefore => 'Înainte';

  @override
  String get generatorAfter => 'După';

  @override
  String get generatorMiddleDate => 'Dată';

  @override
  String get generatorMiddleNumber => 'Număr';

  @override
  String get generatorMiddleNone => 'Nimic';

  @override
  String get generatorStart => 'Început';

  @override
  String get generatorStep => 'Pas';

  @override
  String get generatorStepDays => 'Pas în zile';

  @override
  String get generatorStepWeeks => 'Pas în săptămâni';

  @override
  String get generatorStepMonths => 'Pas în luni';

  @override
  String get generatorStepYears => 'Pas în ani';

  @override
  String get generatorCount => 'Câte';

  @override
  String get generatorUntil => 'Până la';

  @override
  String get generatorUntilClear => 'Înapoi la număr';

  @override
  String get generatorEach => 'Fiecare valoare';

  @override
  String generatorEachTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'de $count de ori',
      few: 'de $count ori',
      one: 'o singură dată',
    );
    return '$_temp0';
  }

  @override
  String generatorLess(String row) {
    return 'Mai puțin, $row';
  }

  @override
  String generatorMore(String row) {
    return 'Mai mult, $row';
  }

  @override
  String get generatorMoreOptions => 'Mai multe opțiuni';

  @override
  String generatorMoreOptionsChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mai multe opțiuni · $count de modificate',
      few: 'Mai multe opțiuni · $count modificate',
      one: 'Mai multe opțiuni · 1 modificată',
    );
    return '$_temp0';
  }

  @override
  String get generatorFewerOptions => 'Mai puține opțiuni';

  @override
  String get generatorUnit => 'Unitatea pasului';

  @override
  String get generatorUnitDays => 'Zile';

  @override
  String get generatorUnitWeeks => 'Săptămâni';

  @override
  String get generatorUnitMonths => 'Luni';

  @override
  String get generatorUnitYears => 'Ani';

  @override
  String get generatorBackwards => 'În ordine inversă';

  @override
  String get generatorEveryDay => 'În fiecare zi';

  @override
  String get generatorWeekdaysOff => 'Doar cu pasul în zile';

  @override
  String get generatorDateFormat => 'Formatul datei';

  @override
  String get generatorTextSection => 'Text';

  @override
  String get generatorBeforeSeries => 'Înainte de serie';

  @override
  String get generatorAfterSeries => 'După serie';

  @override
  String generatorCounter(String token) {
    return 'Contor $token';
  }

  @override
  String generatorOperation(String token) {
    return 'Operație $token';
  }

  @override
  String get generatorCounterNone => 'Niciunul';

  @override
  String generatorTokenNumber(String token) {
    return 'Nr. $token';
  }

  @override
  String generatorTokenCopy(String token) {
    return 'Copia $token';
  }

  @override
  String generatorTokenCounter(int number, String token) {
    return 'Contor $number $token';
  }

  @override
  String get generatorNoDates => 'Nicio dată nu cade în zilele alese';

  @override
  String get generatorResetDone => 'Generator resetat';

  @override
  String get generatorLimit => 'Limita generatorului';

  @override
  String get generatorLimitDescription =>
      'Cele mai multe rânduri scrise la o inserare';
}
