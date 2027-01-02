import 'support/editor_walk.dart';

void main() => editorWalks(
  kept: keptWalks('mac'),
  seeds: {
    for (final seed in const [1, 2]) 'everyday $seed': stepsOf(seed, everyday),
    for (final seed in const [1, 2])
      'conflicts $seed': stepsOf(seed, conflicts),
    for (final seed in const [1, 2]) 'covers $seed': stepsOf(seed, covers),
  },
);
