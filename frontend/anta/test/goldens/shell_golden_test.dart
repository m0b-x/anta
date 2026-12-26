@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/shell_harness.dart';
import 'support/golden_matrix.dart';

/// The Mac's shell at Root: the sidebar beside the content in a window with
/// room for it, and in the smallest one Show Sidebar in its stead, with the
/// page's bar clear of it.
void main() {
  for (final cell in macGoldenCells) {
    testWidgets('shell, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenShellApp(cell, ShellHarness(root: const _RootPage())),
        );
        await tester.pump();
      });

      expect(errors, isEmpty);
      final hasRoom = cell.size.width >= ShellMetrics.foldWidth;
      expect(find.byType(AppSidebar), hasRoom ? findsOneWidget : findsNothing);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.shellSidebarShow),
        hasRoom ? findsNothing : findsOneWidget,
      );
      await expectGolden('shell', cell);
    });
  }
}

/// A page in the browser's place with nothing of its own but a bar: the
/// golden is the shell's, and a change to the notes list is not to redraw it.
/// Its title is on the toolbar line, where what the shell reserves shows.
class _RootPage extends StatelessWidget {
  const _RootPage();

  @override
  Widget build(BuildContext context) {
    final ground = Theme.of(context).colorScheme.pageGround;
    return Scaffold(
      backgroundColor: ground,
      appBar: UnifiedAppBar(
        backgroundColor: ground,
        title: Text(AppLocalizations.of(context)!.folders),
        actions: [IconButton(icon: const Icon(Icons.search), onPressed: () {})],
      ),
    );
  }
}
