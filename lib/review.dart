import 'package:flutter/material.dart';

import 'agent.dart';
import 'mascot.dart';
import 'models.dart';
import 'theme.dart';
import 'wallet.dart' show walletIcon;
import 'saku_channel.dart';
import 'dart:typed_data';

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
        backgroundColor: context.colors.brightness == Brightness.dark
            ? context.colors.surfaceContainer
            : context.colors.surface,
        title: const Text('Konfirmasi semua?'),
        content: Text(
          '${pendings.length} transaksi senilai ${formatRupiah(total)} akan masuk ke ringkasan pengeluaran.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Konfirmasi'),
          ),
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
                return Padding(
                  padding: const EdgeInsets.only(bottom: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Perlu dicek',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        status.isEmpty
                            ? 'Dari notifikasi bank dan dompet.\nCek kategorinya, lalu konfirmasi.'
                            : status,
                        style: TextStyle(
                          color: context.colors.onSurfaceVariant,
                          fontSize: 15,
                        ),
                      ),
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
                      const Text(
                        'Tidak ada transaksi yang perlu dicek.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: onOpenSettings,
                      child: Text(
                        notifOk
                            ? 'Atur akses notifikasi'
                            : 'Aktifkan pembaca notifikasi',
                      ),
                    ),
                  ],
                );
              }
              final pending = pendings[index - 1];
              final day = pending.timestampDate;
              final newDay =
                  index == 1 ||
                  !DateUtils.isSameDay(day, pendings[index - 2].timestampDate);
              return Column(
                key: ValueKey(pending.id),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (newDay)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Text(
                        DateUtils.isSameDay(day, DateTime.now())
                            ? 'Hari ini'
                            : dateKeyOf(pending.timestamp),
                        style: TextStyle(
                          color: context.colors.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  Material(
                    color: context.colors.surfaceContainer,
                    borderRadius: BorderRadius.circular(18),
                    child: PendingRow(
                      pending: pending,
                      onAccept: () => onAccept(pending.id),
                      onReject: () => onReject(pending.id),
                      onEdit: onEdit,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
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
              child: Text(
                'Konfirmasi semua ($count)',
                textAlign: TextAlign.center,
              ),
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
    final result = await showDialog<PendingExpense>(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        backgroundColor: context.colors.brightness == Brightness.dark
            ? context.colors.surfaceContainer
            : context.colors.surface,
        clipBehavior: Clip.antiAlias,
        child: _EditSheet(
          pending,
          onReject: () {
            Navigator.pop(ctx);
            onReject();
          },
        ),
      ),
    );
    if (result != null && context.mounted) onEdit(result);
  }

  @override
  Widget build(BuildContext context) {
    final date = pending.timestampDate;
    String two(int value) => value.toString().padLeft(2, '0');
    final time = '${two(date.hour)}.${two(date.minute)}';
    final package = pending.rawText.startsWith('Dari ')
        ? pending.rawText.substring(5)
        : '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  categoryIcon(pending.category),
                  if (package.isNotEmpty)
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: _SourceLogo(package),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pending.merchant.isEmpty ? 'Transaksi' : pending.merchant,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    _SourceName(package, time),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .36,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatRupiah(-pending.amount),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: context.colors.surfaceContainerHighest,
                    minimumSize: const Size(48, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                  ),
                  onPressed: () => _edit(context),
                  child: Row(
                    children: [
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          pending.category,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      const Icon(Icons.expand_more, size: 16),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: onAccept,
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Benar', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SourceName extends StatefulWidget {
  final String package, time;
  const _SourceName(this.package, this.time);
  @override
  State<_SourceName> createState() => _SourceNameState();
}

class _SourceNameState extends State<_SourceName> {
  late final name = widget.package.isEmpty
      ? null
      : SakuChannel.apps.invokeMethod<String>('label', widget.package);
  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: name,
    builder: (_, snapshot) => Text(
      widget.package.isEmpty
          ? widget.time
          : '${snapshot.data ?? widget.package} · ${widget.time}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, color: context.colors.onSurfaceVariant),
    ),
  );
}

class _SourceLogo extends StatefulWidget {
  final String package;
  const _SourceLogo(this.package);
  @override
  State<_SourceLogo> createState() => _SourceLogoState();
}

class _SourceLogoState extends State<_SourceLogo> {
  late final icon = walletIcon(widget.package);
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: icon,
    builder: (_, snapshot) => snapshot.data == null
        ? const SizedBox.shrink()
        : CircleAvatar(
            backgroundColor: Colors.white,
            radius: 9,
            child: ClipOval(
              child: Image.memory(snapshot.data!, width: 16, height: 16),
            ),
          ),
  );
}

class _EditSheet extends StatefulWidget {
  final PendingExpense item;
  final VoidCallback onReject;
  const _EditSheet(this.item, {required this.onReject});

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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  categoryIcon(category),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatRupiah(-item.amount),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextFormField(
                initialValue: name,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Nama transaksi',
                  filled: true,
                  fillColor: context.colors.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (value) => setState(() => name = value.trim()),
              ),
              const SizedBox(height: 20),
              const Text(
                'Kategori',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns =
                      (constraints.maxWidth /
                              MediaQuery.textScalerOf(context).scale(65))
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
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: category == option
                                              ? context.colors.onSurface
                                              : Colors.transparent,
                                          width: 2,
                                        ),
                                      ),
                                      child: categoryIcon(option),
                                    ),
                                    const SizedBox(height: 6),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        option,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: context.colors.surfaceContainerHighest,
                        foregroundColor: context.colors.onSurface,
                      ),
                      onPressed: widget.onReject,
                      child: const Text('Abaikan'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: name.isEmpty ? null : _save,
                      child: const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
