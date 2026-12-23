import 'package:flutter_test/flutter_test.dart';

import 'package:saku/agent.dart';
import 'package:saku/models.dart';
import 'package:saku/ocr.dart';

void main() {
  group('parseAmountOf', () {
    test('satuan ribu/rb/k/jt', () {
      expect(MoneyAgent.parseAmountOf('makan bakso 25 ribu'), 25000);
      expect(MoneyAgent.parseAmountOf('grab 30k'), 30000);
      expect(MoneyAgent.parseAmountOf('pelihara kucing 2 jt'), 2000000);
      expect(MoneyAgent.parseAmountOf('topup 100rb'), 100000);
    });

    test('desimal rupiah dan pecahan satuan', () {
      expect(MoneyAgent.parseAmountOf('Rp. 1.200.000,00'), 1200000);
      expect(MoneyAgent.parseAmountOf('IDR 15,500.00'), 15500);
      expect(MoneyAgent.parseAmountOf('Rp50'), 50);
      expect(MoneyAgent.parseAmountOf('kopi 12,5rb'), 12500);
      expect(MoneyAgent.parseAmountOf('sewa 1.25 jt'), 1250000);
    });

    test('angka polos', () {
      expect(MoneyAgent.parseAmountOf('nescafe 13900'), 13900);
      expect(MoneyAgent.parseAmountOf('Rp25.000'), 25000);
      expect(
        MoneyAgent.parseAmountOf('kamu menerima rp10.000 dari gopay'),
        10000,
      );
    });
  });

  group('parseExpenseItems (multi-item)', () {
    test('koma desimal bukan pemisah item', () {
      final items = MoneyAgent.parseExpenseItems(
        'susu Rp12.500,00, bensin 25,5 ribu',
      );
      expect(items.map((item) => item.amount), [12500, 25500]);
    });

    test('dua item dipisah koma', () {
      final items = MoneyAgent.parseExpenseItems(
        'kopi gold 7k, nescafe ice 1 renceng 13900',
      );
      expect(items.length, 2);
      expect(items[0].amount, 7000);
      expect(items[1].amount, 13900);
    });

    test('item dipisah "terus"', () {
      final items = MoneyAgent.parseExpenseItems(
        'makan siang 15 ribu terus ojek 8k',
      );
      expect(items.length, 2);
      expect(items[0].amount, 15000);
      expect(items[1].amount, 8000);
    });
  });

  group('run', () {
    test(
      'peringkat dan total AI memakai catatan, termasuk saat seri dan kosong',
      () {
        Expense item(String category, int amount) => Expense.create(
          amount: amount,
          category: category,
          merchant: '',
          note: '',
          source: 'manual',
        );
        final data = [
          item('Belanja', 16500),
          item('Makanan', 18000),
          item('Makanan', 40000),
          item('Transportasi', 12000),
        ];
        String answer(String q) =>
            (MoneyAgent.run(q, data, []) as AgentInfo).message;
        const q = 'AI: Apa kategori pengeluaran terbesar saya bulan ini';
        expect(answer(q), contains('Makanan: Rp58.000'));
        expect(
          answer('AI: Berapa total pengeluaran saya?'),
          contains('Rp86.500'),
        );
        expect(answer('AI: total bulan ini'), contains('Rp86.500'));
        for (final text in [
          'AI: buatkan laporan sekarang',
          'Tolong tampilkan laporanku hari ini',
          'Analisis pengeluaranku bulan ini',
        ]) {
          expect(
            answer(text),
            allOf(contains('Rp86.500'), contains('Makanan: Rp58.000')),
          );
        }
        expect(
          answer('AI: buatkan laporan kemarin'),
          contains('Belum ada pengeluaran'),
        );
        expect(
          answer('AI: Bagaimana cara menabung secara rutin?'),
          allOf(contains('transfer otomatis'), isNot(contains('Rp'))),
        );
        expect(
          answer('Apa itu dana darurat?'),
          allOf(contains('mendesak'), isNot(contains('Rp'))),
        );
        expect(
          answer('AI: Bagaimana menghemat ongkos transportasi?'),
          allOf(
            contains('Rp12.000'),
            contains('angkutan umum'),
            isNot(contains('Rp58.000')),
          ),
        );
        expect(
          answer('Bagaimana cara lebih hemat saat makan siang?'),
          allOf(contains('bekal'), contains('Rp58.000')),
        );
        expect(
          answer(
            'Saya ingin menabung tapi sering beli barang impulsif. Mulai dari mana?',
          ),
          contains('daftar keinginan'),
        );
        data.add(item('Belanja', 41500));
        expect(
          answer(q),
          allOf(
            contains('Belanja'),
            contains('Makanan'),
            contains('Rp58.000 per kategori'),
          ),
        );
        data.clear();
        expect(answer(q), contains('Belum ada pengeluaran'));
      },
    );
    test('tidak menebak gaji atau saldo dari pengeluaran', () {
      for (final q in [
        'AI: Berapa sisa gaji saya?',
        'Berapa saldoku?',
        'Cek pemasukan',
      ]) {
        final reply = MoneyAgent.run(q, [], []) as AgentInfo;
        expect(
          reply.message,
          allOf(contains('belum diketahui'), isNot(contains('Rp'))),
        );
      }
    });
    test('nominal besar tidak meninggalkan satuan di nama transaksi', () {
      final result =
          MoneyAgent.run('pembelian 3000 juta', [], []) as AgentRecorded;
      expect(result.expenses.single.amount, 3000000000);
      expect(result.expenses.single.merchant, 'Pembelian');
    });
    test('pertanyaan AI tidak mencatat nominal atau mengubah laporan', () {
      for (final text in [
        'Bagaimana cara lebih hemat?',
        'Beri saran untuk gaji 5 juta',
        'Kopi 20k terlalu mahal?',
        'AI: reset dashboard',
        'AI: kopi 18 ribu',
        'Apa 100 ribu cukup untuk makan',
        'Saya mau beli sepatu 250k',
        'Sisa saldo Rp150.000',
        'Ceritakan lagi',
      ]) {
        expect(
          MoneyAgent.run(text, [], getDefaultDashboard()),
          isA<AgentQuestion>(),
          reason: text,
        );
      }
    });
    test('bulan kemarin mencakup seluruh bulan sebelumnya', () {
      final now = DateTime.now();
      final range = MoneyAgent.parseDateRange('total bulan kemarin')!;
      expect(range.$1, DateTime(now.year, now.month - 1));
      expect(range.$2, DateTime(now.year, now.month, 0));
    });
    test('struk menyimpan baris pilihan tanpa menghitung total dua kali', () {
      final lines = [
        'Kopi hemat Rp12.500',
        'Ojek 15000',
        'TOTAL Rp27.500',
        'Tunai 50000',
        'Kembalian 22500',
      ].map(ScannedLine.parse).whereType<ScannedLine>();
      final items = lines.where((l) => l.selected).map((l) => l.item).toList();
      final result =
          MoneyAgent.recordItems(items, [], source: 'scan') as AgentRecorded;
      expect(result.expenses.map((e) => e.amount), [12500, 15000]);
      expect(result.expenses.first.source, 'scan');
      expect(result.message, contains('Rp27.500'));
    });
    test('offline merchant classifier learns from history, not amounts', () {
      Expense example(String name) => Expense.create(
        amount: 8000,
        category: 'Pendidikan',
        merchant: name,
        note: '',
        source: 'notification',
      );
      final history = [
        example('Ruang Nusa Timur'),
        example('Ruang Nusa Barat'),
      ];
      final result =
          MoneyAgent.run('ruang nusa 25k', history, []) as AgentRecorded;
      expect(result.expenses.single.category, 'Pendidikan');
      expect(result.expenses.single.amount, 25000);
      expect(
        MoneyAgent.personalCategory('Nusa', history, 'Lainnya'),
        'Lainnya',
      );
      expect(
        MoneyAgent.personalCategory('ruang nusa timur', history, 'Belanja'),
        'Pendidikan',
      );
    });
    test('catat pengeluaran makanan', () {
      final r = MoneyAgent.run(
        'makan bakso 25 ribu',
        <Expense>[],
        getDefaultDashboard(),
      );
      expect(r, isA<AgentRecorded>());
      final rec = r as AgentRecorded;
      expect(rec.expenses.length, 1);
      expect(rec.expenses.first.category, 'Makanan');
      expect(rec.expenses.first.amount, 25000);
    });

    test('ubah grafik jadi pie', () {
      final cards = getDefaultDashboard();
      final r = MoneyAgent.run('ubah grafik jadi pie', <Expense>[], cards);
      expect(r, isA<AgentDashboardUpdated>());
      final upd = r as AgentDashboardUpdated;
      final charts = upd.cards.where((c) => c.type == 'chart');
      expect(charts.every((c) => c.chartKind == ChartKind.pie), isTrue);
    });

    test('tampilkan rentang 1-7 Oktober', () {
      final r = MoneyAgent.run(
        'tampilkan pengeluaran 1-7 Oktober',
        <Expense>[],
        getDefaultDashboard(),
      );
      expect(r, isA<AgentDashboardUpdated>());
      final upd = r as AgentDashboardUpdated;
      final newCard = upd.cards.last;
      expect(newCard.type, 'chart');
      expect(newCard.startDate, isNotNull);
      expect(newCard.startDate!.endsWith('-10-01'), isTrue);
      expect(newCard.endDate!.endsWith('-10-07'), isTrue);
    });

    test('rekap bulan ini', () {
      final now = DateTime.now();
      final e = Expense.create(
        amount: 50000,
        category: 'Makanan',
        merchant: 'Warung',
        note: '',
        source: 'manual',
        timestamp: now.millisecondsSinceEpoch,
      );
      final r = MoneyAgent.run('total bulan ini', <Expense>[
        e,
      ], getDefaultDashboard());
      expect(r, isA<AgentInfo>());
      expect((r as AgentInfo).message.contains('Total'), isTrue);
      expect(r.message.contains('Makanan'), isTrue);
    });
  });

  group('parseNotification', () {
    test('format lintas aplikasi, saldo, biaya dan nominal ambigu', () {
      for (final text in [
        'Saldo Rp100.000. Pembayaran QRIS Rp: 25.000 berhasil',
        'Payment approved IDR 25,000.00 at STORE. Balance IDR 150,000',
        'Transfer sukses ke Toko Rp-25.000 Biaya admin Rp2.500',
        'Pembelian berhasil Rp\u00a025.000',
      ]) {
        expect(
          MoneyAgent.parseNotification('Dompet', text)?.$1,
          25000,
          reason: text,
        );
      }
      for (final text in [
        'OTP123456',
        'Security code',
        'cancelled',
        'Rp30.000',
        'from Budi',
      ]) {
        expect(
          MoneyAgent.parseNotification('Transfer berhasil', 'Rp25.000 $text'),
          isNull,
        );
      }
    });
    test('Jago: nominal dan nama warung dari pemberitahuan pembayaran', () {
      expect(
        MoneyAgent.parseNotification(
          'Jago',
          'Kamu telah membayar Rp 15.000 ke WARUNG MAKAN SATE CAK FIK. Butuh bantuan?',
        ),
        (15000, 'WARUNG MAKAN SATE CAK FIK'),
      );
    });
    test('myBCA memilih nominal transaksi, bukan nomor rekening atau saldo', () {
      final payment = MoneyAgent.parseNotification(
        'myBCA',
        'Rekening 1234567890 telah didebet sebesar Rp. 1.200.000,00 di TOKO MAJU. Saldo Rp5.000.000,00',
      );
      expect(payment, (1200000, 'TOKO MAJU'));
    });

    test('BCA mobile QRIS, transfer dan debit', () {
      expect(
        MoneyAgent.parseNotification(
          'Pembayaran QRIS Berhasil',
          'Pembayaran di Kedai Kopi sebesar Rp18.500,00 pada 10/10/2026.',
        ),
        (18500, 'Kedai Kopi'),
      );
      expect(
        MoneyAgent.parseNotification(
          'm-Transfer BERHASIL',
          'Ke: BUDI\nRp. 25,000.00\nNo. Ref 123456',
        )?.$1,
        25000,
      );
      expect(
        MoneyAgent.parseNotification(
          'BCA',
          'Transaksi Debit BCA IDR 120,000.00 di ALFAMART',
        )?.$1,
        120000,
      );
      expect(
        MoneyAgent.parseNotification(
          'myBCA',
          'Transaksi sebesar Rp42.500 di KOPI PAGI berhasil.',
        ),
        (42500, 'KOPI PAGI'),
      );
      expect(
        MoneyAgent.parseNotification(
          'Uji Saku',
          'Pembayaran QRIS Rp25.000 di Kedai Kopi berhasil. Hanya simulasi.',
        ),
        (25000, 'Kedai Kopi'),
      );
    });

    test(
      'tolak dana masuk, kode keamanan, promo, dan transaksi belum final',
      () {
        for (final text in [
          'Kamu menerima Rp10.000 dari GoPay. Butuh bantuan?',
          'Transfer masuk Rp35.000 berhasil',
          'Transfer berhasil dari Jago Rp50.000',
          'Transfer berhasil Rp55.000 ke rekening Anda',
          'Rekening Anda dikredit Rp250.000,00',
          'Pembayaran QRIS berhasil diterima Rp25.000',
          'Top up saldo Rp25.000 berhasil',
          'Refund pembayaran berhasil Rp25.000',
          'Kode OTP 123456 untuk pembayaran QRIS Rp10.000 berhasil dibuat',
          'Kode verifikasi transaksi debit Rp18.000: 777777',
          'Dapatkan cashback Rp10.000 setelah pembayaran berhasil',
          'Pembayaran gagal. Saldo berkurang Rp25.000',
          'Pembayaran Rp18.000 belum berhasil',
          'Transfer Rp30.000 sedang diproses',
          'Pembayaran berhasil. Saldo akhir Rp123.000',
          'Saldo Rp250.000,00',
          'Pembayaran berhasil. No. Ref 123456789',
          'Transaksi debit Rp0,00',
        ]) {
          expect(
            MoneyAgent.parseNotification('BCA mobile', text),
            isNull,
            reason: text,
          );
        }
      },
    );

    test('transfer berhasil gopay', () {
      final p = MoneyAgent.parseNotification(
        'Transfer berhasil',
        'Rp10.000 udah dikirim ke BANK JAGO Muammar',
      );
      expect(p, isNotNull);
      expect(p!.$1, 10000);
    });
  });

  group('formatRupiah', () {
    test('pemisah ribuan', () {
      expect(formatRupiah(13900), 'Rp13.900');
      expect(formatRupiah(25000), 'Rp25.000');
      expect(formatRupiah(1200000), 'Rp1.200.000');
    });
  });
}
