import 'dart:ui' as ui;

import 'package:chromatile/debug/scenes/ui_kit_gallery.dart';
import 'package:chromatile/theme/tokens.dart';
import 'package:chromatile/ui/kit/chroma_icon.dart';
import 'package:chromatile/ui/kit/coin_counter.dart';
import 'package:chromatile/ui/kit/glass_button.dart';
import 'package:chromatile/ui/kit/glass_slider.dart';
import 'package:chromatile/ui/kit/glass_toggle.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'real_fonts.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: Center(child: child),
  ),
);

void main() {
  setUpAll(loadRealFonts);

  group('GlassButton (§6.1)', () {
    testWidgets('taps, sinks 3 dp while pressed and springs back', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(GlassButton(label: 'PLAY', onTap: () => taps++)),
      );
      final restY = tester.getTopLeft(find.text('PLAY')).dy;
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('PLAY')),
      );
      // One frame starts the press animation's clock, the next advances it
      // past its 80 ms.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final pressedY = tester.getTopLeft(find.text('PLAY')).dy;
      expect(pressedY - restY, closeTo(Tokens.buttonPressDepth, 0.3));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.getTopLeft(find.text('PLAY')).dy, closeTo(restY, 0.01));
    });

    testWidgets('a disabled button ignores taps and does not sink', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const GlassButton(label: 'Daily')));
      final restY = tester.getTopLeft(find.text('Daily')).dy;
      await tester.tap(find.text('Daily'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getTopLeft(find.text('Daily')).dy, restY);
    });
  });

  testWidgets('GlassToggle flips, and does nothing when disabled', (
    tester,
  ) async {
    bool? got;
    await tester.pumpWidget(
      _host(GlassToggle(value: false, onChanged: (v) => got = v)),
    );
    await tester.tap(find.byType(GlassToggle));
    expect(got, isTrue);
    got = null;
    await tester.pumpWidget(
      _host(const GlassToggle(value: false, onChanged: null)),
    );
    await tester.tap(find.byType(GlassToggle));
    expect(got, isNull);
  });

  testWidgets('GlassSlider sets its value by tap and drag', (tester) async {
    var value = 0.0;
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: GlassSlider(value: value, onChanged: (v) => value = v),
        ),
      ),
    );
    final box = tester.getRect(find.byType(GlassSlider));
    await tester.tapAt(Offset(box.right - 2, box.center.dy));
    expect(value, closeTo(1, 0.02));
    await tester.tapAt(Offset(box.center.dx, box.center.dy));
    expect(value, closeTo(0.5, 0.02));
  });

  testWidgets('CoinCounter shows fixed-width grouped digits', (tester) async {
    await tester.pumpWidget(_host(const CoinCounter(coins: 1234567)));
    expect(
      tester.widget<Semantics>(find.byType(Semantics).first).properties.label,
      '1234567 coins',
    );
    for (final ch in '1,234,567'.split('')) {
      expect(find.text(ch), findsWidgets);
    }
    await tester.pumpWidget(const SizedBox());
  });

  test('every ChromaIcon kind paints', () {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final kind in ChromaIconKind.values) {
      ChromaIconPainter(
        kind,
        Tokens.textHigh,
      ).paint(canvas, const Size(24, 24));
    }
    recorder.endRecording().dispose();
  });

  testWidgets('the ui_kit_gallery fits 360×800 with the real fonts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(data: MediaQueryData(), child: UiKitGalleryScene()),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
