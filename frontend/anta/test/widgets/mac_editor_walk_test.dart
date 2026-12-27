import 'support/editor_walk.dart';

void main() => editorWalks({
  // Each lost a text, or ended on an error, before the page and the writer
  // behind it heard of a merge as they do now.
  for (final seed in const [82, 84, 89, 150])
    'everyday $seed': stepsOf(seed, everyday),
  for (final seed in const [1, 2]) 'conflicts $seed': stepsOf(seed, conflicts),
});
