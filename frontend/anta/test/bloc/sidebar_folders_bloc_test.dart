import 'dart:async';

import 'package:anta/bloc/sidebar_folders/sidebar_folders_bloc.dart';
import 'package:anta/models/item_label.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/support/seated_list_harness.dart';

/// The sidebar's folders over a [NotesLibrary]: Training with Winter block in
/// it, that one with Week 1, and Money.
void main() {
  late NotesLibrary library;

  setUp(() => library = NotesLibrary());

  SidebarFoldersBloc newBloc() => SidebarFoldersBloc(
    folders: library.folderStorage,
    notes: library.noteStorage,
  );

  /// Past the debounce, with every read answered that nothing holds back.
  void settle(FakeAsync async) => async.elapse(SidebarFoldersBloc.debounce * 2);

  /// [body] with a bloc that has read the folders.
  void withFolders(
    void Function(FakeAsync async, SidebarFoldersBloc bloc) body,
  ) => fakeAsync((async) {
    final bloc = newBloc()..add(const LoadSidebarFolders());
    settle(async);
    body(async, bloc);
    unawaited(bloc.close());
    async.flushMicrotasks();
  });

  group('the folders', () {
    test('are read in one statement and listed two levels deep, by name, with '
        'the notes of all that is below them', () {
      withFolders((_, bloc) {
        expect(library.sidebarReads, 1);
        expect(library.folderReads, isEmpty, reason: 'no read a parent');
        expect(_tree(bloc), ['Money 1', 'Training 47', '  Winter block 2']);
        expect(_loaded(bloc).allNotesCount, 48);
        expect(_loaded(bloc).unfolded, isEmpty);
      });
    });

    test('are in the order of the lists\' Name sort: by code point, and by id '
        'where two have one name', () {
      library.folders.clear();
      library.notes.clear();
      library
        ..addFolder('6', '\u{1F3CB} lifts')
        ..addFolder('5', '\uFB01nance')
        ..addFolder('4', 'Übung')
        ..addFolder('3', 'apple')
        ..addFolder('2b', 'Zoo')
        ..addFolder('2a', 'Zoo')
        ..addFolder('1', 'Zoo 2')
        ..addFolder('in b', 'b', parentId: '3')
        ..addFolder('in A', 'A', parentId: '3')
        ..addFolder('in B', 'B', parentId: '3');
      withFolders((_, bloc) {
        final own = _loaded(bloc).own;
        expect(
          [for (final top in own) top.id],
          ['2a', '2b', '1', '3', '4', '5', '6'],
        );
        expect(
          [for (final folder in own[3].subfolders) folder.name],
          ['A', 'B', 'b'],
        );
      });
    });

    test('that a folder is no longer above are listed nowhere', () {
      library.folders.remove('training');
      withFolders((_, bloc) => expect(_tree(bloc), ['Money 1']));
    });
  });

  group('a change of', () {
    final changes = <String, (void Function(NotesLibrary), List<String>)>{
      'a folder that is created': (
        (library) =>
            library.folderStorage.createFolder(name: 'Alps', parentId: 'money'),
        ['Money 1', '  Alps 0', 'Training 47', '  Winter block 2'],
      ),
      'a folder\'s name': (
        (library) => library.renameFolder('training', 'Archive'),
        ['Archive 47', '  Winter block 2', 'Money 1'],
      ),
      'a folder\'s place': (
        (library) => library.moveFolder('winter', to: null),
        ['Money 1', 'Training 45', 'Winter block 2', '  Week 1 1'],
      ),
      'the place of a folder below the two levels': (
        (library) => library.moveFolder('week', to: 'money'),
        ['Money 2', '  Week 1 1', 'Training 46', '  Winter block 1'],
      ),
      'a folder that is deleted with others in it': (
        (library) => library.folderStorage.deleteFolder('training'),
        ['Money 1'],
      ),
      'a note that is created': (
        (library) => library.noteStorage.createNote(
          folderId: 'week',
          title: 'New',
          content: '',
        ),
        ['Money 1', 'Training 48', '  Winter block 3'],
      ),
      'a note that is deleted': (
        (library) => library.noteStorage.deleteNote('d1'),
        ['Money 1', 'Training 46', '  Winter block 1'],
      ),
      'a note\'s place': (
        (library) => library.moveNote('d1', to: 'money'),
        ['Money 2', 'Training 46', '  Winter block 1'],
      ),
      'a note that another device brings back': (
        (library) => library
          ..addNote('back', 'Back', folderId: 'money')
          ..retitle('back', 'Back'),
        ['Money 2', 'Training 47', '  Winter block 2'],
      ),
    };
    for (final MapEntry(key: name, value: (change, tree)) in changes.entries) {
      test('$name is read once', () {
        withFolders((async, bloc) {
          change(library);
          settle(async);
          expect(_tree(bloc), tree);
          expect(_loaded(bloc).allNotesCount, library.notes.length);
          expect(library.sidebarReads, 2);
        });
      });
    }

    test('nothing the sidebar shows has nothing read: an auto-save, a label '
        'of a folder or of a note', () {
      withFolders((async, _) {
        for (var i = 0; i < 5; i++) {
          library.saveNote('d1', preview: 'typed $i');
          settle(async);
        }
        library.noteStorage.setNoteLabel('d1', ItemLabel.red);
        settle(async);
        expect(library.sidebarReads, 1);
      });
    });

    test('many at a time has one read, after the last', () {
      withFolders((async, bloc) {
        for (var i = 0; i < 30; i++) {
          library.renameFolder('money', 'Money $i');
          library.moveNote('s1', to: i.isEven ? 'money' : 'training');
          async.elapse(SidebarFoldersBloc.debounce ~/ 2);
        }
        expect(library.sidebarReads, 1);
        settle(async);
        expect(library.sidebarReads, 2);
        expect(_tree(bloc).first, 'Money 29 1');
      });
    });
  });

  group('a read', () {
    test('that a newer one has overtaken is dropped', () {
      withFolders((async, bloc) {
        final gate = library.sidebarGate = Completer();
        library.renameFolder('money', 'Old');
        settle(async);
        library.sidebarGate = null;
        library.renameFolder('money', 'New');
        settle(async);
        expect(library.sidebarReads, 3);
        expect(_tree(bloc).first, 'New 1');

        gate.complete();
        settle(async);
        expect(_tree(bloc).first, 'New 1');
      });
    });

    test('that fails keeps what is shown, and the next one is asked for by the '
        'next change', () {
      withFolders((async, bloc) {
        final shown = bloc.state;
        library.sidebarGate = Completer()
          ..future.ignore()
          ..completeError(StateError('not read'));
        library.renameFolder('money', 'Cash');
        settle(async);
        expect(library.sidebarReads, 2);
        expect(bloc.state, same(shown));

        library.sidebarGate = null;
        library.renameFolder('week', 'Week one');
        settle(async);
        expect(_tree(bloc).first, 'Cash 1');
      });
    });

    test('that a newer one has overtaken by failing is an answer', () {
      withFolders((async, bloc) {
        final gate = library.sidebarGate = Completer();
        library.renameFolder('money', 'Cash');
        settle(async);
        library.sidebarGate = Completer()
          ..future.ignore()
          ..completeError(StateError('not read'));
        library.renameFolder('money', 'Coins');
        settle(async);
        expect(library.sidebarReads, 3);
        expect(_tree(bloc).first, 'Money 1');

        gate.complete();
        settle(async);
        expect(_tree(bloc).first, 'Cash 1');
      });
    });

    test('that fails, the first one too, is made up for as the next folder is '
        'picked, and then no pick reads', () {
      fakeAsync((async) {
        library.sidebarGate = Completer()
          ..future.ignore()
          ..completeError(StateError('not read'));
        final bloc = newBloc()
          ..add(const SelectSidebarFolder(null))
          ..add(const LoadSidebarFolders());
        settle(async);
        expect(bloc.state, const SidebarFoldersInitial());
        library.sidebarGate = null;
        bloc.add(const SelectSidebarFolder('winter'));
        settle(async);
        expect(library.sidebarReads, 2);
        expect(_tree(bloc), ['Money 1', 'Training 47', '  Winter block 2']);
        expect(_loaded(bloc).unfolded, {'training'});

        bloc.add(const SelectSidebarFolder('money'));
        settle(async);
        expect(library.sidebarReads, 2);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('that is still out when the bloc is closed says nothing', () {
      fakeAsync((async) {
        final gate = library.sidebarGate = Completer();
        final bloc = newBloc()..add(const LoadSidebarFolders());
        settle(async);
        library.renameFolder('money', 'Cash');
        unawaited(bloc.close());
        gate.complete();
        settle(async);
        expect(library.sidebarReads, 1);
        expect(bloc.state, const SidebarFoldersInitial());
      });
    });

    test('of all is what a merge that moves, renames and deletes at once ends '
        'in, in whatever order it says so', () {
      for (final isBackward in [false, true]) {
        library = NotesLibrary();
        withFolders((async, bloc) {
          bloc.add(const FoldSidebarFolder('training', isUnfolded: true));
          final announced = <void Function()>[
            () => library.moveFolder('winter', to: 'money'),
            () => library.partnerTakesBack('training'),
            () => library.renameFolder('week', 'First'),
            () => library.moveFolder('week', to: null),
            () => library.removeNote('w1'),
          ];
          for (final announce in isBackward ? announced.reversed : announced) {
            announce();
          }
          settle(async);
          expect(_tree(bloc), ['First 1', 'Money 1', '  Winter block 0']);
          expect(_loaded(bloc).unfolded, isEmpty, reason: 'Training is gone');

          final fresh = newBloc()..add(const LoadSidebarFolders());
          settle(async);
          expect(bloc.state, fresh.state);
          unawaited(fresh.close());
        });
      }
    });
  });

  test('the partner\'s folders are a group of their own, in the order Root\'s '
      'list has them, that comes and goes', () {
    withFolders((async, bloc) {
      expect(_loaded(bloc).partners, isEmpty);

      library
        ..addFolder('z', 'Zumba', fromPartner: true)
        ..addFolder('y', 'yoga', fromPartner: true)
        ..addFolder('x', 'Sunday', parentId: 'y', fromPartner: true)
        ..addFolder('w', 'Deep', parentId: 'x', fromPartner: true)
        ..addNote('h1', 'Her note', folderId: 'w', fromPartner: true)
        ..shareFactsMoved();
      settle(async);
      expect(_tree(bloc), ['Money 1', 'Training 47', '  Winter block 2']);
      final partners = _loaded(bloc).partners;
      expect(_lines(partners), ['yoga 1', '  Sunday 1', 'Zumba 0']);
      expect(partners.first.fromPartner, isTrue);
      expect(partners.first.subfolders.single.fromPartner, isTrue);

      library
        ..partnerTakesBack('z')
        ..partnerTakesBack('w')
        ..partnerTakesBack('x')
        ..partnerTakesBack('y');
      settle(async);
      expect(_loaded(bloc).partners, isEmpty);
    });
  });

  group('folding', () {
    test('is kept over a read, and forgotten of a folder that is gone', () {
      withFolders((async, bloc) {
        bloc.add(const FoldSidebarFolder('training', isUnfolded: true));
        async.flushMicrotasks();
        expect(_loaded(bloc).unfolded, {'training'});
        expect(library.sidebarReads, 1);

        library.renameFolder('training', 'Archive');
        settle(async);
        expect(_loaded(bloc).unfolded, {'training'});

        library.folderStorage.deleteFolder('training');
        settle(async);
        expect(_loaded(bloc).unfolded, isEmpty);
        library
          ..addFolder('training', 'Training')
          ..addFolder('winter', 'Winter block', parentId: 'training')
          ..renameFolder('training', 'Training');
        settle(async);
        expect(_loaded(bloc).unfolded, isEmpty);
      });
    });

    test('of the folder over the selected one is undone as that one is '
        'selected, and then let be', () {
      withFolders((async, bloc) {
        bloc.add(const SelectSidebarFolder('winter'));
        async.flushMicrotasks();
        expect(_loaded(bloc).unfolded, {'training'});

        bloc.add(const FoldSidebarFolder('training', isUnfolded: false));
        library.renameFolder('winter', 'Winter');
        settle(async);
        expect(_loaded(bloc).unfolded, isEmpty);

        bloc
          ..add(const SelectSidebarFolder('money'))
          ..add(const SelectSidebarFolder('winter'));
        async.flushMicrotasks();
        expect(_loaded(bloc).unfolded, {'training'});
      });
    });

    test('is undone too where the selection is known before the folders, and '
        'where a move puts the selected one into another', () {
      fakeAsync((async) {
        final bloc = newBloc()
          ..add(const SelectSidebarFolder('winter'))
          ..add(const LoadSidebarFolders());
        settle(async);
        expect(_loaded(bloc).unfolded, {'training'});

        library.moveFolder('winter', to: 'money');
        settle(async);
        expect(_loaded(bloc).unfolded, {'training', 'money'});
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('is not touched by a selected top folder, nor by one the sidebar does '
        'not list', () {
      withFolders((async, bloc) {
        bloc
          ..add(const SelectSidebarFolder('training'))
          ..add(const SelectSidebarFolder('week'))
          ..add(const SelectSidebarFolder(null));
        async.flushMicrotasks();
        expect(_loaded(bloc).unfolded, isEmpty);
      });
    });
  });
}

SidebarFoldersLoaded _loaded(SidebarFoldersBloc bloc) =>
    bloc.state as SidebarFoldersLoaded;

/// The person's own folders as lines, each its name and its count, a
/// subfolder further in.
List<String> _tree(SidebarFoldersBloc bloc) => _lines(_loaded(bloc).own);

List<String> _lines(List<SidebarFolder> tops) => [
  for (final top in tops) ...[
    '${top.name} ${top.noteCount}',
    for (final folder in top.subfolders) '  ${folder.name} ${folder.noteCount}',
  ],
];
