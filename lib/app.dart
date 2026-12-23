import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'agent.dart';
import 'ai_model.dart';
import 'inbox.dart';
import 'local_ai.dart';
import 'models.dart';
import 'ocr.dart';
import 'onboarding.dart';
import 'quick_add.dart';
import 'review.dart';
import 'saku_channel.dart';
import 'store.dart';
import 'tabs.dart';
import 'voice.dart';
import 'wallet.dart';

class SakuRoot extends StatefulWidget {
  final SakuStore store;
  final SakuRepo repo;
  const SakuRoot({super.key, required this.store, required this.repo});
  @override
  State<SakuRoot> createState() => _SakuRootState();
}

class _SakuRootState extends State<SakuRoot> with WidgetsBindingObserver {
  int tab = 0;
  bool? onboarded;
  bool notifOk = false, autoAdd = false, ready = false;
  List<String> packages = [];
  List<Expense> expenses = [];
  List<PendingExpense> pendings = [];
  List<CardDef> cards = [];
  final chats = <ChatMessage>[];
  var ai = LocalAi();
  final model = AiModel();
  bool answering = false;
  bool quickAddOpen = false;
  final voice = VoiceHelper();
  StreamSubscription<Object?>? notifications;
  Future<void> writes = Future.value();
  static const saveError =
      'Belum tersimpan. Periksa izin folder di Pengaturan.';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(model.init());
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    notifications?.cancel();
    model.dispose();
    unawaited(ai.dispose());
    voice.dispose();
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    if (answering) {
      ai.stop();
    } else {
      _releaseAi();
    }
  }

  void _releaseAi() {
    unawaited(ai.dispose());
    ai = LocalAi();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !answering) _releaseAi();
    if (state == AppLifecycleState.resumed) {
      _refreshAccess();
      if (onboarded == true) _queue(_sync);
    }
  }

  Future<void> _refreshAccess() async {
    final ok = await widget.store.notifAccessGranted();
    if (mounted) setState(() => notifOk = ok);
  }

  Future<void> _init() async {
    if (!await widget.store.onboarded) {
      if (mounted) setState(() => onboarded = false);
      return;
    }
    packages = await widget.store.getWhitelist();
    autoAdd = await widget.store.autoAddNotifications;
    await _refreshAccess();
    await _reload();
    if (!mounted) return;
    setState(() => onboarded = true);
    notifications ??= SakuChannel.notifStream.receiveBroadcastStream().listen(
      (event) => _queue(() => _notification(event)),
      onError: (Object error) => _notice('Pembaca notifikasi tidak tersedia.'),
    );
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // All edits read and replace a JSON file. Do not let a notification race a chat save.
  void _queue(Future<void> Function() action) {
    writes = writes.then((_) => action()).onError((
      Object error,
      StackTrace stack,
    ) {
      _notice(saveError);
    });
  }

  Future<void> _reload() async {
    ready = await widget.store.ensureFolder();
    final e = await widget.repo.expenses();
    final p = await widget.repo.pending();
    final c = await widget.repo.dashboard();
    if (!mounted) return;
    setState(() {
      expenses = e;
      pendings = p;
      cards = c;
    });
    await SakuChannel.updateWidget(todayTotal(e, DateTime.now()));
  }

  Future<void> _sync() async {
    await _reload();
    if (mounted) await SakuChannel.syncNotifications();
  }

  Future<void> _notification(Object? raw) async {
    if (raw is! Map || !mounted) return;
    if (raw['quickAdd'] == true) {
      if (answering) return _notice('Hentikan jawaban AI sebelum mencatat.');
      if (!ready) {
        setState(() => tab = 4);
        return _notice('Pilih folder untuk menyimpan catatan.');
      }
      unawaited(_showQuickAdd());
      return;
    }
    if (raw['isTest'] == true) {
      _notice('Notifikasi uji diterima. Tidak masuk pengeluaran.');
      return;
    }
    if (raw['tab'] == 1 || raw['tab'] == 3) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      setState(() => tab = raw['tab'] as int);
      return;
    }
    final message = await recordNotification(
      raw,
      widget.repo,
      packages,
      autoAdd,
      ready,
      expenses,
      pendings,
    );
    if (message == null || !mounted) return;
    await _reload();
    _notice(message);
  }

  Future<void> _answer(String text) async {
    final question = text.replaceFirst(
      RegExp(r'^ai:\s*', caseSensitive: false),
      '',
    );
    if (question.isEmpty || utf8.encode(question).length > 512) {
      setState(
        () => chats.add(
          const ChatMessage(
            true,
            'Tulis pertanyaan singkat, maksimal 512 byte.',
          ),
        ),
      );
      return;
    }
    if (!model.ready) {
      answering = true;
      await model.show(context);
      if (!mounted) return;
      answering = false;
      if (!model.ready) {
        setState(
          () => chats.add(
            ChatMessage(
              true,
              model.busy
                  ? 'Unduhan berjalan. Kirim ulang pertanyaan setelah AI siap.'
                  : 'Unduh AI untuk saran. Catat dan rekap tetap bisa digunakan.',
            ),
          ),
        );
        return;
      }
    }
    final index = chats.length;
    setState(() {
      answering = true;
      chats.add(const ChatMessage(true, 'Menyiapkan AI di HP…'));
    });
    final reply = StringBuffer();
    try {
      final refresh = Stopwatch();
      ChatMessage response() => ChatMessage(
        true,
        'AI offline · ${reply.toString().trimLeft().replaceAll('**', '')}',
      );
      await for (final part in ai.answer(model.path!, question)) {
        if (!mounted) return;
        reply.write(part);
        if (refresh.isRunning && refresh.elapsedMilliseconds < 180) continue;
        setState(() => chats[index] = response());
        refresh
          ..reset()
          ..start();
      }
      if (mounted) {
        chats[index] = reply.isEmpty
            ? const ChatMessage(true, 'Tidak ada jawaban. Coba lagi.')
            : response();
      }
    } catch (error) {
      if (mounted) {
        chats[index] = const ChatMessage(
          true,
          'AI offline tidak bisa menjawab. Coba lagi dengan pertanyaan lebih pendek.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          if (ai.cancelled) {
            chats[index] = const ChatMessage(true, 'Jawaban dihentikan.');
          }
          answering = false;
        });
        if (ai.cancelled ||
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused)
          _releaseAi();
      }
    }
  }

  void _send(String text, {List<ParsedItem>? items, String source = 'manual'}) {
    if (text.trim().isEmpty || !mounted || answering) return;
    _queue(() async {
      if (!mounted) return;
      setState(() {
        tab = 0;
        chats.add(ChatMessage(false, text));
      });
      final result = items == null
          ? MoneyAgent.run(text, expenses, cards)
          : MoneyAgent.recordItems(items, expenses, source: source);
      final message = switch (result) {
        AgentQuestion() =>
          answering ? 'Tunggu jawaban sebelumnya selesai.' : null,
        AgentRecorded() =>
          await widget.repo.addMany(result.expenses)
              ? result.message
              : saveError,
        AgentDashboardUpdated() =>
          await widget.repo.saveDashboard(result.cards)
              ? result.message
              : saveError,
        AgentInfo() when result.isReport && !ready =>
          'Pilih folder data di Setelan agar laporan bisa dibaca.',
        AgentInfo() when result.isReport && pendings.isNotEmpty =>
          '${result.message}\nBelum dihitung: ${pendings.length} draf di tab Cek (semua periode).',
        AgentInfo() => result.message,
      };
      if (message == null) {
        unawaited(_answer(text));
        return;
      }
      if (mounted) setState(() => chats.add(ChatMessage(true, message)));
      if (result is AgentRecorded || result is AgentDashboardUpdated)
        await _reload();
    });
  }

  void _save(Future<bool> Function() operation) => _queue(() async {
    if (!await operation()) _notice(saveError);
    await _reload();
  });

  Future<void> _chooseApps() async {
    final picked = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationAppPicker(initial: packages),
      ),
    );
    if (picked == null || !mounted) return;
    if (!await widget.store.setWhitelist(picked))
      return _notice('Pilihan aplikasi gagal disimpan.');
    if (mounted) setState(() => packages = picked);
  }

  Future<void> _guide() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => NotificationGuide(packages: packages)),
    );
    if (mounted) await _refreshAccess();
  }

  @override
  Widget build(BuildContext context) {
    if (onboarded == null)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!onboarded!)
      return OnboardingGate(
        store: widget.store,
        onDone: (selection) async {
          if (!await widget.store.setWhitelist(selection))
            return _notice('Pilihan aplikasi gagal disimpan.');
          await widget.store.setOnboarded(true);
          if (mounted) await _init();
        },
      );
    final drafts = pendings;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch (tab) {
          0 => AgentTab(
            model: model,
            chats: chats,
            expenses: expenses,
            ready: ready,
            onSend: _send,
            onStop: answering ? ai.stop : null,
            onQuickAdd: _showQuickAdd,
            onScan: _openScan,
            onSummary: () => setState(() => tab = 1),
            onSettings: () => setState(() => tab = 4),
          ),
          1 => DashboardTab(
            expenses: expenses,
            cards: cards,
            onDeleteCard: (card) {
              if (cards.length == 1)
                return _notice('Sisakan satu kartu laporan.');
              _save(
                () => widget.repo.saveDashboard(
                  cards.where((c) => c.id != card.id).toList(),
                ),
              );
            },
          ),
          2 => WalletTab(
            expenses: expenses,
            ready: ready,
            onSettings: () => setState(() => tab = 4),
          ),
          3 => ConfirmTab(
            pendings: drafts,
            notifOk: notifOk,
            status: !ready
                ? 'Pilih folder di Setelan untuk menyimpan transaksi.'
                : packages.isEmpty
                ? 'Pilih sumber transaksi di Setelan → Aplikasi pilihan.'
                : !notifOk
                ? 'Izinkan akses notifikasi agar Saku bisa membaca transaksi.'
                : '',
            onOpenSettings: _guide,
            onAccept: (id) => _save(() => widget.repo.acceptPending(id)),
            onReject: (id) => _save(() => widget.repo.rejectPending(id)),
            onEdit: (p) => _save(() => widget.repo.updatePending(p)),
            onAcceptAll: () => _save(() async {
              for (final p in drafts) {
                if (!await widget.repo.acceptPending(p.id)) return false;
              }
              return true;
            }),
          ),
          _ => SettingsTab(
            model: model,
            ready: ready,
            notifOk: notifOk,
            selected: packages.length,
            allApps: packages.contains('*'),
            autoAdd: autoAdd,
            onGuide: _guide,
            onApps: _chooseApps,
            onFolder: () async {
              if (answering)
                return _notice('Hentikan jawaban AI sebelum mengganti folder.');
              _queue(() async {
                if (await SakuChannel.pickFolder() && mounted) {
                  chats.clear();
                  ai.clearHistory();
                  await _sync();
                }
              });
            },
            onAutoAdd: (enabled) async {
              await widget.store.setAutoAddNotifications(enabled);
              if (mounted) setState(() => autoAdd = enabled);
            },
            onTest: () async {
              if (!await SakuChannel.sendTestNotification())
                _notice('Periksa izin akses dan pengiriman notifikasi.');
            },
            onExport: () => _queue(
              () async => _notice(
                await widget.repo.exportCsv()
                    ? 'CSV tersimpan di folder data.'
                    : 'Ekspor gagal.',
              ),
            ),
            onReload: () => _queue(_sync),
          ),
        },
      ),
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.chat_bubble_outline_rounded),
                  selectedIcon: Icon(Icons.chat_bubble_rounded),
                  label: 'Chat',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bar_chart_rounded),
                  label: 'Laporan',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.account_balance_wallet_outlined),
                  selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                  label: 'Dompet',
                ),
                NavigationDestination(
                  icon: Badge.count(
                    count: drafts.length,
                    isLabelVisible: drafts.isNotEmpty,
                    child: const Icon(Icons.inbox_outlined),
                  ),
                  label: 'Cek',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.tune_rounded),
                  label: 'Setelan',
                ),
              ],
            ),
    );
  }

  Future<void> _showQuickAdd() async {
    if (quickAddOpen) return;
    quickAddOpen = true;
    final command = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: QuickAddSheet(voice: voice),
      ),
    ).whenComplete(() => quickAddOpen = false);
    if (!mounted || command == null) return;
    if (command == '::scan') {
      await _openScan();
    } else {
      _send(command, items: MoneyAgent.parseExpenseItems(command));
    }
  }

  Future<void> _openScan() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final scanner = BillScanner();
    try {
      final lines = await scanner.scanFromPath(picked.path);
      if (!mounted) return;
      final selected = await showModalBottomSheet<List<ParsedItem>>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => ScanConfirmSheet(lines: lines),
      );
      if (selected == null || selected.isEmpty) return;
      _send(
        selected.map((item) => item.rawSegment).join('\n'),
        source: 'scan',
        items: selected,
      );
    } finally {
      await scanner.dispose();
    }
  }
}
