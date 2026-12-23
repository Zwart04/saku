import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'models.dart';
import 'saku_channel.dart';
import 'theme.dart';

part 'wallet_editor.dart';
part 'wallet_face.dart';

const _channel = MethodChannel('saku/wallet');
const walletKinds = [
  'Bank',
  'Dompet digital',
  'Tunai',
  'Kartu kredit',
  'Investasi',
  'Pinjaman',
  'Lainnya',
];
Future<Uint8List?> walletIcon(String package) =>
    _channel.invokeMethod<Uint8List>('icon', package);

class WalletCard {
  final String id, name, kind, last4, package;
  final int balance, color, since;
  final bool included;
  final Uint8List? logo, cover;
  const WalletCard({
    required this.id,
    required this.name,
    required this.kind,
    required this.last4,
    required this.package,
    required this.balance,
    required this.color,
    required this.since,
    required this.included,
    required this.logo,
    required this.cover,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind,
    'last4': last4,
    'package': package,
    'balance': balance,
    'color': color,
    'since': since,
    'included': included,
    if (logo != null) 'logo': base64Encode(logo!),
    if (cover != null) 'cover': base64Encode(cover!),
  };
  factory WalletCard.fromJson(Map<String, dynamic> j) => WalletCard(
    id: j['id'],
    name: j['name'],
    kind: j['kind'],
    last4: j['last4'],
    package: j['package'],
    balance: j['balance'],
    color: j['color'],
    since: j['since'],
    included: j['included'],
    logo: j['logo'] == null ? null : base64Decode(j['logo']),
    cover: j['cover'] == null ? null : base64Decode(j['cover']),
  );
}

class WalletBook {
  final List<WalletCard> cards;
  final Map<String, String> links;
  const WalletBook(this.cards, this.links);
  static WalletBook decode(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    return WalletBook([
      for (final data in j['cards'] ?? []) WalletCard.fromJson(data),
    ], Map<String, String>.from(j['links'] ?? {}));
  }

  String encode() => jsonEncode({'cards': cards, 'links': links});
  String? owner(Expense e) {
    if (links.containsKey(e.id)) return links[e.id];
    if (e.source != 'notification') return null;
    for (final c in cards) {
      if (c.package.isNotEmpty && e.note == 'Dari ${c.package}') return c.id;
    }
    return null;
  }

  Map<String, int> balances(List<Expense> expenses) {
    final byId = {for (final c in cards) c.id: c};
    final result = {for (final c in cards) c.id: c.balance};
    for (final e in expenses) {
      final card = byId[owner(e)];
      if (card != null && e.timestamp > card.since)
        result[card.id] = result[card.id]! - e.amount;
    }
    return result;
  }

  int total(Map<String, int> amounts) =>
      cards.where((c) => c.included).fold(0, (sum, c) => sum + amounts[c.id]!);
}

class WalletTab extends StatefulWidget {
  final List<Expense> expenses;
  final bool ready;
  final VoidCallback onSettings;
  const WalletTab({
    super.key,
    required this.expenses,
    required this.ready,
    required this.onSettings,
  });
  @override
  State<WalletTab> createState() => _WalletTabState();
}

class _WalletTabState extends State<WalletTab> {
  WalletBook? book;
  bool hidden = true, failed = false, saving = false;
  late String folder;
  int index = 0;
  double drag = 0;
  @override
  void initState() {
    super.initState();
    if (widget.ready) _load();
  }

  @override
  void didUpdateWidget(WalletTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.ready && widget.ready) _load();
  }

  Future<void> _load() async {
    try {
      folder = (await _channel.invokeMethod<String>('folder'))!;
      final raw = await _channel.invokeMethod<String>('read', {
        'folder': folder,
      });
      final data = await compute(WalletBook.decode, raw!);
      if (mounted)
        setState(() {
          book = data;
          failed = false;
        });
    } on PlatformException {
      if (mounted) setState(() => failed = true);
    } on FormatException {
      if (mounted) setState(() => failed = true);
    } on TypeError {
      if (mounted) setState(() => failed = true);
    }
  }

  void notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> _save(WalletBook next, int selected) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final text = await compute(_encode, next);
      await _channel.invokeMethod<bool>('write', {
        'folder': folder,
        'content': text,
      });
      if (mounted)
        setState(() {
          book = next;
          index = selected;
        });
    } on PlatformException {
      if (mounted)
        notice('Gagal menyimpan dompet. Perubahan belum diterapkan.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  static String _encode(WalletBook book) => book.encode();
  Future<void> edit([WalletCard? initial]) async {
    final data = book!;
    final result = await Navigator.push<WalletCard>(
      context,
      MaterialPageRoute(
        builder: (_) => _WalletEditor(
          initial: initial,
          linked: {
            for (final c in data.cards)
              if (c.id != initial?.id && c.package.isNotEmpty) c.package,
          },
          currentBalance: data.balances(widget.expenses)[initial?.id] ?? 0,
        ),
      ),
    );
    if (result == null || !mounted) return;
    final cards = [...data.cards];
    if (initial == null) {
      cards.insert(0, result);
    } else {
      cards[index] = result;
    }
    await _save(WalletBook(cards, data.links), initial == null ? 0 : index);
  }

  Future<void> remove(WalletCard card) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus ${card.name}?'),
        content: const Text(
          'Saldo, gambar dan tautan kartu ini akan dihapus. Catatan pengeluaran tetap ada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus kartu'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    await _save(
      WalletBook(
        [...book!.cards]..remove(card),
        {...book!.links}..removeWhere((_, v) => v == card.id),
      ),
      0,
    );
  }

  Future<void> history(WalletCard card) async {
    final data = book!;
    final selected = await showModalBottomSheet<Expense>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        bool link = false;
        return StatefulBuilder(
          builder: (ctx, refresh) {
            final items = widget.expenses.where((e) {
              final id = data.owner(e);
              return link ? id == null || id.isEmpty : id == card.id;
            }).toList();
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * .68,
                child: Column(
                  children: [
                    ListTile(
                      title: Text(
                        card.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                      subtitle: Text(
                        link
                            ? 'Pilih pengeluaran yang belum terhubung.'
                            : 'Riwayat pengeluaran · ketuk untuk melepas tautan.',
                      ),
                      trailing: TextButton(
                        onPressed: () => refresh(() => link = !link),
                        child: Text(link ? 'Riwayat' : 'Tautkan'),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(
                        'Saldo dihitung sejak ${dateKeyOf(card.since)}. Transaksi sebelum saldo diatur hanya masuk riwayat.',
                        style: TextStyle(
                          fontSize: 13,
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: items.isEmpty
                          ? Center(
                              child: Text(
                                link
                                    ? 'Tidak ada pengeluaran lain.'
                                    : 'Belum ada transaksi.',
                              ),
                            )
                          : ListView.builder(
                              itemCount: items.length,
                              itemBuilder: (_, i) {
                                final e = items[i];
                                return ListTile(
                                  title: Text(e.merchant),
                                  subtitle: Text(
                                    '${e.dateKey} · ${e.category}',
                                  ),
                                  trailing: Text(
                                    hidden
                                        ? 'Rp ••••••'
                                        : formatRupiah(-e.amount),
                                  ),
                                  onTap: () => Navigator.pop(ctx, e),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (!mounted || selected == null) return;
    final unlink = data.owner(selected) == card.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(unlink ? 'Lepas dari kartu?' : 'Tautkan ke ${card.name}?'),
        content: Text(
          selected.timestamp <= card.since
              ? 'Saldo tidak berubah. Transaksi terjadi sebelum saldo diatur.'
              : unlink
              ? 'Saldo kartu akan bertambah kembali.'
              : 'Saldo kartu akan berkurang sesuai pengeluaran.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(unlink ? 'Lepas' : 'Tautkan'),
          ),
        ],
      ),
    );
    if (mounted && ok == true)
      await _save(
        WalletBook(data.cards, {
          ...data.links,
          selected.id: unlink ? '' : card.id,
        }),
        index,
      );
  }

  void move(int delta) =>
      setState(() => index = (index + delta) % book!.cards.length);
  @override
  Widget build(BuildContext context) {
    if (!widget.ready)
      return Center(
        child: FilledButton(
          onPressed: widget.onSettings,
          child: const Text('Pilih folder di Setelan'),
        ),
      );
    final data = book;
    if (data == null)
      return Center(
        child: failed
            ? TextButton(
                onPressed: _load,
                child: const Text('Dompet gagal dibaca. Coba lagi'),
              )
            : const CircularProgressIndicator(),
      );
    final cards = data.cards, n = cards.length;
    final amounts = data.balances(widget.expenses);
    final depth = math.min(3, n - 1);
    return AbsorbPointer(
      absorbing: saving,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Dompet',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                    if (n > 0)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                        ),
                        onPressed: () => edit(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text(
                          'Kartu baru',
                          style: TextStyle(fontSize: 14),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
                  decoration: BoxDecoration(
                    color: context.colors.surfaceContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total saldo · $n kartu',
                              style: TextStyle(
                                color: context.colors.onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                hidden
                                    ? 'Rp ••••••••'
                                    : formatRupiah(data.total(amounts)),
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: hidden
                            ? 'Tampilkan saldo'
                            : 'Sembunyikan saldo',
                        onPressed: () => setState(() => hidden = !hidden),
                        icon: Icon(
                          hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (saving) const LinearProgressIndicator(),
          if (n == 0)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  const Icon(Icons.account_balance_wallet_outlined, size: 58),
                  const SizedBox(height: 16),
                  const Text(
                    'Kartu opsional untuk memantau saldo bank, dompet digital, atau uang tunai. Isi saldo awal secara manual. Catatan dan laporan tetap bisa dipakai tanpa kartu.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => edit(),
                    child: const Text('Tambah kartu pertama'),
                  ),
                ],
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: LayoutBuilder(
                    builder: (_, box) {
                      final h = box.maxWidth / 1.6;
                      final step = box.maxWidth * 44 / 320;
                      return GestureDetector(
                        onVerticalDragStart: n < 2 ? null : (_) => drag = 0,
                        onVerticalDragUpdate: n < 2
                            ? null
                            : (details) => drag += details.delta.dy,
                        onVerticalDragEnd: n < 2
                            ? null
                            : (details) {
                                final velocity = details.primaryVelocity ?? 0;
                                if (drag.abs() >= 24 || velocity.abs() > 240) {
                                  move(
                                    (drag.abs() >= 24 ? drag : velocity) < 0
                                        ? 1
                                        : -1,
                                  );
                                }
                              },
                        child: SizedBox(
                          height: h + depth * step,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              for (int i = depth; i >= 0; i--)
                                AnimatedPositioned(
                                  key: ValueKey(cards[(index + i) % n].id),
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 260),
                                  curve: Curves.easeOutCubic,
                                  left: 0,
                                  right: 0,
                                  top: (depth - i) * step,
                                  height: h,
                                  child: Builder(
                                    builder: (_) {
                                      final c = cards[(index + i) % n];
                                      return DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            22,
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              blurRadius: 8,
                                              offset: Offset(0, 3),
                                              color: Colors.black12,
                                            ),
                                          ],
                                        ),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Semantics(
                                              button: true,
                                              label: i == 0
                                                  ? 'Riwayat ${c.name}'
                                                  : 'Pilih ${c.name}',
                                              child: GestureDetector(
                                                onTap: () => i == 0
                                                    ? history(c)
                                                    : move(i),
                                                child: _CardFace(
                                                  card: c,
                                                  amount: amounts[c.id]!,
                                                  hidden: hidden,
                                                ),
                                              ),
                                            ),
                                            if (i == 0)
                                              Positioned(
                                                top: 5,
                                                right: 5,
                                                child: IconButton.filled(
                                                  tooltip: 'Edit kartu',
                                                  style: IconButton.styleFrom(
                                                    backgroundColor:
                                                        Colors.black45,
                                                    foregroundColor:
                                                        Colors.white,
                                                  ),
                                                  onPressed: () => edit(c),
                                                  icon: const Icon(
                                                    Icons.edit_outlined,
                                                    size: 20,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  if (n > 1) ...[
                    IconButton(
                      tooltip: 'Kartu sebelumnya',
                      onPressed: () => move(-1),
                      icon: const Icon(Icons.keyboard_arrow_up),
                    ),
                    Text(
                      '${index + 1}/$n',
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Kartu berikutnya',
                      onPressed: () => move(1),
                      icon: const Icon(Icons.keyboard_arrow_down),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => history(cards[index]),
                      child: const Text('Riwayat'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Hapus kartu',
                    onPressed: () => remove(cards[index]),
                    icon: const Icon(Icons.delete_outline, size: 21),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
