import 'package:flutter/material.dart';

import 'ai_model.dart';
import 'charts.dart';
import 'mascot.dart';
import 'models.dart';
import 'notification_controls.dart';
import 'review.dart';
import 'theme.dart';

class DashboardTab extends StatelessWidget {
  final List<Expense> expenses;
  final List<CardDef> cards;
  final ValueChanged<CardDef> onDeleteCard;

  const DashboardTab({
    super.key,
    required this.expenses,
    required this.cards,
    required this.onDeleteCard,
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(4, 0, 0, 16),
        child: Text('Laporan', style: _title),
      ),
      for (final card in cards)
        DashboardCardView(
          card: card,
          expenses: expenses,
          onDelete: () => _confirmDelete(context, card),
        ),
    ],
  );

  Future<void> _confirmDelete(BuildContext context, CardDef card) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kartu ini?'),
        content: Text(
          '"${card.title}" dihapus dari dashboard. Datamu tidak ikut terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yes == true) {
      onDeleteCard(card);
    }
  }
}

class DashboardCardView extends StatelessWidget {
  final CardDef card;
  final List<Expense> expenses;
  final VoidCallback? onDelete;

  const DashboardCardView({
    super.key,
    required this.card,
    required this.expenses,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // Filter rentang in card — signature is provided from repo service.
    final _LocalRange lr = _resolveRange(card, DateTime.now());
    final list = expenses.where((e) {
      final d = e.timestampDate;
      return !d.isBefore(lr.from) && d.isBefore(lr.to);
    }).toList();
    final isHero = card.type == 'total';
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                card.title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  color: isHero
                      ? context.colors.surface
                      : context.colors.onSurface,
                ),
              ),
              Text(
                card.rangeLabel(),
                style: TextStyle(
                  fontSize: 11,
                  color: isHero
                      ? context.colors.surface.withValues(alpha: .8)
                      : context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (onDelete != null)
          GestureDetector(
            onTap: onDelete,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                Icons.close,
                size: 18,
                color: isHero
                    ? context.colors.surface.withValues(alpha: .8)
                    : context.colors.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
    Widget body;
    switch (card.type) {
      case 'total':
        final total = list.fold(0, (a, e) => a + e.amount);
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              formatRupiah(total),
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                height: 1.2,
                color: context.colors.surface,
              ),
            ),
            Text(
              list.isEmpty
                  ? 'Belum ada pengeluaran di periode ini.'
                  : '${list.length} transaksi',
              style: TextStyle(
                fontSize: 12,
                color: context.colors.surface.withValues(alpha: .8),
              ),
            ),
          ],
        );
        break;
      case 'chart':
        body = ChartView(kind: card.chartKind, expenses: list);
        break;
      case 'category':
        body = ChartView(kind: ChartKind.pie, expenses: list);
        break;
      default:
        body = Column(
          children: [
            ...list.take(card.limit).map((e) => ExpenseRow(expense: e)),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  'Belum ada transaksi di rentang ini.',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        );
    }
    return Card(
      color: context.colors.surfaceContainer,
      child: isHero
          ? Container(
              decoration: BoxDecoration(
                color: context.colors.onSurface,
                borderRadius: BorderRadius.circular(22),
              ),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [header, const SizedBox(height: 10), body],
              ),
            )
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [header, const SizedBox(height: 8), body],
              ),
            ),
    );
  }

  _LocalRange _resolveRange(CardDef card, DateTime now) {
    DateTime from;
    DateTime to;
    if (card.startDate != null && card.endDate != null) {
      from =
          DateTime.tryParse(card.startDate!) ??
          now.subtract(const Duration(days: 29));
      to = DateTime.tryParse(card.endDate!) ?? now;
    } else {
      from = card.currentMonth
          ? DateTime(now.year, now.month)
          : DateTime(now.year, now.month, now.day - card.days + 1);
      to = now;
    }
    return _LocalRange(
      from: DateTime(from.year, from.month, from.day),
      to: DateTime(to.year, to.month, to.day + 1),
    );
  }
}

class _LocalRange {
  final DateTime from;
  final DateTime to;
  const _LocalRange({required this.from, required this.to});
}

class ExpenseRow extends StatelessWidget {
  final Expense expense;

  const ExpenseRow({super.key, required this.expense});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          categoryIcon(expense.category),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.merchant.isNotEmpty
                      ? expense.merchant
                      : 'Pengeluaran',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${expense.category} • ${expense.dateKey}',
                  style: TextStyle(
                    fontSize: 11,
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '-${formatRupiah(expense.amount)}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

const _title = TextStyle(
  fontSize: 30,
  fontWeight: FontWeight.w700,
  letterSpacing: -1,
);

int todayTotal(List<Expense> expenses, DateTime now) {
  final start = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
  final end = DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch;
  return expenses
      .where((e) => e.timestamp >= start && e.timestamp < end)
      .fold<int>(0, (sum, e) => sum + e.amount);
}

class AgentTab extends StatefulWidget {
  final AiModel model;
  final List<ChatMessage> chats;
  final List<Expense> expenses;
  final bool ready;
  final ValueChanged<String> onSend;
  final VoidCallback? onStop;
  final VoidCallback onQuickAdd, onScan, onSummary, onSettings;
  const AgentTab({
    super.key,
    required this.model,
    required this.chats,
    required this.expenses,
    required this.ready,
    required this.onSend,
    this.onStop,
    required this.onQuickAdd,
    required this.onScan,
    required this.onSummary,
    required this.onSettings,
  });
  @override
  State<AgentTab> createState() => _AgentTabState();
}

class _AgentTabState extends State<AgentTab> {
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void _send() {
    final text = input.text.trim();
    if (text.isEmpty || widget.onStop != null) return;
    widget.onSend(text);
    input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = widget.expenses
        .where(
          (e) =>
              e.timestampDate.month == now.month &&
              e.timestampDate.year == now.year &&
              e.timestampDate.day <= now.day,
        )
        .fold<int>(0, (sum, e) => sum + e.amount);
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(
      children: [
        if (!typing)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
            child: Row(
              children: [
                const Expanded(child: Text('Saku', style: _title)),
                ListenableBuilder(
                  listenable: widget.model,
                  builder: (context, _) => TextButton.icon(
                    onPressed: () => widget.model.show(context),
                    style: TextButton.styleFrom(
                      foregroundColor: context.colors.onSurface,
                    ),
                    icon: Icon(
                      widget.model.ready
                          ? Icons.offline_bolt_rounded
                          : Icons.download_rounded,
                      size: 17,
                    ),
                    label: Text(widget.model.label),
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Pengaturan',
                  onPressed: widget.onSettings,
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
          ),
        if (!typing)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
            child: Material(
              color: context.colors.surfaceContainer,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: widget.onSummary,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pengeluaran hari ini',
                              style: TextStyle(
                                color: context.colors.onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                formatRupiah(todayTotal(widget.expenses, now)),
                                style: _title.copyWith(
                                  fontSize: 32,
                                  letterSpacing: -1.1,
                                  color: context.colors.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Bulan ini  ${formatRupiah(month)}',
                              style: TextStyle(
                                fontSize: 13,
                                color: context.colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Mascot(
                        size: 98,
                        mood: widget.onStop != null
                            ? Mood.thinking
                            : widget.chats.isEmpty
                            ? Mood.idle
                            : Mood.happy,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: widget.chats.isEmpty
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  children: [
                    if (widget.expenses.isNotEmpty) ...[
                      InkWell(
                        onTap: widget.onSummary,
                        child: const Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Transaksi terbaru',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.4,
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 48,
                              child: Icon(Icons.chevron_right_rounded),
                            ),
                          ],
                        ),
                      ),
                      for (final expense in widget.expenses.take(3))
                        ExpenseRow(expense: expense),
                    ] else ...[
                      const Text(
                        'Mau catat apa?',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Coba ketik “kopi 18 ribu” atau pindai struk.',
                        style: TextStyle(
                          height: 1.45,
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (!widget.ready)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: widget.onSettings,
                          icon: const Icon(Icons.folder_open),
                          label: const Text('Pilih folder untuk menyimpan'),
                        ),
                      ),
                  ],
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  itemCount: widget.chats.length,
                  itemBuilder: (_, i) {
                    final m = widget.chats[widget.chats.length - 1 - i];
                    return Align(
                      alignment: m.fromAgent
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .82,
                        ),
                        decoration: BoxDecoration(
                          color: m.fromAgent
                              ? context.colors.surfaceContainer
                              : context.colors.onSurface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: SelectableText(
                          m.text,
                          style: TextStyle(
                            color: m.fromAgent
                                ? context.colors.onSurface
                                : context.colors.surface,
                            height: 1.4,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (!typing && widget.chats.isEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              spacing: 8,
              children: [
                for (final (icon, label, question) in const [
                  (
                    Icons.calendar_month_rounded,
                    'Rekap minggu ini',
                    'Rekap minggu ini',
                  ),
                  (
                    Icons.insights_rounded,
                    'Laporan sekarang',
                    'Buatkan laporan bulan ini',
                  ),
                  (
                    Icons.savings_rounded,
                    'Tips hemat',
                    'Bagaimana cara lebih hemat?',
                  ),
                ])
                  ActionChip(
                    avatar: Icon(
                      icon,
                      size: 18,
                      color: context.colors.onSurface,
                    ),
                    backgroundColor: context.colors.surfaceContainer,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    label: Text(label),
                    onPressed: widget.onStop == null
                        ? () => widget.onSend(question)
                        : null,
                  ),
              ],
            ),
          ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainer,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Catat cepat atau rekam suara',
                onPressed: widget.onStop == null ? widget.onQuickAdd : null,
                icon: const Icon(Icons.add_rounded),
              ),
              Expanded(
                child: TextField(
                  controller: input,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                    hintText: 'Catat atau tanya…',
                    border: InputBorder.none,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Pindai struk',
                onPressed: widget.onStop == null ? widget.onScan : null,
                icon: const Icon(Icons.document_scanner_outlined),
              ),
              ValueListenableBuilder(
                valueListenable: input,
                builder: (_, value, _) => IconButton.filled(
                  tooltip: widget.onStop == null ? 'Kirim' : 'Hentikan jawaban',
                  onPressed:
                      widget.onStop ??
                      (value.text.trim().isEmpty ? null : _send),
                  icon: Icon(
                    widget.onStop == null
                        ? Icons.arrow_upward_rounded
                        : Icons.stop_rounded,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SettingsTab extends StatelessWidget {
  final AiModel model;
  final bool ready, autoAdd, notifOk, allApps;
  final int selected;
  final ValueChanged<bool> onAutoAdd;
  final VoidCallback onGuide, onApps, onTest, onFolder, onReload, onExport;
  const SettingsTab({
    super.key,
    required this.model,
    required this.ready,
    required this.autoAdd,
    required this.allApps,
    required this.notifOk,
    required this.selected,
    required this.onAutoAdd,
    required this.onGuide,
    required this.onApps,
    required this.onTest,
    required this.onFolder,
    required this.onReload,
    required this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    Widget rowTile(
      IconData icon,
      String label,
      VoidCallback onTap, [
      String? detail,
    ]) => ListTile(
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: context.colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, color: context.colors.onSurface, size: 19),
      ),
      minLeadingWidth: 32,
      horizontalTitleGap: 12,
      minTileHeight: 54,
      title: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
      ),
      subtitle: detail == null
          ? null
          : Text(
              detail,
              style: TextStyle(
                fontSize: 13,
                color: context.colors.onSurfaceVariant,
              ),
            ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        size: 18,
        color: context.colors.onSurfaceVariant,
      ),
      onTap: onTap,
    );

    Widget group(String label, List<Widget> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 24, 0, 8),
          child: Text(
            label,
            style: TextStyle(
              color: context.colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final row in rows) ...[
                if (row != rows.first) const Divider(height: 1, indent: 54),
                row,
              ],
            ],
          ),
        ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 5),
          child: Text('Setelan', style: _title),
        ),
        if (!ready)
          group('Wajib untuk menyimpan catatan', [
            rowTile(
              Icons.folder_open_rounded,
              'Pilih folder',
              onFolder,
              'Pilih folder lama atau buat folder Saku di HP.',
            ),
          ]),
        group('Pencatatan otomatis · Opsional', [
          NotificationControls(
            ready: ready,
            hasApps: allApps || selected > 0,
            onGuide: onGuide,
          ),
          rowTile(
            Icons.apps_rounded,
            'Aplikasi pilihan',
            onApps,
            allApps
                ? 'Semua aplikasi · hanya draf'
                : selected == 0
                ? 'Tidak ada yang dibaca'
                : '$selected aplikasi dipilih',
          ),
          SwitchListTile(
            title: const Text('Catat tanpa konfirmasi'),
            subtitle: Text(
              allApps
                  ? 'Pilih aplikasi tertentu untuk mengaktifkan.'
                  : 'Jika mati, periksa draf di tab Cek.',
            ),

            value: !allApps && autoAdd,
            onChanged:
                !allApps && (autoAdd || (notifOk && selected > 0 && ready))
                ? onAutoAdd
                : null,
          ),
          rowTile(Icons.science_outlined, 'Uji notifikasi', onTest),
        ]),
        group('Data di perangkat', [
          ListenableBuilder(
            listenable: model,
            builder: (context, _) => rowTile(
              Icons.offline_bolt_outlined,
              model.label,
              () => model.show(context),
              model.ready
                  ? 'Qwen3 0.6B · Tersedia di HP'
                  : 'Qwen3 0.6B · Unduhan opsional 397 MB',
            ),
          ),
          if (ready)
            rowTile(Icons.folder_open_rounded, 'Ganti folder', onFolder),
          rowTile(Icons.refresh_rounded, 'Muat ulang data', onReload),
          rowTile(
            Icons.file_download_outlined,
            'Ekspor CSV',
            onExport,
            'Mengganti ekspor sebelumnya di folder data.',
          ),
        ]),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Qwen3 0.6B · AI offline. Jawaban bisa keliru. Periksa angka di Laporan. Catatan tidak dikirim ke server AI.',
            style: TextStyle(
              color: context.colors.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}
