/// The pages of the calendar feature, which `CalendarViewMenu` switches
/// between and `CalendarViewLinks` joins. Appended to, never renamed or
/// reordered: the menu lists them in this order, and their names are stored
/// in `calendar_view_links`, where a renamed page would drop its links.
enum CalendarViewPage { calendar, overview, report, checks }
