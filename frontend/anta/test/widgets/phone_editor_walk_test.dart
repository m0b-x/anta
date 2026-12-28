import 'support/editor_walk.dart';

/// The phone's, in a file of their own: the editor's package settles its
/// platform once a process.
void main() => editorWalks(
  isPhone: true,
  kept: keptWalks('phone'),
  seeds: {
    for (final seed in const [1, 2]) 'everyday $seed': stepsOf(seed, everyday),
    for (final seed in const [1, 2])
      'conflicts $seed': stepsOf(seed, conflicts),
    for (final seed in const [1, 2]) 'covers $seed': stepsOf(seed, covers),
  },
);
