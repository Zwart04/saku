import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'saku_channel.dart';

class SakuStore {
  SharedPreferences? _prefs;

  static const String kExpensesFile = 'expenses.json';
  static const String kPendingFile = 'pending.json';
  static const String kDashboardFile = 'dashboard.json';
  static const String kExportFile = 'money_agent_export.csv';

  Future<SharedPreferences> _p() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<bool> get onboarded async =>
      (await _p()).getBool('onboarded') ?? false;

  Future<void> setOnboarded(bool v) async =>
      (await _p()).setBool('onboarded', v);

  Future<bool> get autoAddNotifications async =>
      (await _p()).getBool('auto_add') ?? false;

  Future<void> setAutoAddNotifications(bool v) async =>
      (await _p()).setBool('auto_add', v);

  /// Cek langsung ke native (akses notifikasi bisa berubah dari luar aplikasi).
  Future<bool> notifAccessGranted() => SakuChannel.notifAccessGranted();

  static const _whitelist = 'notifs_whitelist';

  Future<List<String>> getWhitelist() async {
    final prefs = await _p();
    final packages = await SakuChannel.getWhitelist();
    if (packages == null) return <String>[];
    packages.sort();
    if (!listEquals(prefs.getStringList(_whitelist), packages)) {
      await prefs.setStringList(_whitelist, packages);
    }
    return packages;
  }

  Future<bool> setWhitelist(List<String> packages) async {
    final selected = packages.toSet().toList()..sort();
    if (!await SakuChannel.setWhitelist(selected)) return false;
    return (await _p()).setStringList(_whitelist, selected);
  }

  Future<String> folderNameText() async {
    final name = await SakuChannel.folderName();
    return name ?? '(belum ada)';
  }

  Future<bool> ensureFolder() async {
    if (!await SakuChannel.folderReady()) return false;
    return SakuChannel.ensureFiles();
  }

  Future<bool> bootstrapFromFolder() => ensureFolder();
}

/// Perekam data pengeluaran — jembatan FolderStore (native SAF) + JSON.
class SakuRepo {
  final SakuStore store;

  SakuRepo(this.store);

  Future<List<Expense>> expenses() async {
    final raw = await SakuChannel.readFile(SakuStore.kExpensesFile) ?? '';
    final list = JsonSerde.expensesFromJson(raw);
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  // Jangan menimpa data yang gagal dibaca atau JSON yang rusak.
  Future<List<T>?> _editable<T>(
    String file,
    List<T> Function(String) decode,
  ) async {
    final raw = await SakuChannel.readFile(file);
    if (raw == null) return null;
    final list = decode(raw);
    if (list.isEmpty && !RegExp(r'^\s*\[\s*\]\s*$').hasMatch(raw)) return null;
    return list;
  }

  Future<bool> add(Expense e) => addMany([e]);

  Future<bool> addMany(List<Expense> more) async {
    final list = await _editable(
      SakuStore.kExpensesFile,
      JsonSerde.expensesFromJson,
    );
    if (list == null) return false;
    if (more.length == 1 &&
        more.first.source == 'notification' &&
        list.any((e) => e.id == more.first.id))
      return true;
    list.addAll(more);
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return SakuChannel.writeFile(
      SakuStore.kExpensesFile,
      JsonSerde.expensesToJson(list),
    );
  }

  Future<bool> remove(String id) async {
    final list = await _editable(
      SakuStore.kExpensesFile,
      JsonSerde.expensesFromJson,
    );
    if (list == null) return false;
    list.removeWhere((e) => e.id == id);
    return SakuChannel.writeFile(
      SakuStore.kExpensesFile,
      JsonSerde.expensesToJson(list),
    );
  }

  Future<List<PendingExpense>> pending() async {
    final raw = await SakuChannel.readFile(SakuStore.kPendingFile) ?? '';
    final list = JsonSerde.pendingsFromJson(raw);
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  Future<bool> _savePending(List<PendingExpense> list) => SakuChannel.writeFile(
    SakuStore.kPendingFile,
    JsonSerde.pendingsToJson(list),
  );

  Future<bool> addPending(PendingExpense p) async {
    final list = await _editable(
      SakuStore.kPendingFile,
      JsonSerde.pendingsFromJson,
    );
    if (list == null) return false;
    if (list.any((x) => x.id == p.id)) return true;
    list.add(p);
    return _savePending(list);
  }

  Future<bool> updatePending(PendingExpense edited) async {
    final list = await _editable(
      SakuStore.kPendingFile,
      JsonSerde.pendingsFromJson,
    );
    if (list == null) return false;
    final index = list.indexWhere((p) => p.id == edited.id);
    if (index == -1) return false;
    list[index] = edited;
    return _savePending(list);
  }

  Future<bool> acceptPending(String id) async {
    final list = await _editable(
      SakuStore.kPendingFile,
      JsonSerde.pendingsFromJson,
    );
    if (list == null) return false;
    final index = list.indexWhere((x) => x.id == id);
    if (index == -1) return false;
    final p = list.removeAt(index);
    // Gunakan ID tetap agar percobaan ulang tidak mencatat dua kali.
    final saved = await _editable(
      SakuStore.kExpensesFile,
      JsonSerde.expensesFromJson,
    );
    if (saved == null) return false;
    if (!saved.any((e) => e.id == p.id)) {
      saved.add(
        Expense(
          id: p.id,
          amount: p.amount,
          category: p.category,
          merchant: p.merchant,
          note: p.rawText,
          source: p.source,
          timestamp: p.timestamp,
        ),
      );
      if (!await SakuChannel.writeFile(
        SakuStore.kExpensesFile,
        JsonSerde.expensesToJson(saved),
      )) {
        return false;
      }
    }
    return _savePending(list);
  }

  Future<bool> rejectPending(String id) async {
    final list = await _editable(
      SakuStore.kPendingFile,
      JsonSerde.pendingsFromJson,
    );
    if (list == null) return false;
    list.removeWhere((x) => x.id == id);
    return _savePending(list);
  }

  Future<List<CardDef>> dashboard() async {
    final raw = await SakuChannel.readFile(SakuStore.kDashboardFile) ?? '';
    final cards = JsonSerde.cardsFromJson(raw);
    if (cards.isEmpty) return getDefaultDashboard();
    return cards;
  }

  Future<bool> saveDashboard(List<CardDef> cards) => SakuChannel.writeFile(
    SakuStore.kDashboardFile,
    JsonSerde.cardsToJson(cards),
  );

  Future<bool> exportCsv() async {
    final list = await _editable(
      SakuStore.kExpensesFile,
      JsonSerde.expensesFromJson,
    );
    if (list == null) return false;
    list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final csv = StringBuffer(
      'tanggal,jumlah,kategori,merchant,catatan,sumber\r\n',
    );
    for (final e in list) {
      csv.write(
        '${e.dateKey},${e.amount},${_csv(e.category)},${_csv(e.merchant)},${_csv(e.note)},${_csv(e.source)}\r\n',
      );
    }
    return SakuChannel.writeFile(SakuStore.kExportFile, csv.toString());
  }

  static final _formula = RegExp(r'^\s*[=+@-]');
  String _csv(String v) {
    final safe = _formula.hasMatch(v) ? "'$v" : v;
    return '"${safe.replaceAll('"', '""')}"';
  }

  Future<int> totalToday() async {
    final all = await expenses();
    final todayStart = DateTime.now();
    final start = DateTime(todayStart.year, todayStart.month, todayStart.day);
    var sum = 0;
    for (final e in all) {
      if (!e.timestampDate.isBefore(start)) {
        sum += e.amount;
      }
    }
    return sum;
  }
}
