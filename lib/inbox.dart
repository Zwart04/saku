import 'agent.dart';
import 'models.dart';
import 'saku_channel.dart';
import 'store.dart';

Future<String?> recordNotification(
  Map raw,
  SakuRepo repo,
  List<String> packages,
  bool autoAdd,
  bool ready,
  List<Expense> expenses,
  List<PendingExpense> pendings,
) async {
  final receipt = raw['receipt'];
  if (receipt is! String) return null;
  final pkg = raw['package'];
  final stamp = raw['timestamp'];
  final key = raw['key'];
  final all = packages.contains('*');
  if (stamp is! int ||
      key is! String ||
      pkg is! String ||
      (!all && !packages.contains(pkg)))
    return null;
  final title = raw['title']?.toString() ?? '';
  final text = raw['text']?.toString() ?? '';
  final parsed = MoneyAgent.parseNotification(title, text);
  final id = 'notif-$key-$stamp';
  if (parsed == null ||
      expenses.any((e) => e.id == id) ||
      pendings.any((p) => p.id == id)) {
    await SakuChannel.acknowledge(receipt);
    return null;
  }
  if (!ready) return 'Transaksi menunggu folder. Pilih folder di Setelan.';
  final (amount, merchant) = parsed;
  final category = MoneyAgent.personalCategory(
    merchant,
    expenses,
    MoneyAgent.guessNotifCategory('$merchant $title $text'),
  );
  final note = 'Dari $pkg';
  final direct = autoAdd && !all;
  final saved = direct
      ? await repo.add(
          Expense(
            id: id,
            timestamp: stamp,
            amount: amount,
            category: category,
            merchant: merchant,
            note: note,
            source: 'notification',
          ),
        )
      : await repo.addPending(
          PendingExpense(
            id: id,
            timestamp: stamp,
            amount: amount,
            category: category,
            merchant: merchant,
            rawText: note,
            source: 'notification',
          ),
        );
  if (!saved) return 'Transaksi belum tersimpan. Periksa akses folder.';
  await SakuChannel.apps.invokeMethod<void>('receipt', {
    'id': receipt,
    'package': pkg,
    'amount': amount,
    'category': category,
    'merchant': text.contains(merchant) ? merchant : '',
    'direct': direct,
  });
  return '${direct ? "Tercatat" : "Perlu dicek"} · ${formatRupiah(amount)} · $category';
}
