import 'support/editor_walk.dart';

/// The phone's, in a file of their own: the editor's package settles its
/// platform once a process.
void main() => editorWalks(isPhone: true, {
  for (final seed in const [1, 2]) 'everyday $seed': stepsOf(seed, everyday),
  // The first ended on the caret of a page that had gone.
  for (final seed in const [62, 1]) 'conflicts $seed': stepsOf(seed, conflicts),
});
