import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/widgets/pill_row.dart';

void main() {
  Widget row(String selected, ValueChanged<String> onSelected) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: PillRow<String>(
                values: const ['All videos', 'Pick videos'],
                selected: selected,
                label: (v) => v,
                onSelected: onSelected,
              ),
            ),
          ),
        ),
      );

  double pillX(WidgetTester tester) => tester
      .getTopLeft(find.descendant(of: find.byType(AnimatedAlign), matching: find.byType(DecoratedBox)))
      .dx;

  testWidgets('the coloured pill slides to the chosen one', (tester) async {
    await tester.pumpWidget(row('All videos', (_) {}));
    final start = pillX(tester);

    await tester.pumpWidget(row('Pick videos', (_) {}));
    await tester.pump(const Duration(milliseconds: 100));
    final halfway = pillX(tester);
    await tester.pumpAndSettle();
    final end = pillX(tester);

    expect(halfway, greaterThan(start));
    expect(halfway, lessThan(end));
    expect(end, greaterThan(tester.getCenter(find.byType(PillRow<String>)).dx - 1));
  });

  testWidgets('a pill dips under the finger, also one that will not become the chosen one', (tester) async {
    String? tapped;
    await tester.pumpWidget(row('All videos', (v) => tapped = v));

    double labelScale() => tester
        .widget<AnimatedScale>(
          find.ancestor(of: find.text('Pick videos'), matching: find.byType(AnimatedScale)),
        )
        .scale;

    final finger = await tester.startGesture(tester.getCenter(find.text('Pick videos')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(labelScale(), lessThan(1));

    await finger.up();
    await tester.pumpAndSettle();
    expect(labelScale(), 1);
    expect(tapped, 'Pick videos');
  });
}
