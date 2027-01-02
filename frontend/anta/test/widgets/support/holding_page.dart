import 'package:anta/services/page_seat.dart';
import 'package:material_ui/material_ui.dart';

import 'shell_harness.dart';

/// What a [HoldingPage] would lose: nothing until it [isDirty]. Asked, it
/// puts up a dialog whose one button answers [mayGo].
class Held {
  bool isDirty = false;
  bool mayGo = false;
  int asked = 0;
}

/// A page of the Mac's panel that asks before [held] would go, for a suite of
/// what leaves it.
class HoldingPage extends StatefulWidget {
  const HoldingPage(this.held, {super.key});

  final Held held;

  @override
  State<HoldingPage> createState() => _HoldingPageState();
}

class _HoldingPageState extends State<HoldingPage> {
  late final VoidCallback _release;

  @override
  void initState() {
    super.initState();
    final held = widget.held;
    _release = PageSeat.of(context)!.guard(
      isClean: () => !held.isDirty,
      ask: (_) async {
        held.asked++;
        final mayGo = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: const Text('unsaved'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, held.mayGo),
                child: const Text('answer'),
              ),
            ],
          ),
        );
        if (mayGo ?? false) held.isDirty = false;
        return mayGo ?? false;
      },
    );
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const StubPage('of settings');
}
