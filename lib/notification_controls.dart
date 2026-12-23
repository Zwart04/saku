import 'package:flutter/material.dart';

import 'saku_channel.dart';

class NotificationControls extends StatefulWidget {
  final bool ready, hasApps;
  final VoidCallback onGuide;

  const NotificationControls({
    super.key,
    required this.ready,
    required this.hasApps,
    required this.onGuide,
  });

  @override
  State<NotificationControls> createState() => _NotificationControlsState();
}

class _NotificationControlsState extends State<NotificationControls>
    with WidgetsBindingObserver {
  bool? _access, _connected, _status, _unrestricted, _receipts;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final (access, connected, status, unrestricted, receipts) = await (
      SakuChannel.notifAccessGranted(),
      SakuChannel.listenerConnected(),
      SakuChannel.statusEnabled(),
      SakuChannel.batteryUnrestricted(),
      SakuChannel.receiptsEnabled(),
    ).wait;
    if (!mounted) return;
    setState(() {
      _access = access;
      _connected = connected;
      if (!_saving) {
        _status = status;
        _receipts = receipts;
      }
      _unrestricted = unrestricted;
    });
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _setStatus(bool enabled, {bool receipts = false}) async {
    setState(() => _saving = true);
    final ok = receipts
        ? await SakuChannel.setReceiptsEnabled(enabled)
        : await SakuChannel.setStatusEnabled(enabled);
    if (!mounted) return;
    setState(() => _saving = false);
    await _refresh();
    if (!ok) {
      final channel = receipts ? 'Transaksi' : 'Status Saku';
      _notice(
        'Izinkan notifikasi Saku dan aktifkan “$channel” di setelan Android.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reader = [
      if (_access == false)
        'Belum diizinkan · ketuk untuk membuka panduan.'
      else if (_connected == null)
        'Memeriksa akses…'
      else if (_connected!)
        'Akses diizinkan · terhubung.'
      else
        'Akses diizinkan · belum terhubung. Periksa kembali akses di Android.',
      if (!widget.ready) 'Pilih folder untuk menyimpan catatan.',
      if (!widget.hasApps) 'Pilih aplikasi untuk mulai membaca notifikasi.',
    ];
    const divider = Divider(height: 1, indent: 54);
    const arrow = Icon(Icons.chevron_right_rounded, size: 18);
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.notifications_none_rounded),
          title: const Text('Pembaca notifikasi'),
          subtitle: Text(reader.join('\n')),
          trailing: arrow,
          onTap: widget.onGuide,
        ),
        divider,
        ListTile(
          leading: const Icon(Icons.battery_saver_outlined),
          title: const Text('Aktivitas latar belakang'),
          subtitle: Text(
            _unrestricted == true
                ? 'Baterai tidak dibatasi.'
                : 'Pilih Saku Lokal, lalu “Tidak dibatasi” agar Android tidak menghentikan pembacaan.',
          ),
          trailing: arrow,
          onTap: () async {
            if (!await SakuChannel.openBatterySettings()) {
              _notice(
                'Buka Setelan Android › Aplikasi › Saku Lokal › Baterai.',
              );
            }
          },
        ),
        divider,
        SwitchListTile(
          secondary: const Icon(Icons.receipt_long_outlined),
          title: const Text('Notifikasi transaksi'),
          subtitle: const Text(
            'Lihat nominal, aplikasi dan kategori setelah tersimpan. Ketuk untuk membuka laporan atau mengecek draf.',
          ),
          value: _receipts ?? false,
          onChanged: _receipts == null || _saving
              ? null
              : (v) => _setStatus(v, receipts: true),
        ),
        divider,
        SwitchListTile(
          secondary: const Icon(Icons.add_alert_outlined),
          title: const Text('Tampilkan notifikasi tetap'),
          subtitle: const Text(
            'Lihat status Saku dan ketuk “Catat” untuk mencatat cepat. Menyembunyikannya tidak mematikan pembaca.',
          ),
          value: _status ?? false,
          onChanged: _status == null || _saving ? null : _setStatus,
        ),
        divider,
        ListTile(
          leading: const Icon(Icons.widgets_outlined),
          title: const Text('Tambahkan widget'),
          subtitle: const Text('Pintasan untuk mencatat dari layar utama.'),
          trailing: arrow,
          onTap: () async {
            if (!await SakuChannel.pinWidget()) {
              _notice('Tekan lama layar utama, pilih Widget, lalu Saku Lokal.');
            }
          },
        ),
      ],
    );
  }
}
