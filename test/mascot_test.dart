import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/mascot.dart';
import 'package:saku/onboarding.dart';
import 'package:saku/saku_channel.dart';
import 'package:saku/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late final lipat = find.bySemanticsLabel('Sapa Lipat');
  final back = find
      .descendant(of: find.byType(Mascot), matching: find.byType(Image))
      .first;

  for (final reduced in [false, true]) {
    testWidgets('Sapaan awal tanpa suara, kurangi gerakan: $reduced', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      var plays = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        SakuChannel.folder,
        (_) async => false,
      );
      messenger.setMockMethodCallHandler(SakuChannel.apps, (call) async {
        if (call.method == 'lipatVoice') {
          plays++;
          return null;
        }
        return <String>[];
      });
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: OnboardingGate(store: SakuStore(), onDone: (_) {}),
          ),
        ),
      );
      final rest = tester.getCenter(find.byType(Mascot)).dy;

      Future<void> checkGreeting() async {
        await tester.pump(const Duration(milliseconds: 225));
        expect(
          tester.getCenter(back).dy,
          reduced ? closeTo(rest, .01) : lessThan(rest - 4),
        );
        await tester.pumpAndSettle();
        expect(tester.getCenter(back).dy, closeTo(rest, .01));
      }

      await checkGreeting();
      expect(plays, 0);
      await tester.tap(find.byTooltip('Putar suara Lipat'));
      await tester.pump();
      await checkGreeting();
      expect(plays, 1);
    });
  }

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
