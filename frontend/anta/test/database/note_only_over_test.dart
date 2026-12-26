import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/note_storage_service.dart';

import 'support/db_test_support.dart';

/// Guards the condition a late write is made under: nobody is left at the
/// page to notice a conflict, so the row takes the text only while it still
/// holds what the text was based on.
void main() {
  late AppDatabase db;
  late NoteStorageService notes;
  late String id;

  setUp(() async {
    db = await openTestDatabase();
    notes = NoteStorageService(repository: NoteRepository(database: db));
    final folder = await db.folderDao.createFolder(name: 'Training');
    final note = await notes.createNote(
      folderId: folder.id,
      title: 'Log',
      content: 'alpha',
    );
    id = note.id;
  });
  tearDown(() async => db.close());

  Future<String?> body() async =>
      (await notes.loadNoteWithContent(id))?.content;

  test('a row that still holds the title and the text is written', () async {
    final written = await notes.updateNote(
      noteId: id,
      content: 'alpha typed',
      onlyOver: (title: 'Log', content: 'alpha'),
    );
    expect(written, isNotNull);
    expect(await body(), 'alpha typed');
  });

  test('one that holds another text or title is not', () async {
    for (final other in const [
      (title: 'Log', content: 'alph'),
      (title: 'log', content: 'alpha'),
    ]) {
      final written = await notes.updateNote(
        noteId: id,
        title: 'Typed',
        content: 'alpha typed',
        onlyOver: other,
      );
      expect(written, isNull, reason: '$other');
    }
    final row = await notes.loadNoteWithContent(id);
    expect(row!.content, 'alpha');
    expect(row.metadata.title, 'Log');
  });
}
