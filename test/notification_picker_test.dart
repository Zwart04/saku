import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/onboarding.dart';
import 'package:saku/saku_channel.dart';
import 'package:saku/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const wallet = MethodChannel('saku/wallet');
  const apps = [
    {'package': 'com.bca', 'label': 'Bank'},
    {'package': 'com.gojek.gopay', 'label': 'GoPay'},
    {'package': 'id.dana', 'label': ''},
    {'package': 'com.bca.copy', 'label': 'BCA mobile'},
    {'package': 'ID.DANA', 'label': 'DANA'},
    {'package': 'other.app', 'label': 'GoPay'},
    {'package': '*', 'label': 'All'},
    {'package': '', 'label': ''},
  ];
  const detected = ['com.bca', 'com.gojek.gopay', 'id.dana'];
  late List<String> saved;
  late List<String> icons;
  late List<String> unexpected;

  setUp(() {
    saved = [];
    icons = [];
    unexpected = [];
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SakuChannel.apps, (call) async {
      switch (call.method) {
        case 'getWhitelist':
          return saved;
        case 'notifAccess':
          return false;
        case 'list':
          return apps;
        default:
          unexpected.add(call.method);
          return false;
      }
    });
    messenger.setMockMethodCallHandler(SakuChannel.folder, (_) async => false);
    messenger.setMockMethodCallHandler(wallet, (call) async {
      final package = call.arguments as String;
      icons.add(package);
      if (package == 'com.bca') {
        return base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        );
      }
      throw PlatformException(code: 'missing');
    });
  });

  Future<void> showSetup(
    WidgetTester tester,
    ValueChanged<List<String>> done,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingGate(store: SakuStore(), onDone: done),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'first setup proposes exact installed IDs only, pending consent',
    (tester) async {
      List<String>? result;
      await showSetup(tester, (selection) => result = selection);
      expect(
        find.textContaining('Dipilih otomatis: Bank, GoPay, id.dana'),
        findsOneWidget,
      );
      expect(result, isNull);
      expect(unexpected, isEmpty);
      expect(icons, isEmpty);
      await tap(tester, 'Mulai dengan 3 aplikasi');
      expect(result, unorderedEquals(detected));
    },
  );

  testWidgets('clearing suggestions survives reopening and setup completion', (
    tester,
  ) async {
    List<String>? result;
    await showSetup(tester, (selection) => result = selection);
    await tap(tester, 'Pilih aplikasi');
    await tap(tester, 'Kosongkan');
    await tap(tester, 'Matikan pembacaan');
    await tap(tester, 'Pilih aplikasi');
    await tap(tester, 'Matikan pembacaan');
    await tap(tester, 'Jelajahi tanpa folder');
    expect(result, isEmpty);
    expect(unexpected, isEmpty);
  });

  testWidgets(
    'detection is explicit and additive, individual opt-out retained',
    (tester) async {
      saved = ['other.app'];
      List<String>? result;
      await showSetup(tester, (selection) => result = selection);
      await tap(tester, 'Pilih aplikasi');
      expect(find.text('Simpan pilihan (1)'), findsOneWidget);
      await tap(tester, 'Tambahkan 3 aplikasi keuangan terdeteksi');
      await tap(tester, 'com.bca');
      await tap(tester, 'Simpan pilihan (3)');
      await tap(tester, 'Jelajahi tanpa folder');
      expect(
        result,
        unorderedEquals(['other.app', 'com.gojek.gopay', 'id.dana']),
      );
    },
  );

  testWidgets('search binds icon to package and falls back when unavailable', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: NotificationAppPicker(initial: ['com.bca'])),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'com.bca.copy');
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(find.text('B'), findsOneWidget);
    expect(icons, contains('com.bca.copy'));
  });
}
