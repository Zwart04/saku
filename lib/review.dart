import 'package:flutter/material.dart';

import 'agent.dart';
import 'mascot.dart';
import 'models.dart';
import 'theme.dart';

Widget categoryIcon(String category) => CategoryBadge(category);

class ConfirmTab extends StatelessWidget {
  final List<PendingExpense> pendings;
  final bool notifOk;
  final String status;
  final ValueChanged<String> onAccept;
  final ValueChanged<String> onReject;
  final ValueChanged<PendingExpense> onEdit;
  final VoidCallback onAcceptAll;
  final VoidCallback onOpenSettings;

  const ConfirmTab({
    super.key,
    required this.pendings,
    required this.notifOk,
    required this.status,
    required this.onAccept,
    required this.onReject,
    required this.onEdit,
    required this.onAcceptAll,
    required this.onOpenSettings,
  });

  Future<void> _confirmAll(BuildContext context) async {
    final total = pendings.fold<int>(0, (sum, item) => sum + item.amount);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: C.card,
        title: const Text('Konfirmasi semua?'),
        content: Text(
            '${pendings.length} transaksi senilai ${formatRupiah(total)} akan masuk ke ringkasan pengeluaran.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Konfirmasi')),
        ],
      ),
    );
    if (confirmed == true && context.mounted) onAcceptAll();
  }

  @override
  Widget build(BuildContext context) {
    final count = pendings.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            itemCount: count + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Perlu dicek',
                          style: TextStyle(
                              color: C.ink,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1)),
                      SizedBox(height: 6),
                      Text(
                          'Cek transaksi dari notifikasi sebelum masuk ke ringkasan.',
                          style: TextStyle(color: C.inkSoft, fontSize: 15)),
                    ],
                  ),
                );
              }
              if (index == count + 1) {
                return Column(
                  children: [
                    if (count == 0) ...[
                      const SizedBox(height: 32),
                      const Mascot(size: 90, mood: Mood.happy),
                      const SizedBox(height: 12),
                      const Text('Tidak ada transaksi yang perlu dicek.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ],
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: onOpenSettings,
                      child: Text(notifOk
                          ? 'Atur akses notifikasi'
                          : 'Aktifkan pembaca notifikasi'),
                    ),
                  ],
                );
              }
              final pending = pendings[index - 1];
              const corner = Radius.circular(22);
              return Material(
                key: ValueKey(pending.id),
                color: C.panel,
                borderRadius: BorderRadius.vertical(
                  top: index == 1 ? corner : Radius.zero,
                  bottom: index == count ? corner : Radius.zero,
                ),
                child: Column(
                  children: [
                    if (index > 1) const Divider(indent: 16, endIndent: 16),
                    PendingRow(
                      pending: pending,
                      onAccept: () => onAccept(pending.id),
                      onReject: () => onReject(pending.id),
                      onEdit: onEdit,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (count > 0)
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 8, 20, 14),
            child: FilledButton(
              onPressed: () => _confirmAll(context),
              child: Text('Konfirmasi semua ($count)',
                  textAlign: TextAlign.center),
            ),
          ),
      ],
    );
  }
}

class PendingRow extends StatelessWidget {
  final PendingExpense pending;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final ValueChanged<PendingExpense> onEdit;

  const PendingRow({
    super.key,
    required this.pending,
    required this.onAccept,
    required this.onReject,
    required this.onEdit,
  });

  Future<void> _edit(BuildContext context) async {
    final result = await showModalBottomSheet<PendingExpense>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _EditSheet(pending),
    );
    if (result != null && context.mounted) onEdit(result);
  }

  @override
  Widget build(BuildContext context) {
    final date = pending.timestampDate;
    String two(int value) => value.toString().padLeft(2, '0');
    final day = DateUtils.isSameDay(date, DateTime.now())
        ? 'Hari ini'
        : '${two(date.day)}/${two(date.month)}/${date.year}';
    final time = '$day · ${two(date.hour)}:${two(date.minute)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              categoryIcon(pending.category),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        pending.merchant.isEmpty
                            ? 'Transaksi'
                            : pending.merchant,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    Text(time,
                        style: const TextStyle(fontSize: 12, color: C.inkSoft)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .38),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(formatRupiah(-pending.amount),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              Tooltip(
                message: 'Ubah nama dan kategori',
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                      backgroundColor: C.card,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      minimumSize: const Size(48, 34)),
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.expand_more_rounded, size: 16),
                  iconAlignment: IconAlignment.end,
                  label: Text(pending.category,
                      style: const TextStyle(fontSize: 13)),
                ),
              ),
              Wrap(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: C.inkSoft,
                        padding: const EdgeInsets.symmetric(horizontal: 8)),
                    onPressed: onReject,
                    child:
                        const Text('Abaikan', style: TextStyle(fontSize: 13)),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 12)),
                    onPressed: onAccept,
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('Benar', style: TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditSheet extends StatefulWidget {
  final PendingExpense item;
  const _EditSheet(this.item);

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late String name = widget.item.merchant.trim();
  late String category = widget.item.category;

  void _save() {
    final item = widget.item;
    Navigator.pop(
        context,
        PendingExpense(
          id: item.id,
          timestamp: item.timestamp,
          amount: item.amount,
          merchant: name,
          category: category,
          rawText: item.rawText,
          source: item.source,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return SafeArea(
      top: false,
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Ubah transaksi',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6)),
              const SizedBox(height: 6),
              Text(formatRupiah(-item.amount),
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w600)),
              if (item.rawText.isNotEmpty)
                Text(item.rawText,
                    style: const TextStyle(color: C.inkSoft, fontSize: 13)),
              const SizedBox(height: 18),
              TextFormField(
                initialValue: name,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Nama transaksi',
                  filled: true,
                  fillColor: C.panel,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none),
                ),
                onChanged: (value) => setState(() => name = value.trim()),
              ),
              const SizedBox(height: 20),
              const Text('Kategori',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, constraints) {
                final columns = (constraints.maxWidth /
                        MediaQuery.textScalerOf(context).scale(80))
                    .floor()
                    .clamp(1, 4);
                final width =
                    (constraints.maxWidth - 8 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in MoneyAgent.categories)
                      SizedBox(
                        width: width,
                        child: Semantics(
                          selected: category == option,
                          button: true,
                          child: InkWell(
                            onTap: () => setState(() => category = option),
                            borderRadius: BorderRadius.circular(16),
                            child: Ink(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: C.panel,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                    color: category == option
                                        ? C.ink
                                        : Colors.transparent,
                                    width: 2),
                              ),
                              child: Column(
                                children: [
                                  categoryIcon(option),
                                  const SizedBox(height: 6),
                                  Text(option,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              }),
              const SizedBox(height: 22),
              FilledButton(
                  onPressed: name.isEmpty ? null : _save,
                  child: const Text('Simpan')),
            ],
          ),
        ),
      ),
    );
  }
}
