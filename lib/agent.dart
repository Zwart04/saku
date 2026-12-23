import 'models.dart';

sealed class AgentResult {
  const AgentResult();
}

class AgentRecorded extends AgentResult {
  final List<Expense> expenses;
  final String message;
  AgentRecorded(this.expenses, this.message);
}

class AgentDashboardUpdated extends AgentResult {
  final List<CardDef> cards;
  final String message;
  AgentDashboardUpdated(this.cards, this.message);
}

class AgentInfo extends AgentResult {
  final String message;
  final bool isReport;
  AgentInfo(this.message) : isReport = false;
  AgentInfo.report(this.message) : isReport = true;
}

class AgentQuestion extends AgentResult {
  const AgentQuestion();
}

class MoneyAgent {
  static const List<String> categories = <String>[
    'Makanan',
    'Transportasi',
    'Belanja',
    'Tagihan',
    'Hiburan',
    'Kesehatan',
    'Pendidikan',
    'Lainnya',
  ];

  static final Map<String, List<String>> categoryKeywords =
      <String, List<String>>{
        'Makanan': [
          'makan',
          'sarapan',
          'lunch',
          'dinner',
          'bakso',
          'mie',
          'nasi',
          'kopi',
          'ngopi',
          'snack',
          'sate',
          'seblak',
          'geprek',
          'warung',
          'resto',
          'cafe',
          'warkop',
          'martabak',
          'roti',
          'goreng',
          'jajan',
          'ayam',
          'kentang',
          'burger',
          'pizza',
          'starbucks',
          'es krim',
          'es teh',
          'teh',
          'susu',
          'nescafe',
          'kopi gold',
          'matcha',
        ],
        'Transportasi': [
          'gojek',
          'grab',
          'ojek',
          'ojol',
          'bensin',
          'pertalite',
          'pertamax',
          'parkir',
          'tol',
          'transport',
          'kereta',
          'krl',
          'bus',
          'taksi',
          'maxim',
          'setrum',
        ],
        'Belanja': [
          'belanja',
          'tokopedia',
          'shopee',
          'bukalapak',
          'lazada',
          'toko',
          'minimarket',
          'indomaret',
          'alfamart',
          'supermarket',
          'baju',
          'sepatu',
          'renceng',
          'pack',
        ],
        'Tagihan': [
          'pulsa',
          'listrik',
          'pdam',
          'wifi',
          'internet',
          'token',
          'tagihan',
          'pln',
          'netflix',
          'spotify',
          'iuran',
          'langganan',
          'canva',
        ],
        'Hiburan': [
          'game',
          'film',
          'nonton',
          'bioskop',
          'tiket',
          'wisata',
          'liburan',
          'konser',
          'playstation',
          'xbox',
          'steam',
        ],
        'Kesehatan': [
          'obat',
          'dokter',
          'klinik',
          'apotik',
          'apotek',
          'periksa',
          'vitamin',
          'rumah sakit',
        ],
        'Pendidikan': [
          'kuliah',
          'buku',
          'kursus',
          'les',
          'sekolah',
          'spp',
          'skripsi',
          'uang sekolah',
        ],
      };

  static final Map<String, int> monthNames = <String, int>{
    'januari': 1,
    'jan': 1,
    'februari': 2,
    'feb': 2,
    'maret': 3,
    'mar': 3,
    'april': 4,
    'apr': 4,
    'mei': 5,
    'juni': 6,
    'jun': 6,
    'juli': 7,
    'jul': 7,
    'agustus': 8,
    'agu': 8,
    'ags': 8,
    'september': 9,
    'sep': 9,
    'oktober': 10,
    'okt': 10,
    'november': 11,
    'nov': 11,
    'desember': 12,
    'des': 12,
  };

  static final Map<String, ChartKind> chartKindWords = <String, ChartKind>{
    'bar': ChartKind.bar,
    'batang': ChartKind.bar,
    'garis': ChartKind.line,
    'line': ChartKind.line,
    'tren': ChartKind.line,
    'trend': ChartKind.line,
    'pie': ChartKind.pie,
    'bulat': ChartKind.pie,
    'lingkaran': ChartKind.pie,
  };

  static final RegExp reDashWord = RegExp(
    r'(grafik|chart|kartu|dashboard|tampil|menampilkan|lihat|rekap|ringkasan|berapa|total|reset)',
  );
  static final RegExp reAddCard = RegExp(
    r'(tambah|buat|bikin)\s+(?:satu\s+)?kartu\s+(.*)',
  );
  static final RegExp reDelCard = RegExp(
    r'(hapus|buang)\s+(?:satu\s+)?kartu\s+(.*)',
  );
  static final RegExp reChangeChart = RegExp(
    r'(?:ubah|ganti|jadikan|set)\b.*?\b(?:grafik|chart)\b.*',
    caseSensitive: false,
  );
  static final RegExp reShowRange = RegExp(
    r'(?:tampilkan|lihat|pamerkan)\s+(?:pengeluaran|belanja|spend)\s+(.*)',
    caseSensitive: false,
  );
  static final RegExp reSummary = RegExp(
    r'\b(?:berapa|total|ringkasan|rekap|laporan)\b',
    caseSensitive: false,
  );
  static final RegExp reResetDash = RegExp(
    r'reset\s+dashboard',
    caseSensitive: false,
  );
  static final RegExp reNdays = RegExp(
    r'(\d+)\s*s?hari\s*(terakhir|lalu|belakang)',
    caseSensitive: false,
  );

  static const _number =
      r'(?:\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?|\d+(?:[.,]\d{1,2})?)(?!\d|[.,]\d)';
  static const _unit = r'(ribu|rb|k|jt|juta)\b';
  static final _currency = RegExp(
    r'\b(?:rp\.?|idr)\s*(' + _number + r')(?:\s*' + _unit + r')?\b',
    caseSensitive: false,
  );
  static final _withUnit = RegExp(r'\b(' + _number + r')\s*' + _unit);
  static final _plain = RegExp(r'\b(?=\d[\d.,]{3})(' + _number + r')\b');

  /// Pecah perintah berisi banyak item: "kopi gold 7k, nescafe ice 1 renceng 13900"
  /// → dua bagian terpisah; dipisah koma, newline, atau " terus/trus ".
  static List<String> splitItems(String raw) {
    final text = raw.replaceAll('\n', ' , ').replaceAll(RegExp(r'\s+'), ' ');
    final parts = text.split(
      RegExp(r'(?<!\d),|,(?!\d)|\s(?:terus|trus|abis)\s'),
    );
    return parts.map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  }

  static String normalize(String s) => s
      .toLowerCase()
      .replaceAll('–', '-')
      .replaceAll('—', '-')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static final _advice = RegExp(
    r'\b(saran|tips|hemat|menghemat|anggaran|budget|menabung|nabung|gaji|rencana|sebaiknya|kalau|jika|misal|misalnya|apakah|boleh|bisa|bagaimana|gimana|kenapa|mengapa|jelaskan|analisis|analisa|jangan|andaikan|simulasi|target|worth it|cukup|mahal|murah|seandainya|rekomendasi|hitung|hitungkan|rencanakan|strategi|seharusnya|menurutmu|mending|ingin|mau|akan|batal|belum|sisa|saldo|pemasukan|terima|menerima)\b',
  );

  static final _ranking = RegExp(
    r'\b(?:terbesar|tertinggi|terbanyak|paling (?:besar|banyak|tinggi|boros)|terboros)\b',
  );
  static final _spending = RegExp(
    r'\b(?:kategori|pengeluaran|belanja|uang keluar|pengeluaranku)\b',
  );
  static final _totals = RegExp(
    r'\b(?:total|rekap|laporan|ringkasan|jumlah|berapa)\b',
  );

  static AgentResult run(
    String commandRaw,
    List<Expense> expenses,
    List<CardDef> cards,
  ) {
    final command = normalize(commandRaw);
    if (command.isEmpty) return AgentInfo(helpText());
    final query = command.replaceFirst(RegExp(r'^ai:\s*'), '');
    if (RegExp(
          r'\b(?:gaji|saldo|pemasukan|penghasilan|pendapatan|sisa uang)(?:ku)?\b',
        ).hasMatch(query) &&
        RegExp(
          r'\b(?:berapa|sisa|total|jumlah|cek|tampilkan)\b',
        ).hasMatch(query) &&
        parseAmountOf(query) == null) {
      return AgentInfo(
        'Saku hanya mencatat pengeluaran. Saldo dan penghasilanmu belum diketahui. Berapa saldo awal dan pemasukanmu untuk periode ini?',
      );
    }
    final asksForData =
        (_spending.hasMatch(query) &&
            (_ranking.hasMatch(query) || _totals.hasMatch(query))) ||
        RegExp(
          r'\b(?:rekap(?:kan)?|ringkas(?:an|kan)|laporan(?:ku|nya)?)\b',
        ).hasMatch(query) ||
        RegExp(r'^total\b').hasMatch(query) ||
        (_spending.hasMatch(query) &&
            RegExp(
              r'\b(?:analisis|analisa|rincian|rangkum|sekarang)\b',
            ).hasMatch(query));
    if (asksForData &&
        !reAddCard.hasMatch(query) &&
        !reDelCard.hasMatch(query) &&
        !_currency.hasMatch(query) &&
        !_withUnit.hasMatch(query)) {
      return buildSummary(query, expenses);
    }
    if (query.contains('dana darurat') &&
        RegExp(
          r'^(?:apa (?:itu|arti|fungsi)|jelaskan|pengertian)\b',
        ).hasMatch(query)) {
      return AgentInfo(
        'Dana darurat adalah uang yang disisihkan untuk kebutuhan mendesak di luar rencana, seperti biaya perawatan atau kehilangan penghasilan. Simpan terpisah dari uang belanja di tempat yang mudah dicairkan.',
      );
    }
    if (RegExp(
          r'\b(?:hemat|menghemat|menabung|nabung|impulsif|boros)\b',
        ).hasMatch(query) &&
        !query.startsWith('catat ') &&
        parseAmountOf(query) == null &&
        !RegExp(r'\b(?:jangan|tidak|bukan|kenapa|mengapa)\b').hasMatch(query)) {
      final category = query.contains('impulsif')
          ? 'Belanja'
          : guessCategoryAndMerchant(query).$1;
      final tip = switch (category) {
        'Makanan' =>
          'Coba bawa bekal dan air minum besok. Bandingkan biaya bahan per porsi dengan harga makan di luar.',
        'Transportasi' =>
          'Bandingkan ongkos satu perjalanan dengan angkutan umum dan ojek, termasuk biaya ke halte. Pilih rute yang lebih murah jika waktu dan keamanannya sesuai.',
        'Belanja' =>
          'Pindahkan barang yang tidak mendesak ke daftar keinginan. Besok, cek lagi apakah kamu masih membutuhkannya sebelum membayar.',
        'Tagihan' =>
          'Periksa tagihan berulang bulan ini. Matikan perpanjangan otomatis untuk layanan yang sudah tidak dipakai.',
        'Hiburan' =>
          'Tetapkan batas belanja hiburan sebelum akhir pekan dan pilih satu kegiatan gratis sebagai pengganti.',
        _ when RegExp(r'\b(?:menabung|nabung)\b').hasMatch(query) =>
          'Saat menerima penghasilan, sisihkan dulu biaya kebutuhan pokok dan tagihan. Dari sisanya, atur transfer otomatis ke rekening tabungan pada hari gajian agar tidak terpakai untuk belanja.',
        _ => null,
      };
      if (tip != null) {
        if (category == 'Lainnya' ||
            category == 'Pendidikan' ||
            category == 'Kesehatan')
          return AgentInfo(tip);
        final now = DateTime.now();
        final start = DateTime(now.year, now.month).millisecondsSinceEpoch;
        final total = expenses
            .where(
              (e) =>
                  e.category == category &&
                  e.timestamp >= start &&
                  e.timestamp <= now.millisecondsSinceEpoch,
            )
            .fold<int>(0, (sum, e) => sum + e.amount);
        return AgentInfo(
          total == 0
              ? tip
              : '$category bulan ini: ${formatRupiah(total)}.\n$tip',
        );
      }
    }
    if (command.startsWith('ai:') ||
        RegExp(
          r'^(apa|kapan|cara|tolong bagi|bantu|buatkan)\b',
        ).hasMatch(command) ||
        (!command.startsWith('catat ') && _advice.hasMatch(command))) {
      return const AgentQuestion();
    }

    if (command.contains('?') || command.startsWith('berapa ')) {
      if (reSummary.hasMatch(command) && parseAmountOf(command) == null) {
        return buildSummary(command, expenses);
      }
      return const AgentQuestion();
    }

    if (reResetDash.hasMatch(command)) {
      return AgentDashboardUpdated(
        getDefaultDashboard(),
        'Dashboard dikembalikan ke tampilan awal.',
      );
    }

    if (reDashWord.hasMatch(command)) {
      final add = reAddCard.firstMatch(command);
      if (add != null) return buildAddCard(add.group(2)!.trim(), cards);
      final del = reDelCard.firstMatch(command);
      if (del != null) return buildDeleteCard(del.group(2)!.trim(), cards);
      if (reChangeChart.hasMatch(command))
        return buildChangeChart(command, cards);
      final show = reShowRange.firstMatch(command);
      if (show != null) return buildShowRange(show.group(1)!.trim(), cards);
      if (reSummary.hasMatch(command)) return buildSummary(command, expenses);
    }

    return recordItems(parseExpenseItems(commandRaw), expenses);
  }

  static AgentResult recordItems(
    List<ParsedItem> items,
    List<Expense> expenses, {
    String source = 'agent',
  }) {
    if (items.isNotEmpty) {
      final expensesOut = <Expense>[];
      for (final item in items) {
        expensesOut.add(
          Expense.create(
            amount: item.amount,
            category: personalCategory(item.merchant, expenses, item.category),
            merchant: item.merchant,
            note: item.rawSegment,
            source: source,
          ),
        );
      }
      final detail = expensesOut
          .map(
            (e) =>
                '• ${e.category}: ${formatRupiah(e.amount)}' +
                (e.merchant.isNotEmpty ? ' (${e.merchant})' : ''),
          )
          .join('\n');
      final total = expensesOut.fold(0, (sum, e) => sum + e.amount);
      return AgentRecorded(
        expensesOut,
        '${expensesOut.length == 1 ? 'Dicatat' : '${expensesOut.length} pengeluaran dicatat'} — total ${formatRupiah(total)}:\n$detail',
      );
    }

    return const AgentQuestion();
  }

  static String helpText() =>
      'Hmm, belum paham. Coba misalnya:\n'
      '• makan bakso 25 ribu\n'
      '• kopi gold 7k, nescafe ice 1 renceng 13900\n'
      '• ubah grafik jadi pie\n'
      '• tampilkan pengeluaran 1-7 Oktober\n'
      '• tambah kartu bar 7 hari\n'
      '• total bulan ini';

  static int? parseAmountOf(String textRaw) {
    final text = normalize(textRaw);
    final match =
        _currency.firstMatch(text) ??
        _withUnit.firstMatch(text) ??
        _plain.firstMatch(text);
    return match == null ? null : _rupiah(match);
  }

  static int? _rupiah(RegExpMatch match) {
    final number = match[1]!;
    final unit = match.groupCount > 1 ? match[2]?.toLowerCase() : null;
    final multiplier = switch (unit) {
      'jt' || 'juta' => 1000000,
      null => 1,
      _ => 1000,
    };
    final separator = number.lastIndexOf(RegExp('[.,]'));
    final decimal = separator >= 0 && number.length - separator <= 3;
    final whole = decimal ? number.substring(0, separator) : number;
    final value = int.tryParse(whole.replaceAll(RegExp('[.,]'), ''));
    if (value == null || value > 0x7fffffffffffffff ~/ multiplier) return null;
    final cents = decimal
        ? int.parse(number.substring(separator + 1).padRight(2, '0'))
        : 0;
    final result = value * multiplier + (cents * multiplier + 50) ~/ 100;
    return result > 0 ? result : null;
  }

  static bool looksLikeAmount(String text) => parseAmountOf(text) != null;

  /// Pecahkan satu perintah jadi beberapa pengeluaran (multi-item).
  static List<ParsedItem> parseExpenseItems(String raw) {
    final out = <ParsedItem>[];
    for (final segment in splitItems(raw)) {
      final amount = parseAmountOf(segment);
      if (amount == null || amount <= 0) continue;
      final cat = guessCategoryAndMerchant(segment);
      out.add(
        ParsedItem(
          amount: amount,
          category: cat.$1,
          merchant: cat.$2,
          rawSegment: segment,
        ),
      );
    }
    return out;
  }

  // K-nearest neighbours: only confirmed history, bounded work, no model download.
  static String personalCategory(
    String merchant,
    List<Expense> history,
    String fallback,
  ) {
    final query = normalize(merchant);
    if (query.isEmpty || categories.any((c) => normalize(c) == query))
      return fallback;
    final tokens = query.split(' ').toSet();
    final nearest = <(double, String)>[];
    for (final e in history.take(200)) {
      if (e.category == 'Lainnya' || !categories.contains(e.category)) continue;
      final name = normalize(e.merchant);
      if (name == query) return e.category;
      if (tokens.length < 2 || name.isEmpty) continue;
      final other = name.split(' ').toSet();
      final common = tokens.intersection(other).length;
      if (common < 2) continue;
      final similarity = common / (tokens.length + other.length - common);
      if (similarity < .6) continue;
      nearest.add((similarity, e.category));
      nearest.sort((a, b) => b.$1.compareTo(a.$1));
      if (nearest.length > 3) nearest.removeLast();
    }
    for (final (_, category) in nearest) {
      if (nearest.where((n) => n.$2 == category).length >= 2) return category;
    }
    return fallback;
  }

  static (String, String) guessCategoryAndMerchant(String textRaw) {
    final text = normalize(textRaw);
    var category = 'Lainnya';
    var bestScore = 0;
    categoryKeywords.forEach((cat, keys) {
      final score = keys.where((k) => text.contains(k)).length;
      if (score > bestScore) {
        bestScore = score;
        category = cat;
      }
    });

    var merchant = text
        .replaceAll(_currency, ' ')
        .replaceAll(_withUnit, ' ')
        .replaceAll(_plain, ' ')
        .replaceAll(RegExp(r'[^a-z\s-]'), ' ');
    final words = merchant
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .where((w) => !_stopWords.contains(w))
        .map(
          (w) =>
              w.isEmpty ? w : w.substring(0, 1).toUpperCase() + w.substring(1),
        )
        .toList();
    merchant = words.join(' ');
    if (merchant.length > 40) merchant = merchant.substring(0, 40).trim();
    if (merchant.isEmpty) merchant = category;
    return (category, merchant);
  }

  static const Set<String> _stopWords = <String>{
    'catat',
    'catatkan',
    'belanja',
    'beli',
    'bayar',
    'tadi',
    'habis',
    'sudah',
    'saya',
    'aku',
    'gue',
    'gua',
    'gw',
    'makan',
    'pengeluaran',
    'buat',
    'pake',
    'pakai',
    'uang',
    'jajan',
  };

  static ChartKind? chartKindOf(String text) {
    for (final entry in chartKindWords.entries) {
      final rx = RegExp(
        r'\b' + RegExp.escape(entry.key) + r'\b',
        caseSensitive: false,
      );
      if (rx.hasMatch(text)) return entry.value;
    }
    return null;
  }

  static String chartLabel(ChartKind kind) {
    switch (kind) {
      case ChartKind.bar:
        return 'bar';
      case ChartKind.line:
        return 'line (garis)';
      case ChartKind.pie:
        return 'pie (bulat)';
    }
  }

  /// Rentang tanggal dari teks: "bulan ini", "1-7 Oktober", "7 hari terakhir", dll.
  static (DateTime, DateTime, String)? parseDateRange(String textRaw) {
    final text = normalize(textRaw);
    final today = DateTime.now();
    DateTime dateOnly(int y, int m, int d) => DateTime(y, m, d, 12);

    final nd = reNdays.firstMatch(text);
    if (nd != null) {
      final n = int.tryParse(nd.group(1) ?? '30') ?? 30;
      final from = today.subtract(Duration(days: n - 1));
      return (from, today, '$n hari terakhir');
    }
    if (RegExp(r'\b(?:hari\s+ini)\b').hasMatch(text)) {
      return (today, today, 'Hari ini');
    }
    if (RegExp(r'\b(?:bulan\s+lalu|bulan\s+kemarin)\b').hasMatch(text)) {
      final first = DateTime(today.year, today.month - 1, 1);
      final last = DateTime(today.year, today.month, 0);
      return (first, last, '${monthLabel(first.month)} lalu');
    }
    if (RegExp(r'\b(?:kemarin|kemaren)\b').hasMatch(text)) {
      final y = today.subtract(const Duration(days: 1));
      return (y, y, 'Kemarin');
    }
    if (RegExp(r'\b(?:minggu\s*ini)\b').hasMatch(text)) {
      final monday = today.subtract(Duration(days: today.weekday - 1));
      return (monday, today, 'Minggu ini');
    }
    if (RegExp(r'\b(?:bulan\s*ini)\b').hasMatch(text)) {
      final first = DateTime(today.year, today.month, 1);
      return (first, today, '${monthLabel(today.month)} ini');
    }
    if (RegExp(r'\b(?:tahun\s*ini)\b').hasMatch(text)) {
      final first = DateTime(today.year, 1, 1);
      return (first, today, 'Tahun ini');
    }

    final range = RegExp(
      r'(\d{1,2})(?:\s*(?:s\/|sd|smp|sampe|sampai|-|ke)\s*(\d{1,2}))?\s*'
      r'(jan(?:uari)?|feb(?:ruari)?|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agu|ags|september|sep|oktober|okt|november|nov|desember|des)'
      r'(?:\s+(\d{4}))?',
      caseSensitive: false,
    ).firstMatch(text);
    if (range != null) {
      final dayFrom = int.tryParse(range.group(1) ?? '');
      final dayToRaw = int.tryParse(range.group(2) ?? '') ?? dayFrom;
      final month = monthNames[range.group(3)?.trim()];
      final yearValue = int.tryParse(range.group(4) ?? '') ?? today.year;
      if (dayFrom == null) return null;
      if (month == null) return null;
      if (month < 1 || month > 12) return null;
      try {
        final from = dateOnly(yearValue, month, dayFrom);
        final to = dateOnly(yearValue, month, dayToRaw ?? dayFrom);
        if (to.isBefore(from)) {
          final from2 = to.subtract(const Duration(days: 6));
          return (from2, to, '${pretty(from2)} – ${pretty(to)}');
        }
        return (
          from,
          to,
          from == to ? pretty(from) : '${pretty(from)} – ${pretty(to)}',
        );
      } catch (_) {
        return null;
      }
    }

    final isoMatches = RegExp(r'\d{4}-\d{2}-\d{2}').allMatches(text).toList();
    if (isoMatches.length >= 2) {
      final f = DateTime.tryParse(isoMatches[0].group(0)!);
      final t = DateTime.tryParse(isoMatches[1].group(0)!);
      if (f != null && t != null) {
        return (f, t, f == t ? pretty(f) : '${pretty(f)} – ${pretty(t)}');
      }
    }
    if (isoMatches.length == 1) {
      final d = DateTime.tryParse(isoMatches[0].group(0)!);
      if (d != null) return (d, d, pretty(d));
    }
    return null;
  }

  static String monthLabel(int month) => const [
    '',
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ][month];

  static String pretty(DateTime d) => '${d.day} ${monthLabel(d.month)}';

  static AgentResult buildChangeChart(String command, List<CardDef> cards) {
    final kind = chartKindOf(command);
    if (kind == null) {
      return AgentInfo('Ke tipe apa? bar, line/garis, atau pie/bulat?');
    }
    final updated = cards
        .map((c) => c.type == 'chart' ? c.copyWith(chartKind: kind) : c)
        .toList();
    return AgentDashboardUpdated(
      updated,
      'Semua kartu grafik diubah ke ${chartLabel(kind)}.',
    );
  }

  static AgentResult buildShowRange(String rest, List<CardDef> cards) {
    final kind = chartKindOf(rest);
    final range = parseDateRange(rest);
    if (range != null) {
      final (from, to, label) = range;
      final newCard = CardDef.create(
        type: 'chart',
        title: 'Pengeluaran $label',
        chartKind: kind ?? ChartKind.bar,
        startDate: iso(from),
        endDate: iso(to),
      );
      final remaining = cards
          .where((c) => !(c.startDate == iso(from) && c.endDate == iso(to)))
          .toList();
      return AgentDashboardUpdated(
        remaining + [newCard],
        'Kartu grafik $label ditambahkan.',
      );
    }
    final days =
        int.tryParse(RegExp(r'\b(\d+)\b').firstMatch(rest)?.group(1) ?? '') ??
        30;
    final newCard = CardDef.create(
      type: 'chart',
      title: 'Trend terakhir $days hari',
      chartKind: kind ?? ChartKind.bar,
      days: days,
    );
    return AgentDashboardUpdated(
      cards + [newCard],
      'Kartu trend $days hari ditambahkan.',
    );
  }

  static String iso(DateTime d) =>
      DateTime(d.year, d.month, d.day).toIso8601String().substring(0, 10);

  static AgentResult buildAddCard(String rest, List<CardDef> cards) {
    final kind = chartKindOf(rest);
    final range = parseDateRange(rest);
    final days =
        int.tryParse(RegExp(r'\b(\d+)\b').firstMatch(rest)?.group(1) ?? '') ??
        30;

    CardDef card;
    if (kind != null) {
      card = CardDef.create(
        type: 'chart',
        title: 'Grafik ' + (range != null ? range.$3 : 'terakhir $days hari'),
        chartKind: kind,
        days: days,
        startDate: range != null ? iso(range.$1) : null,
        endDate: range != null ? iso(range.$2) : null,
      );
    } else if (RegExp(r'\b(?:kategori|top)\b').hasMatch(rest)) {
      card = CardDef.create(
        type: 'category',
        title: 'Kategori ' + (range != null ? range.$3 : 'terakhir $days hari'),
        days: days,
        startDate: range != null ? iso(range.$1) : null,
        endDate: range != null ? iso(range.$2) : null,
      );
    } else if (RegExp(r'\b(?:transaksi|riwayat|list)\b').hasMatch(rest)) {
      card = CardDef.create(
        type: 'list',
        title:
            'Transaksi ' + (range != null ? range.$3 : 'terakhir $days hari'),
        days: days,
        startDate: range != null ? iso(range.$1) : null,
        endDate: range != null ? iso(range.$2) : null,
      );
    } else if (range != null) {
      card = CardDef.create(
        type: 'total',
        title: 'Total ' + range.$3,
        days: days,
        startDate: iso(range.$1),
        endDate: iso(range.$2),
      );
    } else {
      card = CardDef.create(
        type: 'total',
        title: 'Total terakhir $days hari',
        days: days,
      );
    }
    return AgentDashboardUpdated(cards + [card], 'Kartu baru: ${card.title}');
  }

  static AgentResult buildDeleteCard(String rest, List<CardDef> cards) {
    final lower = normalize(rest);
    final keyword = lower.split(' ').first.trim();
    if (keyword.isEmpty)
      return AgentInfo('Kartu mana yang mau dihapus? Misal: hapus kartu pie.');
    final targets = cards
        .where(
          (c) =>
              normalize(c.title).contains(keyword) ||
              c.chartKind.name == keyword ||
              c.type == keyword,
        )
        .toList();
    if (targets.isEmpty)
      return AgentInfo('Tidak ada kartu yang cocok dengan "$rest".');
    final remaining = cards.where((c) => !targets.contains(c)).toList();
    if (remaining.isEmpty)
      return AgentInfo(
        'Dashboard tidak bisa kosong — sisakan minimal 1 kartu.',
      );
    return AgentDashboardUpdated(remaining, 'Kartu "$keyword" dihapus.');
  }

  static AgentInfo buildSummary(String command, List<Expense> expenses) {
    final range =
        parseDateRange(command) ??
        (
          DateTime(DateTime.now().year, DateTime.now().month, 1),
          DateTime.now(),
          '${monthLabel(DateTime.now().month)} ini',
        );
    final (from, to, label) = range;
    final fromKey = iso(from);
    final toKey = iso(to);
    final list = expenses
        .where(
          (e) =>
              e.dateKey.compareTo(fromKey) >= 0 &&
              e.dateKey.compareTo(toKey) <= 0,
        )
        .toList();
    if (list.isEmpty)
      return AgentInfo.report('Belum ada pengeluaran di periode $label.');
    final total = list.fold(0, (sum, e) => sum + e.amount);
    final catTotals = <String, int>{};
    for (final e in list) {
      catTotals[e.category] = (catTotals[e.category] ?? 0) + e.amount;
    }
    final entries = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (_ranking.hasMatch(command)) {
      final highest = entries.first.value;
      final names = entries
          .takeWhile((entry) => entry.value == highest)
          .map((entry) => entry.key)
          .toList();
      return AgentInfo.report(
        'Kategori terbesar · $label\n${names.join(', ')}: ${formatRupiah(highest)}${names.length > 1 ? ' per kategori' : ''}',
      );
    }
    final top = entries
        .take(3)
        .map((e) => '• ${e.key}: ${formatRupiah(e.value)}')
        .join('\n');
    return AgentInfo.report(
      'Total $label: ${formatRupiah(total)} dari ${list.length} transaksi.\nKategori terbesar:\n$top',
    );
  }

  static DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

  // Notifikasi bukan input bebas: harus ada mata uang dan bukti uang keluar.
  static final _ignore = RegExp(
    r'\b(?:otp|pin|cvv|cvc|password|passcode|one[ -]?time|verification code|kode (?:akses|verifikasi|keamanan|rahasia|autentikasi)|jangan (?:pernah )?(?:bagikan|berikan)|'
    r'masuk|menerima|diterima|dikirimi|terima dana|bertambah|dikredit(?:kan)?|mutasi kredit|credited|received|incoming|refund|dikembalikan|pengembalian|reversal|cashback|top[ -]?up|isi saldo|'
    r'gagal|failed|pending|tertunda|menunggu|diproses|dijadwalkan|belum|batal|dibatalkan|ditolak|declined|kedaluwarsa|akan|segera|jatuh tempo|permintaan|tagih sekarang|'
    r'promo|promosi|diskon|voucher|gratis|dapatkan|minimal|min|hingga|bonus|kesempatan|hemat|khusus hari ini)\b',
  );
  static final _outgoing = RegExp(
    r'\b(?:dideb[ei]t(?:kan)?|terdeb[ei]t|debited|dibelanjakan|berkurang|membayar|dibayar|paid|mengirim|dikirim ke|transfer keluar|tarik tunai|penarikan tunai|transaksi deb[ei]t|mutasi deb[ei]t|debet|debit sebesar)\b',
  );
  static final _payment = RegExp(
    r'\b(?:pembayaran|pembelian|bayar|belanja|qris|payment|purchase|debit|transfer|kirim uang|kartu kredit|transaksi di)\b',
  );
  static final _success = RegExp(
    r'\b(?:berhasil|sukses|selesai|lunas|success(?:ful(?:ly)?)?|completed|approved)\b',
  );
  static final _merchantTransaction = RegExp(
    r'\btransaksi\b.*\b(?:di|merchant)\b',
  );
  static final _toSelf = RegExp(
    r'\bke (?:rekening |akun )?(?:anda|kamu|saya)\b',
  );
  static final _from = RegExp(r'\bdari\b');
  static final _to = RegExp(r'\b(?:ke|kepada|keluar|dideb[ei]t)\b');
  static final _notPrice = RegExp(
    r'\b(?:saldo(?: akhir| tersisa| anda)?|sisa|limit|biaya(?: admin)?|diskon|balance|fee)\s*[:=]?\s*$',
  );
  static final _destination = RegExp(
    r'\b(?:ke(?:pada)?|di|merchant|at)(?:\s*:\s*|\s+)([^,;!\n]{1,60}?)(?=\s+(?:sebesar|senilai|sejumlah|nominal|total|rp\.?(?=\s*\d)|idr|pada|tanggal|tgl|via|dengan|dari|telah|sudah|berhasil|sukses|ref|saldo|no|jam)(?![a-z])|[.,;!\n]|$)',
    caseSensitive: false,
  );

  static final _currencySeparator = RegExp(r'\b(rp\.?|idr)\s*[:\-]\s*(?=\d)');
  static final _unsafe = RegExp(
    r'\b(?:otp|pin|cvv|cvc)\d|\b(?:security code|not successful|unsuccessful|cancelled|canceled|rejected|reversed|payment request|request for payment|dana masuk|uang diterima|from)\b',
  );

  static (int, String)? parseNotification(String title, String text) {
    final message = '$title\n$text';
    final normalized = normalize(
      message,
    ).replaceAllMapped(_currencySeparator, (m) => '${m[1]} ');
    if (_unsafe.hasMatch(normalized)) return null;
    if (_ignore.hasMatch(normalized)) return null;
    if (!_outgoing.hasMatch(normalized)) {
      if (!_success.hasMatch(normalized)) return null;
      if (!_payment.hasMatch(normalized) &&
          !_merchantTransaction.hasMatch(normalized))
        return null;
    }
    if (_toSelf.hasMatch(normalized)) return null;
    if (normalized.contains('transfer') &&
        _from.hasMatch(normalized) &&
        !_to.hasMatch(normalized))
      return null;
    RegExpMatch? price;
    for (final match in _currency.allMatches(normalized)) {
      if (_notPrice.hasMatch(normalized.substring(0, match.start))) continue;
      if (price != null && _rupiah(price) != _rupiah(match)) return null;
      price = match;
    }
    if (price == null) return null;
    final amount = _rupiah(price);
    if (amount == null) return null;
    final destination = _destination.firstMatch(message)?[1]?.trim();
    final fallback = title.replaceAll(_currency, '').trim();
    return (
      amount,
      destination ?? (fallback.isEmpty ? 'Pembayaran' : fallback),
    );
  }

  static String guessNotifCategory(String fullText) =>
      guessCategoryAndMerchant(fullText).$1;
}

class ParsedItem {
  final int amount;
  final String category;
  final String merchant;
  final String rawSegment;

  const ParsedItem({
    required this.amount,
    required this.category,
    required this.merchant,
    required this.rawSegment,
  });
}
