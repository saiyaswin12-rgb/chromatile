// Spec conformance (BUILD_PLAN §0.4 rule 3, P0.6): asserts that the single
// sources of spec values match the tables in BUILD_PLAN.md.
//   §2 gameplay      → lib/core/config/game_config.dart        (filled in S05)
//   §3 tokens        → lib/theme/tokens.dart                   (filled in S07)
//   §4 motion        → lib/theme/motion.dart                   (filled in S07)
//   §7 monetization  → lib/services/monetization_config.dart   (filled in S45)
// If a test here fails because code changed, the code is wrong. If the spec
// changed, update this test and DECISIONS.md together.
import 'package:test/test.dart';

void main() {
  group('§2 gameplay', () {
    test(
      'GameConfig matches §2',
      () {},
      skip: 'Filled in S05 (GameConfig, P1.6)',
    );
  });

  group('§3 tokens', () {
    test(
      'Tokens match §3.2 surfaces and §3.3 chroma palette',
      () {},
      skip: 'Filled in S07 (tokens.dart, P2.1)',
    );
  });

  group('§4 motion', () {
    test(
      'Motion matches §4 timings',
      () {},
      skip: 'Filled in S07 (motion.dart, P2.1)',
    );
  });

  group('§7 monetization', () {
    test(
      'MonetizationConfig matches §7',
      () {},
      skip: 'Filled in S45 (monetization_config.dart, P9.1)',
    );
  });
}
