import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/app.dart';
import 'package:saku/saku_channel.dart';
import 'package:saku/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final all in [false, true]) {
    testWidgets(
      'gagal tulis lalu kirim ulang tanpa duplikat, semua aplikasi: $all',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'onboarded': true,
          'auto_add': true,
        });
        final messenger = tester.binding.defaultBinaryMessenger;
        final files = <String, String>{};
        var writable = false;
        late MockStreamHandlerEventSink stream;
        final receipts = <String>[];
        final alerts = <Map>[];
        messenger.setMockStreamHandler(
          SakuChannel.notifStream,
          MockStreamHandler.inline(onListen: (_, sink) {
            stream = sink;
          }),
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('saku/ai'),
          (_) async => throw PlatformException(code: 'unavailable'),
        );
        messenger.setMockMethodCallHandler(
          SakuChannel.widget,
          (_) async => null,
        );
        messenger.setMockMethodCallHandler(SakuChannel.folder, (call) async {
          if (call.method == 'ready' || call.method == 'ensure') return true;
          final name = call.arguments['name'] as String;
          if (call.method == 'read') return files[name] ?? '[]';
          if (!writable) return false;
          files[name] = call.arguments['content'];
          return true;
        });
        messenger.setMockMethodCallHandler(SakuChannel.apps, (call) async {
          if (call.method == 'getWhitelist')
            return [all ? '*' : 'com.jago.digitalBanking'];
          if (call.method == 'receipt') {
            alerts.add(call.arguments);
            receipts.add(call.arguments['id']);
            return null;
          }
          if (call.method == 'ack') {
            receipts.add(call.arguments as String);
            return null;
          }
          return true;
        });
        final store = SakuStore();
        await tester.pumpWidget(
          MaterialApp(
            home: SakuRoot(store: store, repo: SakuRepo(store)),
          ),
        );
        await tester.pumpAndSettle();
        const event = {
          'receipt': 'one',
          'key': 'bank',
          'package': 'com.jago.digitalBanking',
          'timestamp': 1700000000000,
          'title': 'Jago',
          'text': 'Kamu telah membayar Rp18.500 ke WARUNG MAKAN SATE CAK FIK.',
        };
        stream.success(event);
        await tester.pumpAndSettle();
        expect(receipts, isEmpty);
        expect(files, isEmpty);
        writable = true;
        stream.success(event);
        stream.success(event);
        await tester.pumpAndSettle();
        expect(receipts, contains('one'));
        expect(files.keys.single, all ? 'pending.json' : 'expenses.json');
        expect(
          (jsonDecode(files.values.single) as List).single['amount'],
          18500,
        );
        stream.success({
          ...event,
          'receipt': 'two',
          'key': 'private',
          'text': 'OTP 123456 untuk transaksi Rp25.000',
        });
        await tester.pumpAndSettle();
        expect(receipts, contains('two'));
        expect(alerts.single['amount'], 18500);
        expect(alerts.single['package'], event['package']);
        expect(alerts.single['category'], 'Makanan');
        expect(alerts.single['direct'], !all);
        expect(
          (jsonDecode(files.values.single) as List).single['amount'],
          18500,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
