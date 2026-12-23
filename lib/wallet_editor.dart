part of 'wallet.dart';

class _WalletEditor extends StatefulWidget {
  final WalletCard? initial;
  final int currentBalance;

  final Set<String> linked;
  const _WalletEditor({
    required this.initial,
    required this.currentBalance,
    required this.linked,
  });

  @override
  State<_WalletEditor> createState() => _WalletEditorState();
}

class _WalletEditorState extends State<_WalletEditor> {
  final _form = GlobalKey<FormState>();
  late final _id = widget.initial?.id ?? SakuId.next('w');
  late final _name = TextEditingController(text: widget.initial?.name);
  late String _kind = widget.initial?.kind ?? walletKinds.first;
  late String _package = widget.initial?.package ?? '';
  late String _last4 = widget.initial?.last4 ?? '';
  late int? _amount = widget.currentBalance;
  late bool _included = widget.initial?.included ?? true;
  late Uint8List? _logo = widget.initial?.logo;
  late Uint8List? _cover = widget.initial?.cover;
  late int? _color = widget.initial?.color == walletColor(_name.text)
      ? null
      : widget.initial?.color;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  WalletCard _card(int amount) {
    final old = widget.initial;
    // Cosmetic edits must not count recorded expenses twice.
    final keepBase =
        old != null &&
        amount == widget.currentBalance &&
        _package == old.package;
    final name = _name.text.trim();
    return WalletCard(
      id: _id,
      name: name.isEmpty ? 'Nama kartu' : name,
      kind: _kind,
      package: _package,
      last4: _last4,
      balance: keepBase ? old.balance : amount,
      since: keepBase ? old.since : DateTime.now().millisecondsSinceEpoch,
      included: _included,
      color: _color ?? walletColor(name),
      logo: _logo,
      cover: _cover,
    );
  }

  void _save() {
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context, alignment: 0.3);
      return;
    }
    Navigator.pop(context, _card(_amount!));
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _selectApp() async {
    FocusScope.of(context).unfocus();
    final app = await showSearch<Map<String, String>?>(
      context: context,
      delegate: _WalletAppSearch(),
    );
    if (!mounted || app == null) return;
    final package = app['package']!;
    if (widget.linked.contains(package)) {
      _message(
        'Aplikasi sudah dipakai kartu lain. Lepas tautannya dahulu agar pengeluaran tidak dihitung dua kali.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final icon = await walletIcon(package);
      if (!mounted) return;
      setState(() {
        if (_name.text.trim().isEmpty) _name.text = app['label']!;
        _package = package;
        _logo = icon;
      });
      if (icon == null)
        _message('Logo aplikasi tidak tersedia. Pilih logo sendiri.');
    } on PlatformException {
      if (mounted) _message('Aplikasi tidak dapat dibuka. Pilih lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImage({required bool logo}) async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    const limit = 700 * 1024;
    final size = logo ? 192.0 : 960.0;
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: size,
        maxHeight: size,
        imageQuality: 82,
        requestFullMetadata: false,
      );
      if (!mounted || file == null) return;
      if (await file.length() > limit) {
        if (mounted) _message('Gambar terlalu besar. Maksimal 700 KB.');
        return;
      }
      final bytes = await file.readAsBytes();
      // Encode pixels only: image_picker may preserve EXIF, including GPS.
      var png = await _walletPng(bytes, size.toInt());
      if (!logo && png.length > limit) png = await _walletPng(bytes, 400);
      if (!mounted) return;
      if (png.length > limit) {
        _message('Gambar terlalu besar. Maksimal 700 KB.');
        return;
      }
      setState(() {
        if (logo) {
          _logo = png;
        } else {
          _cover = png;
        }
      });
    } on Exception {
      if (mounted)
        _message('Gambar tidak dapat dibaca. Pilih foto JPG atau PNG.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _imageTile({required bool logo}) {
    final image = logo ? _logo : _cover;
    final label = logo ? 'logo' : 'latar';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: !_busy,
      leading: image == null
          ? Icon(
              logo
                  ? Icons.add_photo_alternate_outlined
                  : Icons.wallpaper_outlined,
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                image,
                width: 40,
                height: 40,
                fit: BoxFit.cover,
              ),
            ),
      title: Text('${image == null ? 'Pilih' : 'Ganti'} $label kartu'),
      onTap: () => _pickImage(logo: logo),
      trailing: image == null
          ? const Icon(Icons.chevron_right)
          : IconButton(
              tooltip: 'Hapus $label',
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      if (logo) {
                        _logo = null;
                      } else {
                        _cover = null;
                      }
                    }),
              icon: const Icon(Icons.close),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final amount = _amount ?? 0;
    final card = _card(amount);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initial == null ? 'Tambah kartu' : 'Edit kartu'),
        actions: [
          TextButton(
            onPressed: _busy ? null : _save,
            child: const Text('Simpan'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _form,
                autovalidateMode: AutovalidateMode.onUnfocus,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 1.6,
                      child: _CardFace(
                        card: card,
                        amount: amount,
                        hidden: false,
                      ),
                    ),
                    if (_busy) const LinearProgressIndicator(),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      enabled: !_busy,
                      leading: const Icon(Icons.apps_rounded),
                      title: const Text('Aplikasi terkait'),
                      subtitle: Text(
                        _package.isEmpty
                            ? 'Pilih aplikasi untuk memakai logonya'
                            : _package,
                      ),
                      onTap: _selectApp,
                      trailing: _package.isEmpty
                          ? const Icon(Icons.chevron_right)
                          : IconButton(
                              tooltip: 'Lepas aplikasi',
                              onPressed: _busy
                                  ? null
                                  : () => setState(() => _package = ''),
                              icon: const Icon(Icons.link_off),
                            ),
                    ),
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nama kartu',
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (v) =>
                          v!.trim().isEmpty ? 'Isi nama kartu.' : null,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _kind,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Jenis kartu',
                      ),
                      items: [
                        for (final kind in walletKinds)
                          DropdownMenuItem(value: kind, child: Text(kind)),
                      ],
                      onChanged: (value) => setState(() => _kind = value!),
                    ),
                    TextFormField(
                      initialValue: widget.currentBalance.toString(),
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Saldo sekarang',
                        prefixText: 'Rp ',
                        helperText:
                            'Saldo saat ini. Pengeluaran baru dari aplikasi terkait akan mengurangi saldo.',
                        helperMaxLines: 5,
                      ),
                      onChanged: (v) =>
                          setState(() => _amount = int.tryParse(v, radix: 10)),
                      validator: (_) =>
                          _amount == null ||
                              _amount! < -999999999999999 ||
                              _amount! > 999999999999999
                          ? 'Masukkan rupiah bulat, maksimal 15 digit.'
                          : null,
                    ),
                    TextFormField(
                      initialValue: _last4,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      maxLength: 4,
                      decoration: const InputDecoration(
                        labelText: '4 digit terakhir (opsional)',
                        counterText: '',
                      ),
                      onChanged: (v) => setState(() => _last4 = v),
                      validator: (v) => v!.isEmpty || v.length == 4
                          ? null
                          : 'Isi 4 digit atau kosongkan.',
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Hitung dalam total saldo'),
                      value: _included,
                      onChanged: (v) => setState(() => _included = v),
                    ),
                    const Divider(),
                    const SizedBox(height: 16),
                    Text(
                      'Warna kartu',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ChoiceChip(
                          label: const Text('Otomatis'),
                          selected: _color == null,
                          onSelected: (_) => setState(() => _color = null),
                        ),
                        for (final (label, color) in const [
                          ('Merah', 0xffc52232),
                          ('Jingga', 0xffc95112),
                          ('Hijau', 0xff007455),
                          ('Biru', 0xff0068be),
                          ('Ungu', 0xff6343a3),
                          ('Hitam', 0xff272833),
                        ])
                          IconButton(
                            tooltip: label,
                            isSelected: _color == color,
                            onPressed: () => setState(() => _color = color),
                            icon: CircleAvatar(
                              radius: 16,
                              backgroundColor: Color(color),
                              child: _color == color
                                  ? const Icon(Icons.check, color: Colors.white)
                                  : null,
                            ),
                          ),
                      ],
                    ),
                    _imageTile(logo: true),
                    _imageTile(logo: false),
                    Text(
                      'Disimpan privat di HP ini per folder. Menghapus data aplikasi menghapus kartu. Jangan gunakan foto yang memuat nomor lengkap, CVV atau PIN.',
                      style: TextStyle(
                        color: context.colors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: const Text('Simpan kartu'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<Uint8List> _walletPng(Uint8List bytes, int maxSide) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    getTargetSize: (w, h) {
      if (math.max(w, h) <= maxSide) return ui.TargetImageSize();
      return w > h
          ? ui.TargetImageSize(width: maxSide)
          : ui.TargetImageSize(height: maxSide);
    },
  );
  try {
    if (codec.frameCount != 1) throw const FormatException();
    final image = (await codec.getNextFrame()).image;
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw const FormatException();
      return Uint8List.sublistView(png);
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

class _WalletAppSearch extends SearchDelegate<Map<String, String>?> {
  _WalletAppSearch() : super(searchFieldLabel: 'Cari aplikasi');

  final _apps = SakuChannel.listInstalledApps();

  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        tooltip: 'Hapus pencarian',
        icon: const Icon(Icons.close),
        onPressed: () => query = '',
      ),
  ];

  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);

  @override
  Widget buildSuggestions(BuildContext context) => FutureBuilder(
    future: _apps,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done)
        return const Center(child: CircularProgressIndicator());
      final apps = snapshot.data;
      if (apps == null || apps.isEmpty)
        return const Center(child: Text('Daftar aplikasi tidak tersedia.'));
      final term = query.trim().toLowerCase();
      final matches = term.isEmpty
          ? apps
          : apps
                .where(
                  (app) =>
                      app.values.any((s) => s.toLowerCase().contains(term)),
                )
                .toList();
      if (matches.isEmpty)
        return const Center(child: Text('Aplikasi tidak ditemukan.'));
      return ListView.builder(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: matches.length,
        itemBuilder: (context, i) {
          final app = matches[i];
          return ListTile(
            title: Text(app['label']!),
            subtitle: Text(app['package']!),
            onTap: () => close(context, app),
          );
        },
      );
    },
  );
}
