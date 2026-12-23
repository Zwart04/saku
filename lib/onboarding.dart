import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'mascot.dart';
import 'notification_controls.dart';
import 'saku_channel.dart';
import 'store.dart';
import 'theme.dart';
import 'wallet.dart' show walletIcon;

// Match Android IDs exactly. Display names are neither unique nor trustworthy.
const _financePackages = {
  'id.dana',
  'ovo.id',
  'com.gojek.gopay',
  'com.gojek.gopaymerchant',
  'com.shopeepay.id',
  'com.telkom.mwallet', // LinkAja
  'com.bca',
  'com.bca.mybca.omni.android',
  'com.bcadigital.blu',
  'id.co.bri.brimo',
  'id.co.bri.merchant',
  'id.bmri.livin',
  'id.bmri.livinmerchant',
  'id.bni.wondr',
  'id.co.bni.sms', // BNI SMS Banking
  'com.bsm.activity2', // BSI Mobile
  'co.id.bankbsi.superapp', // BYOND
  'co.id.bankbsi.qrismerchant',
  'id.co.cimbniaga.mobile.android',
  'net.myinfosys.PermataMobileX',
  'com.jago.digitalBanking',
  'com.btpn.dc', // Jenius
  'id.co.bankbkemobile.digitalbank', // SeaBank
  'com.bnc.finance', // neobank
  'com.alloapp.yump',
  'bjj.bank.digital.indo.prod', // Bank Saqu
  'id.co.bankfama.android', // Superbank
  'com.muamalatdin',
  'com.dbank.mobile', // D-Bank PRO
  'id.co.bankmas.bebas.retail',
  'id.co.bankmas.bebas.merchant',
  'com.dwidasa.bmas.mbqris.android',
  'id.co.btn.mobilebanking.android',
  'com.btn.btnmerchant',
  'com.msmile.bankmega',
  'com.megasyariah',
  'com.dokuwallet.android',
  'id.com.uiux.mobile',
  'com.mbb.titan.id',
  'id.co.bankraya.apps',
  'com.krom.android',
  'id.aladinbank.mobile',
  'com.simas.mobile.SimobiPlus',
  'com.simas.mobile.SimasMerchant',
  'com.dev.jakone.mbanking',
  'co.id.bankjatim.newjconnectmobile',
  'com.dwidasa.bjtm.mb.android',
  'com.bjbsmb',
  'gurilap.bjbmobile',
  'com.mobilemaslahah',
  'co.id.newmb.btnsyariah',
  'com.bca.sakuku',
  'com.uob.id.digitalbank',
  'com.panin.mobilepanin',
  'com.panin.mypanin',
  'com.paninbank.paninmerchant',
  'com.bankbtpns.mobilebanking',
  'com.bmri.kopramobile',
  'id.ocbc.merchant',
  'com.ocbcnisp.onemobileapp',
  'com.finaccel.android',
  'id.flip',
  'com.bibit.bibitid',
  'com.stockbit.android',
  'id.co.bri.brilinkmobile',
  'com.isaku.app',
  'com.ottocash',
  'com.shopeepay.merchant.id',
};

Future<List<Map<String, String>>> _installedApps() async {
  final apps = await SakuChannel.listInstalledApps();
  apps.removeWhere((app) => app['package']!.isEmpty || app['package'] == '*');
  return apps;
}

String _appLabel(Map<String, String> app) =>
    app['label']!.isEmpty ? app['package']! : app['label']!;

class OnboardingGate extends StatefulWidget {
  final SakuStore store;
  final ValueChanged<List<String>> onDone;

  const OnboardingGate({super.key, required this.store, required this.onDone});

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  String? _folder;
  List<String>? _picked;
  String? _suggestion;

  @override
  void initState() {
    super.initState();
    _loadSelection();
    _loadFolder();
  }

  Future<void> _loadSelection() async {
    final saved = await widget.store.getWhitelist();
    if (!mounted) return;
    if (saved.isNotEmpty) {
      setState(() => _picked = saved);
      return;
    }
    final apps = await _installedApps();
    if (!mounted) return;
    final matches = {
      for (final app in apps)
        if (_financePackages.contains(app['package']))
          app['package']!: _appLabel(app),
    };
    setState(() {
      _picked = matches.keys.toList();
      if (matches.isNotEmpty) _suggestion = matches.values.join(', ');
    });
  }

  Future<void> _loadFolder() async {
    final ready = await widget.store.ensureFolder();
    final name = ready ? await widget.store.folderNameText() : null;
    if (mounted) setState(() => _folder = name);
  }

  Future<void> _pickFolder() async {
    final ok = await SakuChannel.pickFolder();
    if (!mounted) return;
    if (ok) {
      await _loadFolder();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Folder tidak berubah. Pilih folder yang bisa ditulis.',
          ),
        ),
      );
    }
  }

  Future<void> _start() async {
    final picked = _picked!;
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => _SetupPage(
          action: 'Buka Saku',
          onPressed: () => Navigator.pop(context, true),
          children: [
            _LipatGuide(
              _folder == null
                  ? 'Mode jelajah. Untuk menyimpan, buka Setelan lalu pilih folder.'
                  : 'Siap mencatat! Coba ketik “kopi 18 ribu” di Chat.',
            ),
            const _Heading(
              '2/2 · Izin & pintasan',
              'Semua opsional. Ketuk Buka Saku untuk melewati langkah ini. Kamu bisa kembali lewat Setelan.',
            ),
            if (picked.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '${picked.contains('*') ? 'Semua aplikasi' : '${picked.length} aplikasi dipilih'}. Aktifkan Pembaca notifikasi untuk membuat draf. Konfirmasi di tab Cek agar masuk laporan.',
                  style: _caption(context),
                ),
              ),
            _Panel(
              child: NotificationControls(
                ready: _folder != null,
                hasApps: picked.isNotEmpty,
                onGuide: () => Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NotificationGuide(packages: picked),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && done == true) widget.onDone(picked);
  }

  Future<void> _chooseApps() async {
    final selected = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationAppPicker(initial: _picked!),
      ),
    );
    if (mounted && selected != null) {
      setState(() {
        _picked = selected;
        _suggestion = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = _picked?.length ?? 0;
    return _SetupPage(
      back: false,
      action: _folder == null ? 'Pilih folder' : 'Lanjut ke izin dan pintasan',
      onPressed: _folder == null
          ? _pickFolder
          : _picked == null
          ? null
          : _start,
      secondary: _folder == null
          ? TextButton(
              onPressed: _picked == null ? null : _start,
              child: const Text('Jelajahi tanpa folder', style: _label),
            )
          : null,
      children: [
        _LipatGuide(
          _folder == null
              ? 'Hai, aku Lipat! Cukup pilih folder untuk mulai mencatat.'
              : 'Folder siap! Kamu bisa lanjut tanpa mengaktifkan fitur lain.',
        ),
        const _Heading(
          '1/2 · Mulai di Saku',
          'Folder wajib untuk menyimpan catatan. Pilih folder lama atau buat folder Saku di HP. Tanpa folder, kamu hanya bisa menjelajah.',
        ),
        if (_folder != null)
          _Panel(
            child: _choice(
              Icons.folder_open_rounded,
              'Ganti folder',
              _folder!,
              _pickFolder,
            ),
          ),
        const _Section('Catat otomatis · Opsional'),
        _Panel(
          child: _choice(
            Icons.account_balance_outlined,
            'Pilih aplikasi',
            _suggestion != null
                ? 'Dipilih otomatis: $_suggestion. Ketuk untuk meninjau atau membatalkan.'
                : _picked?.contains('*') == true
                ? 'Semua aplikasi · hanya draf'
                : count == 0
                ? 'Nonaktif · belum ada pilihan'
                : '$count aplikasi dipilih',
            _picked == null ? null : _chooseApps,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Untuk mencatat dari notifikasi bank atau dompet digital, beri izin di langkah berikutnya.',
          style: _caption(context),
        ),
        const _Section('AI offline · Opsional'),
        Text(
          'Catatan dan laporan tidak perlu model. Untuk tanya jawab, pilih Unduh AI di Chat (397 MB, sekali saja).',
          style: _caption(context),
        ),
        const _Section('Kartu · Opsional'),
        Text(
          'Tambah kartu di Dompet untuk memantau saldo. Tanpa kartu pun kamu bisa mencatat transaksi.',
          style: _caption(context),
        ),
      ],
    );
  }

  Widget _choice(
    IconData icon,
    String label,
    String detail,
    VoidCallback? onTap,
  ) => ListTile(
    leading: Icon(icon, color: Theme.of(context).colorScheme.onSurface),
    title: Text(label, style: _label),
    subtitle: Text(detail, style: _caption(context)),
    trailing: Icon(
      Icons.chevron_right_rounded,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    onTap: onTap,
  );
}

class _LipatGuide extends StatefulWidget {
  final String message;
  const _LipatGuide(this.message);

  @override
  State<_LipatGuide> createState() => _LipatGuideState();
}

class _LipatGuideState extends State<_LipatGuide> {
  int greeting = 0;

  Future<void> _replay() async {
    setState(() => greeting++);
    try {
      await SakuChannel.apps.invokeMethod<void>('lipatVoice');
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Suara Lipat tidak tersedia.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Mascot(size: 84, mood: Mood.happy, greeting: greeting),
          const SizedBox(width: 8),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                  bottomLeft: Radius.circular(4),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.message,
                        style: _label.copyWith(
                          fontSize: 15,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Putar suara Lipat',
                      color: colors.onPrimaryContainer,
                      icon: const Icon(Icons.volume_up_rounded),
                      onPressed: _replay,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationAppPicker extends StatefulWidget {
  final List<String> initial;

  const NotificationAppPicker({super.key, required this.initial});

  @override
  State<NotificationAppPicker> createState() => _NotificationAppPickerState();
}

class _NotificationAppPickerState extends State<NotificationAppPicker> {
  late final _picked = widget.initial.toSet();
  List<Map<String, String>>? _apps;
  final _detected = <String>{};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final apps = await _installedApps();
    if (!mounted) return;
    for (final app in apps) {
      final package = app['package']!;
      if (_financePackages.contains(package)) _detected.add(package);
    }
    _sortApps(apps);
    setState(() => _apps = apps);
  }

  void _sortApps(List<Map<String, String>> apps) {
    apps.sort((a, b) {
      final first = _picked.contains(a['package']);
      final second = _picked.contains(b['package']);
      if (first != second) return first ? -1 : 1;
      return _appLabel(a).toLowerCase().compareTo(_appLabel(b).toLowerCase());
    });
  }

  @override
  Widget build(BuildContext context) {
    final apps = _apps;
    final all = _picked.contains('*');
    final available = _detected.where((pkg) => !_picked.contains(pkg)).length;
    final visible = apps == null || _query.isEmpty
        ? apps
        : apps
              .where(
                (app) => app.values.any(
                  (value) => value.toLowerCase().contains(_query),
                ),
              )
              .toList();
    return _SetupPage(
      action: all
          ? 'Simpan semua aplikasi'
          : _picked.isEmpty
          ? 'Matikan pembacaan'
          : 'Simpan pilihan (${_picked.length})',
      rows: all || visible == null || visible.isEmpty
          ? null
          : SliverList.builder(
              itemCount: visible.length,
              itemBuilder: (_, i) =>
                  _appSwitch(visible[i], i == 0, i == visible.length - 1),
            ),
      onPressed: () => Navigator.pop(context, _picked.toList()),
      trailing: TextButton(
        onPressed: _picked.isEmpty ? null : () => setState(_picked.clear),
        child: const Text('Kosongkan'),
      ),
      children: [
        const _Heading(
          'Catat otomatis',
          'Pilih bank, dompet digital, atau aplikasi lain. Kosongkan pilihan untuk berhenti.',
        ),
        _Panel(
          child: SwitchListTile.adaptive(
            title: const Text('Semua aplikasi', style: _label),
            subtitle: const Text(
              'Termasuk aplikasi baru dan pesan pribadi. Hanya transaksi rupiah yang terdeteksi masuk ke Cek. Wajib konfirmasi.',
            ),
            value: all,
            onChanged: (value) => setState(() {
              if (value) {
                _picked.add('*');
                _query = '';
              } else {
                _picked.remove('*');
              }
            }),
          ),
        ),
        const SizedBox(height: 12),
        if (!all) ...[
          if (available > 0 && _query.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.account_balance_outlined),
                label: Text(
                  'Tambahkan $available aplikasi keuangan terdeteksi',
                ),
                onPressed: () => setState(() {
                  _picked.addAll(_detected);
                  _sortApps(apps!);
                }),
              ),
            ),
          TextField(
            onChanged: (value) =>
                setState(() => _query = value.toLowerCase().trim()),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Cari BCA, GoPay, atau aplikasi lain',
            ),
          ),
          const SizedBox(height: 16),
          if (visible == null)
            const Center(child: CircularProgressIndicator())
          else if (visible.isEmpty)
            Text(
              _query.isEmpty
                  ? 'Daftar aplikasi tidak tersedia.'
                  : 'Aplikasi tidak ditemukan.',
              style: _caption(context),
            ),
        ],
      ],
    );
  }

  Widget _appSwitch(Map<String, String> app, bool first, bool last) {
    final package = app['package']!;
    final label = _appLabel(app);
    const radius = Radius.circular(20);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.vertical(
        top: first ? radius : Radius.zero,
        bottom: last ? radius : Radius.zero,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SwitchListTile.adaptive(
            secondary: _AppMark(package, label),
            title: Text(label, style: _label),
            subtitle: Text(package, style: _caption(context)),
            value: _picked.contains(package),
            onChanged: (enabled) => setState(() {
              if (enabled) {
                _picked.add(package);
              } else {
                _picked.remove(package);
              }
            }),
          ),
          if (!last) const Divider(height: 1, indent: 64),
        ],
      ),
    );
  }
}

TextStyle _caption(BuildContext context) => TextStyle(
  fontSize: 14,
  height: 1.35,
  color: Theme.of(context).colorScheme.onSurfaceVariant,
);
const _label = TextStyle(
  fontSize: 16,
  height: 1.25,
  fontWeight: FontWeight.w600,
);

class _AppMark extends StatefulWidget {
  final String package;
  final String label;
  _AppMark(this.package, this.label) : super(key: ValueKey(package));

  @override
  State<_AppMark> createState() => _AppMarkState();
}

class _AppMarkState extends State<_AppMark> {
  late final _icon = walletIcon(widget.package);

  Widget _fallback() => CircleAvatar(
    radius: 16,
    backgroundColor: Theme.of(context).colorScheme.onSurface,
    foregroundColor: Theme.of(context).colorScheme.surface,
    child: Text(
      widget.label.characters.first.toUpperCase(),
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
  );

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FutureBuilder<Uint8List?>(
      future: _icon,
      builder: (_, snapshot) {
        final icon = snapshot.data;
        if (icon == null || icon.isEmpty) return _fallback();
        return Image.memory(
          icon,
          width: 32,
          height: 32,
          errorBuilder: (_, _, _) => _fallback(),
        );
      },
    ),
  );
}

class _SetupPage extends StatelessWidget {
  final bool back;
  final String action;
  final VoidCallback? onPressed;
  final Widget? trailing;
  final Widget? secondary;
  final Widget? rows;
  final List<Widget> children;

  const _SetupPage({
    this.back = true,
    required this.action,
    required this.onPressed,
    this.trailing,
    this.secondary,
    this.rows,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (back)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(
                children: [
                  IconButton.outlined(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    style: IconButton.styleFrom(
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                    ),
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                    ),
                  ),
                  const Spacer(),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverList.list(
                    children: [const SizedBox(height: 12), ...children],
                  ),
                  if (rows != null) rows!,
                  const SliverToBoxAdapter(child: SizedBox(height: 20)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 54),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: onPressed,
              child: Text(action),
            ),
          ),
          if (secondary != null) secondary!,
        ],
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  final String title;
  final String lead;
  const _Heading(this.title, this.lead);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        semanticsLabel: title.replaceAll('\n', ' '),
        style: const TextStyle(
          fontSize: 32,
          height: 1.16,
          letterSpacing: -1,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 10),
      Text(lead, style: _caption(context).copyWith(fontSize: 16)),
      const SizedBox(height: 20),
    ],
  );
}

class _Section extends StatelessWidget {
  final String text;
  const _Section(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 8),
    child: Text(text, style: _label),
  );
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainer,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class NotificationGuide extends StatefulWidget {
  final List<String> packages;
  const NotificationGuide({super.key, required this.packages});

  @override
  State<NotificationGuide> createState() => _NotificationGuideState();
}

class _NotificationGuideState extends State<NotificationGuide> {
  final _pages = PageController(viewportFraction: .94);
  int _page = 0;
  List<String>? _labels;
  static const _steps = [
    'Di daftar akses notifikasi Android, ketuk Saku Lokal.',
    'Aktifkan “Izinkan akses notifikasi”.',
    'Baca penjelasan Android, lalu ketuk “Izinkan” jika setuju.',
    'Kembali ke Saku. Pastikan aplikasi yang kamu inginkan sudah dipilih.',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.packages.isNotEmpty && !widget.packages.contains('*'))
      _loadLabels();
  }

  Future<void> _loadLabels() async {
    final apps = await SakuChannel.listInstalledApps();
    if (!mounted) return;
    final labels = {for (final app in apps) app['package']: app['label']};
    setState(
      () => _labels = [for (final pkg in widget.packages) labels[pkg] ?? pkg],
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final ok = await SakuChannel.openNotifAccessSettings();
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cari “Akses notifikasi” di setelan Android.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = _labels;
    final summary = widget.packages.contains('*')
        ? 'dari semua aplikasi'
        : widget.packages.isEmpty
        ? 'Belum ada aplikasi pilihan'
        : labels == null
        ? '${widget.packages.length} aplikasi pilihan'
        : 'dari ${labels.join(', ')}';
    return _SetupPage(
      action: 'Buka setelan',
      onPressed: _open,
      secondary: TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Nanti saja', style: _label),
      ),
      children: [
        const _Heading(
          'Sekali pasang,\njalan sendiri',
          'Satu izin untuk semua bank dan dompet digital pilihanmu. Sekitar satu menit.',
        ),
        _Panel(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 38,
                      child:
                          labels == null ||
                              labels.isEmpty ||
                              labels.first.isEmpty
                          ? const Icon(Icons.account_balance_rounded)
                          : Center(
                              child: _AppMark(
                                widget.packages.first,
                                labels.first,
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saat notifikasi masuk',
                            style: _caption(context),
                          ),
                          Text(summary, style: _label),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Icon(
                    Icons.arrow_downward_rounded,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: 18,
                  ),
                ),
                Row(
                  children: [
                    const Mascot(size: 38, mood: Mood.happy),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Jalankan', style: _caption(context)),
                          const Text('Catat ke Saku', style: _label),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 174 + 6 * MediaQuery.textScalerOf(context).scale(16),
          child: PageView.builder(
            controller: _pages,
            padEnds: false,
            itemCount: _steps.length,
            onPageChanged: (index) => setState(() => _page = index),
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.only(right: 10),
              child: _Panel(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: SizedBox(
                          height: 142,
                          width: double.infinity,
                          child: FittedBox(child: _AndroidStep(index)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Langkah ${index + 1} dari ${_steps.length}',
                        style: _caption(context),
                      ),
                      Text(_steps[index], style: _label),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _steps.length; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: i == _page
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Android memberi akses luas ke notifikasi. Saku hanya memproses aplikasi pilihanmu di HP ini. Tanpa pilihan, pembacaan nonaktif. Izin bisa dicabut kapan saja.',
          style: _caption(context),
        ),
      ],
    );
  }
}

class _AndroidStep extends StatelessWidget {
  final int index;
  const _AndroidStep(this.index);

  @override
  Widget build(BuildContext context) {
    const headings = [
      'Akses notifikasi',
      'Saku Lokal',
      'Izinkan akses?',
      'Catat otomatis',
    ];
    const labels = [
      'Saku Lokal',
      'Izinkan akses notifikasi',
      'Izinkan',
      'Pilih aplikasi',
    ];
    return Container(
      width: 300,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                index == 2
                    ? Icons.notifications_outlined
                    : Icons.arrow_back_rounded,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  headings[index],
                  style: _label.copyWith(fontSize: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            index == 2
                ? 'Saku dapat membaca notifikasi di perangkat ini.'
                : index == 3
                ? 'Akses notifikasi diizinkan'
                : 'Notifikasi perangkat',
            style: _caption(context),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              border: Border.all(width: 2, color: const Color(0xFF4597EC)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                if (index == 0)
                  const Mascot(size: 30)
                else if (index == 2)
                  const Icon(Icons.check, color: C.green)
                else
                  const Icon(Icons.tune_rounded),
                const SizedBox(width: 8),
                Expanded(child: Text(labels[index], style: _label)),
                if (index == 1)
                  const Icon(Icons.toggle_on_rounded, color: C.green, size: 38)
                else if (index != 2)
                  const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
