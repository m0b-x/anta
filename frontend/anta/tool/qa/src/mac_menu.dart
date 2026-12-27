/// The Mac's menu bar as `AgentWindowActions.menu` reports it, in the words a
/// flow compares.
class MacMenu {
  MacMenu._(this.title, this.items, this._separated);

  factory MacMenu.of(Map<String, dynamic> menu) {
    final items = <String>[];
    final separated = StringBuffer();
    var first = true;
    for (final line in _linesOf(menu)) {
      if (line['separator'] == true) {
        separated.write(' | ');
        first = true;
        continue;
      }
      items.add(describeMenuItem(line));
      if (!first) separated.write(' · ');
      separated.write(items.last);
      first = false;
    }
    return MacMenu._('${menu['title']}', items, '$separated');
  }

  final String title;

  /// Each line but the separators, as [describeMenuItem] words it.
  final List<String> items;

  final String _separated;

  /// The whole menu in one line: ` · ` between two items, ` | ` where the menu
  /// draws a separator.
  @override
  String toString() => _separated;
}

/// One item: `*` when it can be chosen, `✓` when it is checked, its title, its
/// keys as the menu draws them, and a submenu's own items in brackets.
String describeMenuItem(Map<String, dynamic> item) => [
  '${item['enabled'] == true ? '*' : ''}'
      '${item['checked'] == true ? '✓' : ''}${item['title']}',
  if (item['keys'] case final String keys when keys.isNotEmpty)
    keys.replaceAll(_backspace, '⌫'),
  if (item['items'] != null) '▸ (${MacMenu.of(item)})',
].join(' ');

/// What AppKit has for ⌫, which its menus draw as the sign and a flow could
/// neither show nor type.
const _backspace = '\b';

Iterable<Map<String, dynamic>> _linesOf(Map<String, dynamic> menu) =>
    (menu['items'] as List? ?? const []).cast<Map<String, dynamic>>();
