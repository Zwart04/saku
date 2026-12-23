import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/ai_model.dart';
import 'package:saku/onboarding.dart';
import 'package:saku/saku_channel.dart';
import 'package:saku/store.dart';
import 'package:saku/tabs.dart';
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
  late List<String> actions;
  late bool access, connected, unrestricted, status, allowPosting;

  setUp(() {
    saved = [];
    icons = [];
    unexpected = [];
    actions = [];
    access = connected = unrestricted = status = allowPosting = false;
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SakuChannel.apps, (call) async {
      switch (call.method) {
        case 'getWhitelist':
          return saved;
        case 'notifAccess':
          return access;
        case 'listenerConnected':
          return connected;
        case 'batteryUnrestricted':
          return unrestricted;
        case 'receiptsEnabled':
          return allowPosting;
        case 'statusEnabled':
          return status;
        case 'setStatusEnabled':
          final enabled = call.arguments['enabled'] as bool;
          actions.add('status:$enabled');
          if (enabled && !allowPosting) return false;
          status = enabled;
          return true;
        case 'openNotifSettings':
        case 'openBatterySettings':
        case 'pinWidget':
          actions.add(call.method);
          return call.method != 'pinWidget';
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
    await tester.pumpAndSettle();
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
      await tap(tester, 'Jelajahi tanpa folder');
      expect(find.textContaining('Mode jelajah'), findsOneWidget);
      expect(result, isNull);
      expect(find.textContaining('Belum diizinkan'), findsOneWidget);
      await tap(tester, 'Buka Saku');
      expect(actions, isEmpty);
      expect(unexpected, isEmpty);
      expect(result, unorderedEquals(detected));
    },
  );

  testWidgets(
    'folder bisa dibatalkan lalu dipilih tanpa unduhan, kartu atau izin',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var picked = false;
      List<String>? result;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SakuChannel.folder,
        (call) async => switch (call.method) {
          'name' => 'Documents/Saku',
          'pick' || 'ready' || 'ensure' => picked,
          _ => throw StateError(call.method),
        },
      );
      await showSetup(tester, (selection) => result = selection);
      await tap(tester, 'Pilih folder');
      expect(find.textContaining('Folder tidak berubah'), findsOneWidget);
      expect(result, isNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      picked = true;
      await tap(tester, 'Pilih folder');
      await tester.scrollUntilVisible(find.text('Documents/Saku'), 120);
      expect(find.text('Documents/Saku'), findsOneWidget);
      await tap(tester, 'Lanjut ke izin dan pintasan');
      expect(find.textContaining('Siap mencatat'), findsOneWidget);
      await tap(tester, 'Buka Saku');
      expect(actions, isEmpty);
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
    expect(find.textContaining('Pilih aplikasi untuk mulai'), findsOneWidget);
    await tap(tester, 'Buka Saku');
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
      await tap(tester, 'Buka Saku');
      expect(
        result,
        unorderedEquals(['other.app', 'com.gojek.gopay', 'id.dana']),
      );
    },
  );

  testWidgets('declining listener and posting still allows setup', (
    tester,
  ) async {
    saved = ['other.app'];
    List<String>? result;
    await showSetup(tester, (selection) => result = selection);
    await tap(tester, 'Jelajahi tanpa folder');
    await tap(tester, 'Pembaca notifikasi');
    expect(actions, isEmpty);
    await tap(tester, 'Nanti saja');
    expect(actions, isEmpty);
    await tap(tester, 'Pembaca notifikasi');
    await tap(tester, 'Buka setelan');
    await tap(tester, 'Tampilkan notifikasi tetap');
    expect(find.textContaining('Izinkan notifikasi Saku'), findsOneWidget);
    expect(
      tester.widgetList<Switch>(find.byType(Switch)).every((s) => !s.value),
      isTrue,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, 'Buka Saku');
    expect(actions, ['openNotifSettings', 'status:true']);
    expect(result, saved);
  });

  testWidgets('settings distinguishes access, connection and missing setup', (
    tester,
  ) async {
    access = status = allowPosting = true;
    final model = AiModel();
    addTearDown(model.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsTab(
            model: model,
            ready: false,
            autoAdd: false,
            allApps: false,
            notifOk: true,
            selected: 0,
            onAutoAdd: (_) {},
            onGuide: () => actions.add('guide'),
            onApps: () => actions.add('apps'),
            onFolder: () => actions.add('folder'),
            onTest: () {},
            onReload: () {},
            onExport: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('belum terhubung'), findsOneWidget);
    expect(find.textContaining('Pilih folder untuk menyimpan'), findsOneWidget);
    expect(find.textContaining('Pilih aplikasi untuk mulai'), findsOneWidget);
    await tap(tester, 'Pilih folder');
    await tap(tester, 'Pembaca notifikasi');
    await tap(tester, 'Aktivitas latar belakang');
    connected = unrestricted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('Akses diizinkan · terhubung'), findsOneWidget);
    expect(find.text('Baterai tidak dibatasi.'), findsOneWidget);
    await tap(tester, 'Tampilkan notifikasi tetap');
    expect(status, isFalse);
    await tap(tester, 'Tampilkan notifikasi tetap');
    expect(status, isTrue);
    await tap(tester, 'Aplikasi pilihan');
    await tap(tester, 'Tambahkan widget');
    expect(find.textContaining('Tekan lama layar utama'), findsOneWidget);
    expect(actions, [
      'folder',
      'guide',
      'openBatterySettings',
      'status:false',
      'status:true',
      'apps',
      'pinWidget',
    ]);
    expect(unexpected, isEmpty);
  });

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
