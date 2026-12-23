import 'package:flutter/material.dart';

import 'mascot.dart';
import 'saku_channel.dart';
import 'store.dart';
import 'theme.dart';

class OnboardingGate extends StatefulWidget {
  final SakuStore store;
  final ValueChanged<List<String>> onDone;

  const OnboardingGate({super.key, required this.store, required this.onDone});

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate>
    with WidgetsBindingObserver {
  String? _folder;
  bool _access = false;
  List<String>? _picked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshAccess();
    _loadSelection();
    _loadFolder();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAccess();
  }

  Future<void> _loadSelection() async {
    final selected = await widget.store.getWhitelist();
    if (mounted) setState(() => _picked = selected);
  }

  Future<void> _refreshAccess() async {
    final enabled = await widget.store.notifAccessGranted();
    if (mounted) setState(() => _access = enabled);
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

  Future<void> _openSettings() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => NotificationGuide(packages: _picked!)),
    );
  }

  Future<void> _chooseApps() async {
    final selected = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationAppPicker(initial: _picked!),
      ),
    );
    if (mounted && selected != null) setState(() => _picked = selected);
  }

  @override
  Widget build(BuildContext context) {
    final count = _picked?.length ?? 0;
    return _SetupPage(
      back: false,
      action: _folder == null ? 'Jelajahi tanpa folder' : 'Mulai pakai Saku',
      onPressed: _picked == null ? null : () => widget.onDone(_picked!),
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Mascot(size: 104, mood: Mood.happy),
        ),
        const _Heading(
          'Halo, aku Saku.',
          'Ketik “kopi 18 ribu” di chat. Aku catat dan hitung pengeluaranmu langsung di HP, tanpa internet.',
        ),
        const _Section('Penyimpanan'),
        _Panel(
          child: _choice(
            Icons.folder_open_rounded,
            _folder == null ? 'Pilih folder' : 'Ganti folder',
            _folder ?? 'Buat folder lokal untuk catatanmu.',
            _pickFolder,
          ),
        ),
        const _Section('Catat otomatis · Opsional'),
        _Panel(
          child: Column(
            children: [
              _choice(
                Icons.account_balance_outlined,
                'Pilih aplikasi',
                _picked?.contains('*') == true
                    ? 'Semua aplikasi · hanya draf'
                    : count == 0
                    ? 'Nonaktif · belum ada pilihan'
                    : '$count aplikasi dipilih',
                _picked == null ? null : _chooseApps,
              ),
              const Divider(height: 1, indent: 54),
              _choice(
                Icons.notifications_outlined,
                'Akses notifikasi',
                _access ? 'Diizinkan' : 'Belum diizinkan',
                _picked == null ? null : _openSettings,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Saku hanya memproses notifikasi aplikasi pilihanmu. Kamu bisa mengubah pilihan kapan saja di Pengaturan.',
          style: _caption,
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
    leading: Icon(icon, color: C.ink),
    title: Text(label, style: _label),
    subtitle: Text(detail, style: _caption),
    trailing: const Icon(Icons.chevron_right_rounded, color: C.inkSoft),
    onTap: onTap,
  );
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
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final apps = await SakuChannel.listInstalledApps();
    if (!mounted) return;
    apps.sort((a, b) {
      final first = _picked.contains(a['package']);
      final second = _picked.contains(b['package']);
      if (first != second) return first ? -1 : 1;
      return a['label']!.toLowerCase().compareTo(b['label']!.toLowerCase());
    });
    setState(() => _apps = apps);
  }

  @override
  Widget build(BuildContext context) {
    final apps = _apps;
    final all = _picked.contains('*');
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
              } else {
                _picked.remove('*');
              }
            }),
          ),
        ),
        const SizedBox(height: 12),
        if (!all) ...[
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
              style: _caption,
            ),
        ],
      ],
    );
  }

  Widget _appSwitch(Map<String, String> app, bool first, bool last) {
    final package = app['package']!;
    final label = app['label']!.isEmpty ? package : app['label']!;
    const radius = Radius.circular(20);
    return Material(
      color: C.panel,
      borderRadius: BorderRadius.vertical(
        top: first ? radius : Radius.zero,
        bottom: last ? radius : Radius.zero,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SwitchListTile.adaptive(
            secondary: _AppMark(label),
            title: Text(label, style: _label),
            subtitle: Text(package, style: _caption),
            activeTrackColor: C.green,
            activeThumbColor: Colors.white,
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

const _caption = TextStyle(fontSize: 14, height: 1.35, color: C.inkSoft);
const _label = TextStyle(
  fontSize: 16,
  height: 1.25,
  fontWeight: FontWeight.w600,
  color: C.ink,
);

class _AppMark extends StatelessWidget {
  final String label;
  const _AppMark(this.label);

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF245DA9),
      Color(0xFF733F9D),
      Color(0xFFA94618),
      C.mintDeep,
    ];
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 16,
        backgroundColor: colors[label.codeUnitAt(0) % colors.length],
        foregroundColor: Colors.white,
        child: Text(
          label.characters.first.toUpperCase(),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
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
    backgroundColor: Colors.white,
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
                      side: const BorderSide(color: C.line),
                      foregroundColor: C.ink,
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
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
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
          color: C.ink,
        ),
      ),
      const SizedBox(height: 10),
      Text(lead, style: _caption.copyWith(fontSize: 16)),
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
    color: C.panel,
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
                          : Center(child: _AppMark(labels.first)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Saat notifikasi masuk', style: _caption),
                          Text(summary, style: _label),
                        ],
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Icon(
                    Icons.arrow_downward_rounded,
                    color: Colors.black26,
                    size: 18,
                  ),
                ),
                const Row(
                  children: [
                    Mascot(size: 38, mood: Mood.happy),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Jalankan', style: _caption),
                          Text('Catat ke Saku', style: _label),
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
                        style: _caption,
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
                  color: i == _page ? C.ink : C.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'Android memberi akses luas ke notifikasi. Saku hanya memproses aplikasi pilihanmu di HP ini. Tanpa pilihan, pembacaan nonaktif. Izin bisa dicabut kapan saja.',
          style: _caption,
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
        color: Colors.white,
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
            style: _caption,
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
                  const Icon(Icons.check, color: C.mintDeep)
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
