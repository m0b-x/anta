import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/core/mac_layout.dart';
import 'package:anta/services/app_commands.dart';

void main() {
  // The registry asks who has the keys.
  TestWidgetsFlutterBinding.ensureInitialized();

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

  String? answering([AppCommandId id = AppCommandId.save]) {
    ran.clear();
    commands.invoke(id);
    return ran.singleOrNull;
  }

  test('a command is answered from its publish to its withdraw, which may be '
      'called twice', () async {
    expect(commands.bindingOf(AppCommandId.save), isNull);
    expect(answering(), isNull);

    final withdraw = commands.publish({AppCommandId.save: run('save')});
    expect(answering(), 'save');
    expect(commands.bindingOf(AppCommandId.bold), isNull);
    await pumpEventQueue();
    expect(told, 1);

    withdraw();
    await pumpEventQueue();
    withdraw();
    await pumpEventQueue();
    expect(answering(), isNull);
    expect(commands.bindingOf(AppCommandId.save), isNull);
    expect(told, 2, reason: 'none for the second call');
  });

  test('of several the place decides, and it is asked at each read', () {
    final places = <String, AppCommandPlace?>{
      'one': AppCommandPlace.detailPage,
      'two': AppCommandPlace.listPage,
    };
    for (final name in places.keys) {
      commands.publish({
        AppCommandId.save: run(name),
      }, place: () => places[name]);
    }
    commands
      ..publish({AppCommandId.save: run('shell')})
      ..publishBase({AppCommandId.save: run('app')});

    expect(answering(), 'two');
    places['one'] = AppCommandPlace.keyedPage;
    expect(answering(), 'one');
    places['one'] = null;
    expect(answering(), 'two');
    places['two'] = null;
    expect(answering(), 'shell');
    // Not on top, or it would have hidden the pages.
    places['one'] = AppCommandPlace.popup;
    expect(answering(), 'shell');
  });

  test('the base answers what nothing else does, whenever it came, and a '
      'newer one replaces it', () {
    final withdrawFirst = commands.publishBase({
      AppCommandId.save: run('app save'),
      AppCommandId.bold: run('app bold'),
    });
    final withdraw = commands.publish({AppCommandId.save: run('save')});
    expect(answering(), 'save');
    expect(answering(AppCommandId.bold), 'app bold');

    final withdrawNext = commands.publishBase({
      AppCommandId.save: run('next app save'),
    });
    withdrawFirst();
    withdraw();
    expect(answering(), 'next app save');
    expect(answering(AppCommandId.bold), isNull);
    withdrawNext();
    expect(answering(), isNull);
  });

  test('a disabled command is not run, and does not fall through to the one '
      'behind', () {
    var enabled = false;
    commands
      ..publish({
        AppCommandId.undo: run('beside'),
      }, place: () => AppCommandPlace.listPage)
      ..publish({
        AppCommandId.undo: run('undo', isEnabled: () => enabled),
      }, place: () => AppCommandPlace.keyedPage);
    expect(answering(AppCommandId.undo), isNull);
    enabled = true;
    expect(answering(AppCommandId.undo), 'undo');
  });

  test('changes are told once, when what caused them is over', () async {
    commands
      ..publish({AppCommandId.save: run('save')})
      ..refresh()
      ..refresh();
    expect(told, 0);
    await pumpEventQueue();
    expect(told, 1);

    commands.refresh();
    expect(told, 1);
    await pumpEventQueue();
    expect(told, 2);
  });

  test('a telling lost with its zone keeps no later one back', () async {
    // As a widget test ends with its queue, microtasks and all.
    runZoned(
      commands.refresh,
      zoneSpecification: ZoneSpecification(scheduleMicrotask: (_, _, _, _) {}),
    );
    commands.refresh();
    await pumpEventQueue();
    expect(told, 1);
  });

  group('what throws while it is asked costs its own answers, and is '
      'reported:', () {
    final reported = <Object>[];
    setUp(() {
      reported.clear();
      final report = FlutterError.onError;
      FlutterError.onError = (details) => reported.add(details.exception);
      addTearDown(() => FlutterError.onError = report);
    });

    test('where a page stands', () {
      commands
        ..publish({
          AppCommandId.save: run('gone'),
        }, place: () => throw StateError('gone'))
        ..publish({
          AppCommandId.save: run('list'),
        }, place: () => AppCommandPlace.listPage);
      expect(answering(), 'list');
      expect(reported, [isStateError]);
    });

    test('what has the keys', () async {
      final node = FocusNode();
      addTearDown(node.dispose);
      node
          .attach(_GoneContext())
          .reparent(parent: FocusManager.instance.rootScope);
      node.requestFocus();
      await pumpEventQueue();
      expect(node.hasPrimaryFocus, isTrue);

      commands.publish({AppCommandId.save: run('save')});
      expect(answering(), 'save');
      expect(reported, [isStateError]);
    });
  });

  test('a published map is read live', () {
    final answers = {AppCommandId.save: run('first')};
    commands.publish(answers);
    answers[AppCommandId.save] = run('second');
    expect(answering(), 'second');
  });

  group('a binding\'s state', () {
    test('of a submenu is enabled while it has a line', () {
      var children = <AppCommandChild>[];
      final binding = AppCommandBinding.submenu(children: () => children);
      expect(binding.read().isEnabled, isFalse);
      children = [(label: 'Swim', invoke: () {})];
      expect(binding.read().isEnabled, isTrue);
      expect(binding.read().children, children);
    });

    test('of a submenu says which line is in use, and none while it is off or '
        'was not told', () {
      var isEnabled = true;
      List<AppCommandChild> children() => [
        (label: 'Name', invoke: () {}),
        (label: 'Created', invoke: () {}),
      ];
      final binding = AppCommandBinding.submenu(
        children: children,
        checkedChild: () => 1,
        isEnabled: () => isEnabled,
      );
      expect(binding.read().checkedChild, 1);
      isEnabled = false;
      expect(binding.read().checkedChild, isNull);
      expect(
        AppCommandBinding.submenu(children: children).read().checkedChild,
        isNull,
      );
    });

    test('is checked whether or not it is enabled', () {
      final state = AppCommandBinding(
        invoke: () {},
        isEnabled: () => false,
        isChecked: () => true,
      ).read();
      expect(state.isEnabled, isFalse);
      expect(state.isChecked, isTrue);
    });

    test('that cannot be told is reported, and disabled', () {
      Never fail() => throw StateError('gone');
      final reported = <Object>[];
      final report = FlutterError.onError;
      FlutterError.onError = (details) => reported.add(details.exception);
      addTearDown(() => FlutterError.onError = report);

      for (final binding in [
        AppCommandBinding(invoke: () => ran.add('ran'), isEnabled: fail),
        AppCommandBinding(invoke: () => ran.add('ran'), isChecked: fail),
        AppCommandBinding.submenu(children: fail),
      ]) {
        final state = binding.read();
        expect(state.isEnabled, isFalse);
        expect(state.isChecked, isFalse);
        expect(state.children, isEmpty);
        commands.publish({AppCommandId.save: binding});
        expect(answering(), isNull);
      }
      expect(reported, hasLength(6));
      expect(reported, everyElement(isStateError));
    });
  });

  test('off the Mac layout nothing is published and nobody is told', () async {
    MacLayout.debugActive = false;
    final withdraw = commands.publish({AppCommandId.save: run('save')});
    final withdrawBase = commands.publishBase({AppCommandId.bold: run('bold')});
    commands
      ..refresh()
      ..invoke(AppCommandId.save)
      ..invoke(AppCommandId.bold);
    withdraw();
    withdrawBase();
    await pumpEventQueue();
    expect(commands.read(), isEmpty);
    expect(ran, isEmpty);
    expect(told, 0);
  });
}

/// The context of a widget on its way out, which refuses to look around.
class _GoneContext implements BuildContext {
  @override
  bool get mounted => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('gone');
}
