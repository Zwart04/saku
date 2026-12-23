import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/models.dart';
import 'package:saku/agent.dart';
import 'package:saku/ai_model.dart';
import 'package:saku/ocr.dart';
import 'package:saku/quick_add.dart';
import 'package:saku/review.dart';
import 'package:saku/tabs.dart';
import 'package:saku/theme.dart';

void main() {
  testWidgets('nominal struk terpilih sama dengan yang dikirim', (
    tester,
  ) async {
    List<ParsedItem>? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                saved = await showModalBottomSheet<List<ParsedItem>>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ScanConfirmSheet(
                    lines: [
                      ScannedLine.parse('Paket hemat 18000')!,
                      ScannedLine.parse('Total 18000')!,
                    ],
                  ),
                );
              },
              child: const Text('Pindai'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pindai'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catat yang dipilih'));
    await tester.pumpAndSettle();
    expect(saved!.single.amount, 18000);
    expect(saved!.single.rawSegment, 'Paket hemat 18000');
  });
  testWidgets('laporan bulan ini tidak membawa pengeluaran bulan lalu', (
    tester,
  ) async {
    final now = DateTime.now();
    Expense expense(int day) => Expense.create(
      amount: 11000,
      category: 'Makanan',
      merchant: 'Kedai',
      note: '',
      source: 'manual',
      timestamp: DateTime(now.year, now.month, day).millisecondsSinceEpoch,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardCardView(
            card: getDefaultDashboard().first,
            expenses: [expense(0), expense(1), expense(now.day + 1)],
          ),
        ),
      ),
    );
    expect(find.text('Rp11.000'), findsOneWidget);
  });
  testWidgets('chat shows current totals and sends once from compact screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(340, 690);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sent = <String>[];
    var summaries = 0;
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(
      MaterialApp(
        theme: sakuTheme(),
        darkTheme: sakuTheme(Brightness.dark),
        home: Scaffold(
          body: AgentTab(
            model: AiModel(),
            chats: const [],
            expenses: [
              Expense.create(
                amount: 15000,
                category: 'Makanan',
                merchant: 'Warung',
                note: '',
                source: 'manual',
              ),
            ],
            ready: true,
            onSend: sent.add,
            onQuickAdd: () {},
            onSettings: () {},
            onSummary: () => summaries++,
            onScan: () {},
          ),
        ),
      ),
    );
    expect(find.text('Rp15.000'), findsOneWidget);
    Color background() => tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(Scaffold),
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;
    expect(background(), Colors.white);
    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(background(), Colors.black);
    expect(
      tester.widget<Text>(find.text('Rp15.000')).style?.color,
      Colors.white,
    );
    await tester.tap(find.bySemanticsLabel('Sapa Lipat'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(summaries, 0);
    await tester.tap(find.text('Rp15.000'));
    expect(summaries, 1);
    expect(find.text('Warung'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.arrow_upward_rounded),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Rekap minggu ini'));
    await tester.enterText(find.byType(TextField), ' kopi 12k ');
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(background(), Colors.white);
    await tester.tap(find.byTooltip('Kirim'));
    await tester.tap(find.byTooltip('Kirim'));
    expect(sent, ['Rekap minggu ini', 'kopi 12k']);
  });

  testWidgets('draft is not recorded before explicit confirmation', (
    tester,
  ) async {
    final p = PendingExpense.create(
      amount: 25000,
      merchant: 'Kedai Kopi',
      category: 'Makanan',
      rawText: 'QRIS',
      source: 'notification',
    );
    var accepted = 0;
    PendingExpense? edited;
    await tester.pumpWidget(
      MaterialApp(
        theme: sakuTheme(),
        home: Scaffold(
          body: ConfirmTab(
            pendings: [p],
            notifOk: true,
            status: '',
            onAccept: (_) => accepted++,
            onReject: (_) {},
            onEdit: (draft) => edited = draft,
            onAcceptAll: () => accepted++,
            onOpenSettings: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Makanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Belanja'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(edited?.category, 'Belanja');
    expect(edited?.amount, 25000);
    expect(accepted, 0);
    await tester.tap(find.textContaining('Konfirmasi semua'));
    await tester.pumpAndSettle();
    expect(accepted, 0);
    await tester.tap(find.text('Konfirmasi'));
    await tester.pumpAndSettle();
    expect(accepted, 1);
  });
}
