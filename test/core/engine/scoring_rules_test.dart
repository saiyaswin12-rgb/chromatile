// S05: ScoreCalculator (§2.5), StreakTracker (§2.7), PrismMeter (§2.4 step
// 10) and PrismPiece.colorFor (§2.6) as units.
import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

void main() {
  const scorer = ScoreCalculator();

  group('ScoreCalculator §2.5', () {
    test('placement: +1 per cell, nothing else', () {
      final s = scorer.score(cellsPlaced: 5);
      expect(s.total, 5);
      expect(s.placement, 5);
      expect(s.multiplier, 1);
    });

    // Every row of the line-base table, all lines at purity ≤ 4 (factor 1).
    const baseTable = {
      1: 80,
      2: 200,
      3: 360,
      4: 560,
      5: 800,
      6: 1100,
      7: 1400,
      8: 1700,
      10: 2300,
    };
    for (final MapEntry(key: n, value: base) in baseTable.entries) {
      test('line base for n = $n is $base', () {
        final s = scorer.score(cellsPlaced: 0, linePurities: List.filled(n, 3));
        expect(s.total, base);
        expect(s.lines, closeTo(base, 1e-9));
      });
    }

    // Every purity factor on a single line (base 80).
    const purityTable = {
      0: 80,
      1: 80,
      2: 80,
      3: 80,
      4: 80,
      5: 100,
      6: 120,
      7: 160,
      8: 320,
    };
    for (final MapEntry(key: p, value: points) in purityTable.entries) {
      test('one line at purity $p scores $points', () {
        expect(scorer.score(cellsPlaced: 0, linePurities: [p]).total, points);
      });
    }

    test('multi-line clear with a different purity per line', () {
      // n = 3: base 360, 120 per line × factors 1, 2, 4.
      final s = scorer.score(cellsPlaced: 0, linePurities: [4, 7, 8]);
      expect(s.linePoints, [120, 240, 480]);
      expect(s.total, 840);
    });

    test('6 lines at purity 5 have no floating-point drift', () {
      // 1100 / 6 × 1.25 per line → exactly 1375 in total.
      final s = scorer.score(cellsPlaced: 0, linePurities: List.filled(6, 5));
      expect(s.total, 1375);
    });

    test('the total is floored once, at the end', () {
      // n = 6: 1100/6 × (2 + 5 × 1) = 1283.33… → 1283.
      final s = scorer.score(cellsPlaced: 0, linePurities: [7, 4, 4, 4, 4, 4]);
      expect(s.total, 1283);
      // × 1.5 (streak 1) = 1925 exactly; flooring per line would lose it.
      final s2 = scorer.score(
        cellsPlaced: 0,
        linePurities: [7, 4, 4, 4, 4, 4],
        streak: 1,
      );
      expect(s2.total, 1925);
    });

    test('gem burst: +150 × (1 + 0.5 × (d − 1)) plus +5 per removed cell', () {
      expect(scorer.score(cellsPlaced: 0, burstDepths: [1]).total, 150);
      expect(scorer.score(cellsPlaced: 0, burstDepths: [2]).total, 225);
      expect(scorer.score(cellsPlaced: 0, burstDepths: [1, 2, 3]).total, 675);
      final s = scorer.score(
        cellsPlaced: 0,
        burstDepths: [1, 1, 2],
        cellsClearedByBursts: 11,
      );
      expect(s.bursts, 525);
      expect(s.burstCells, 55);
      expect(s.total, 580);
    });

    test('Pristine adds 1000', () {
      final s = scorer.score(cellsPlaced: 2, linePurities: [8], pristine: true);
      expect(s.pristine, 1000);
      expect(s.total, 2 + 320 + 1000);
    });

    test('streak multiplier table [1, 1.5, 2, 2.5, 3, 4], capped at 5', () {
      const expected = [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 4.0, 4.0];
      for (var streak = 0; streak < expected.length; streak++) {
        final s = scorer.score(
          cellsPlaced: 3,
          linePurities: [4],
          streak: streak,
        );
        expect(s.multiplier, expected[streak], reason: 'streak $streak');
        // Placement points are never multiplied.
        expect(s.total, 3 + (80 * expected[streak]).floor());
      }
    });

    test('the multiplier covers lines, bursts, burst cells and Pristine', () {
      final s = scorer.score(
        cellsPlaced: 4,
        linePurities: [5, 5],
        burstDepths: [1],
        cellsClearedByBursts: 3,
        pristine: true,
        streak: 3,
      );
      // (250 + 150 + 15 + 1000) × 2.5 = 3537.5 → 3537, + 4 placement.
      expect(s.total, 3541);
    });

    test('a config override changes the result', () {
      final custom = ScoreCalculator(
        const GameConfig().copyWith(pristineBonus: 500),
      );
      expect(custom.score(cellsPlaced: 0, pristine: true).total, 500);
    });
  });

  group('StreakTracker §2.7', () {
    const tracker = StreakTracker();

    test('a clear adds 1 to the streak and resets miss', () {
      expect(tracker.update(streak: 2, miss: 1, cleared: true), (
        streak: 3,
        miss: 0,
      ));
    });

    test('one miss keeps the streak', () {
      expect(tracker.update(streak: 4, miss: 0, cleared: false), (
        streak: 4,
        miss: 1,
      ));
    });

    test('the second miss in a row resets streak and miss', () {
      var s = tracker.update(streak: 4, miss: 0, cleared: false);
      s = tracker.update(streak: s.streak, miss: s.miss, cleared: false);
      expect(s, (streak: 0, miss: 0));
    });

    test('miss, clear, miss does not reset', () {
      var s = tracker.update(streak: 2, miss: 0, cleared: false);
      s = tracker.update(streak: s.streak, miss: s.miss, cleared: true);
      s = tracker.update(streak: s.streak, miss: s.miss, cleared: false);
      expect(s, (streak: 3, miss: 1));
    });
  });

  group('PrismMeter §2.4 step 10', () {
    const meter = PrismMeter();

    test('charge sources add up', () {
      int charge(int prism, int bursts, int lines) => meter.chargeFor(
        prismLines: prism,
        gemsBurst: bursts,
        linesCleared: lines,
      );
      expect(charge(0, 0, 0), 0);
      expect(charge(0, 0, 2), 0);
      expect(charge(2, 0, 2), 2, reason: '+1 per Prism line');
      expect(charge(0, 3, 1), 1, reason: '+1 for any burst, not per gem');
      expect(charge(0, 0, 3), 1, reason: '+1 for 3+ lines');
      expect(charge(1, 1, 3), 3, reason: 'all three sources');
    });

    test('reaching 3 sets prismPending and subtracts 3', () {
      expect(meter.apply(meter: 1, prismPending: false, charge: 2), (
        meter: 0,
        prismPending: true,
        filled: true,
      ));
    });

    test('charge beyond 3 carries over', () {
      expect(meter.apply(meter: 2, prismPending: false, charge: 2), (
        meter: 1,
        prismPending: true,
        filled: true,
      ));
    });

    test('below 3 only accumulates', () {
      expect(meter.apply(meter: 0, prismPending: false, charge: 2), (
        meter: 2,
        prismPending: false,
        filled: false,
      ));
    });

    test('while a Prism Piece is pending the charge is held (D019)', () {
      final held = meter.apply(meter: 1, prismPending: true, charge: 3);
      expect(held, (meter: 4, prismPending: true, filled: false));
      // After the deal consumed the pending piece, the held charge fills.
      expect(meter.apply(meter: held.meter, prismPending: false, charge: 0), (
        meter: 1,
        prismPending: true,
        filled: true,
      ));
    });
  });

  group('PrismPiece.colorFor §2.6', () {
    List<Cell> row(String ascii) =>
        BoardState.fromAscii(ascii.padRight(64, '.')).row(0);

    test('takes the majority color', () {
      expect(PrismPiece.colorFor(row('TTOTA...')), ChromaColor.tide);
    });

    test('ties break by enum order', () {
      expect(PrismPiece.colorFor(row('TTAA....')), ChromaColor.amber);
      expect(PrismPiece.colorFor(row('OOVV.RR.')), ChromaColor.ember);
    });

    test('gems count by their color; ice and stone count for none', () {
      final board = BoardState.fromAscii(
        'ooIISA..'
        'oo......'
        '${'.' * 48}',
      );
      expect(PrismPiece.colorFor(board.row(0)), ChromaColor.orchid);
    });

    test('an uncolored row falls back to ember', () {
      expect(PrismPiece.colorFor(row('........')), ChromaColor.ember);
      expect(PrismPiece.colorFor(row('IIS.s...')), ChromaColor.ember);
    });
  });
}
