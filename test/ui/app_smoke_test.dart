import 'package:chromatile/app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('smoke screen shows the title on bgDeep', (tester) async {
    await tester.pumpWidget(const ChromatileApp());

    expect(find.text('Chromatile'), findsOneWidget);
    final box = tester.widget<ColoredBox>(find.byType(ColoredBox).first);
    expect(box.color, const Color(0xFF0A0718));
  });
}
