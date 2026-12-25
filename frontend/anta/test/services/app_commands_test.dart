import 'package:flutter_test/flutter_test.dart';

import 'package:anta/core/mac_layout.dart';
import 'package:anta/services/app_commands.dart';

void main() {
  late AppCommands commands;
  final ran = <String>[];
  var told = 0;

  setUp(() {
    MacLayout.debugActive = true;
    ran.clear();
    told = 0;
    commands = AppCommands()..addListener(() => told++);
  });
  tearDown(() => MacLayout.debugActive = null);

  AppCommandBinding run(String name, {bool Function()? isEnabled}) =>
      AppCommandBinding(
        invoke: () => ran.add(name),
        isEnabled: isEnabled ?? () => true,
      );

  test('a command is answered from its publish to its withdraw, which may be '
      'called twice', () async {
    expect(commands.bindingOf(AppCommandId.save), isNull);
    commands.invoke(AppCommandId.save);

    final withdraw = commands.publish({AppCommandId.save: run('save')});
    commands.invoke(AppCommandId.save);
    expect(ran, ['save']);
    expect(commands.bindingOf(AppCommandId.bold), isNull);

    withdraw();
    withdraw();
    commands.invoke(AppCommandId.save);
    expect(ran, ['save']);
    expect(commands.bindingOf(AppCommandId.save), isNull);

    await pumpEventQueue();
    expect(told, 2, reason: 'one for each change, none for the second call');
  });

  test('the newest that answers wins, and the one before returns', () {
    commands.publish({
      AppCommandId.save: run('old save'),
      AppCommandId.bold: run('old bold'),
    });
    final middle = commands.publish({AppCommandId.save: run('middle save')});
    final newest = commands.publish({AppCommandId.save: run('new save')});

    void both() {
      commands
        ..invoke(AppCommandId.save)
        ..invoke(AppCommandId.bold);
    }

    both();
    // One that goes out of turn changes nothing for the newest.
    middle();
    both();
    newest();
    both();
    expect(ran, [
      'new save',
      'old bold',
      'new save',
      'old bold',
      'old save',
      'old bold',
    ]);
  });

  test('a disabled command is not run, and does not fall through to the one '
      'before', () {
    var enabled = false;
    commands
      ..publish({AppCommandId.undo: run('below')})
      ..publish({AppCommandId.undo: run('undo', isEnabled: () => enabled)})
      ..invoke(AppCommandId.undo);
    expect(ran, isEmpty);
    enabled = true;
    commands.invoke(AppCommandId.undo);
    expect(ran, ['undo']);
  });

  test('a change is told once what caused it is over', () async {
    commands.publish({AppCommandId.save: run('save')});
    expect(told, 0);
    await pumpEventQueue();
    expect(told, 1);

    commands.refresh();
    expect(told, 1);
    await pumpEventQueue();
    expect(told, 2);
  });

  test('a published map is read live and keeps its place', () {
    final lower = {AppCommandId.save: run('first')};
    commands.publish(lower);
    final withdraw = commands.publish({AppCommandId.save: run('upper')});
    lower[AppCommandId.save] = run('second');
    commands.invoke(AppCommandId.save);
    withdraw();
    commands.invoke(AppCommandId.save);
    expect(ran, ['upper', 'second']);
  });

  test('off the Mac layout nothing is published and nobody is told', () async {
    MacLayout.debugActive = false;
    final withdraw = commands.publish({AppCommandId.save: run('save')});
    commands
      ..refresh()
      ..invoke(AppCommandId.save);
    withdraw();
    await pumpEventQueue();
    expect(commands.bindingOf(AppCommandId.save), isNull);
    expect(ran, isEmpty);
    expect(told, 0);
  });
}
