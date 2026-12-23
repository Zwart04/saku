import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/mascot.dart';

void main() {
  late final lipat = find.bySemanticsLabel('Sapa Lipat');
  final back = find
      .descendant(of: find.byType(Mascot), matching: find.byType(Image))
      .first;

  testWidgets('Lipat mengikuti jari tanpa menghalangi gulir', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(height: 200),
              Mascot(size: 100),
              SizedBox(height: 900),
            ],
          ),
        ),
      ),
    );
    final origin = tester.getCenter(lipat);
    final touch = await tester.startGesture(origin);
    await touch.moveBy(const Offset(35, 0));
    await tester.pump();
    expect(tester.getCenter(back).dx, greaterThan(origin.dx));
    await touch.moveBy(const Offset(0, -40));
    await touch.moveBy(const Offset(0, -50));
    await tester.pump();
    expect(tester.getCenter(lipat).dy, lessThan(origin.dy));
    await touch.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(back).dx, closeTo(origin.dx, .01));
  });

  testWidgets('Lipat melompat saat disapa kecuali jika gerakan dibatasi', (
    tester,
  ) async {
    Widget scene(bool reduced) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Center(child: Mascot(size: 100)),
      ),
    );
    await tester.pumpWidget(scene(false));
    final rest = tester.getCenter(back);
    await tester.tap(lipat);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 225));
    expect(tester.getCenter(back).dy, lessThan(rest.dy));

    await tester.pumpWidget(scene(true));
    await tester.tap(lipat);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 225));
    expect(tester.getCenter(back).dy, closeTo(rest.dy, .01));
    await tester.pump(const Duration(seconds: 4));
    expect(tester.binding.transientCallbackCount, 0);
  });
}
