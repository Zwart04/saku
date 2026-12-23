import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AiModel extends ChangeNotifier {
  static const _channel = MethodChannel('saku/ai');
  static const size = 396705472;
  static const _hash =
      'ac2d97712095a558e31573f62f466a3f9d93990898b0ec79d7c974c1780d524a';
  static final _url = Uri.https(
    'huggingface.co',
    '/unsloth/Qwen3-0.6B-GGUF/resolve/50968a4468ef4233ed78cd7c3de230dd1d61a56b/Qwen3-0.6B-Q4_K_M.gguf',
  );
  String? path;
  int received = 0;
  String? error;
  bool _paused = false, _disposed = false;
  HttpClient? _client;
  bool get busy => _client != null;
  bool get ready => path != null;
  String get label => ready
      ? 'AI offline'
      : busy
      ? '${(received * 100 ~/ size)}% · AI'
      : received > 0
      ? 'Lanjutkan AI'
      : 'Unduh AI';

  Future<File> _file() async =>
      File((await _channel.invokeMethod<String>('modelPath'))!);

  Future<void> init() async {
    try {
      final file = await _file();
      if (await file.exists() && await file.length() == size) {
        // Versi 1.3 menyalin aset APK ke lokasi privat yang sama.
        path = file.path;
      } else {
        final part = File('${file.path}.part');
        if (await part.exists()) received = await part.length();
      }
    } on PlatformException {
      error = 'Penyimpanan AI tidak tersedia.';
    } on FileSystemException {
      error = 'Model tidak dapat dibaca.';
    }
    if (!_disposed) notifyListeners();
  }

  void pause() {
    _paused = true;
    _client?.close(force: true);
  }

  @override
  void dispose() {
    _disposed = true;
    pause();
    super.dispose();
  }

  static Future<bool> _valid(String filename) => Isolate.run(
    () async =>
        (await sha256.bind(File(filename).openRead()).first).toString() ==
        _hash,
  );

  Future<void> download() async {
    if (busy || ready || _disposed) return;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    _client = client;
    _paused = false;
    error = null;
    notifyListeners();
    try {
      final file = await _file();
      final part = File('${file.path}.part');
      received = await part.exists() ? await part.length() : 0;
      if (received > size) {
        await part.delete();
        received = 0;
      }
      final free = await _channel.invokeMethod<int>('freeBytes');
      if (free != null && free < size - received + 5000000) {
        error = 'Ruang kurang. Sisakan 405 MB untuk model.';
        return;
      }
      if (received < size && !_paused) {
        final request = await client.getUrl(_url);
        if (received > 0)
          request.headers.set(HttpHeaders.rangeHeader, 'bytes=$received-');
        final response = await request.close().timeout(
          const Duration(seconds: 35),
        );
        if (response.statusCode == 200) {
          received = 0;
        } else if (response.statusCode != 206 ||
            response.headers.value('content-range') !=
                'bytes $received-${size - 1}/$size') {
          throw const HttpException('Respons unduhan tidak sesuai');
        }
        if (response.contentLength >= 0 &&
            response.contentLength != size - received) {
          throw const HttpException('Ukuran model tidak sesuai');
        }
        final sink = part.openWrite(
          mode: received == 0 ? FileMode.write : FileMode.append,
        );
        var last = received;
        try {
          await sink.addStream(
            response.timeout(const Duration(seconds: 30)).map((chunk) {
              if (received + chunk.length > size)
                throw const HttpException('Model terlalu besar');
              received += chunk.length;
              if (!_disposed &&
                  (received - last >= 1000000 || received == size)) {
                last = received;
                notifyListeners();
              }
              return chunk;
            }),
          );
        } finally {
          await sink.close();
        }
      }
      if (_paused) return;
      if (received != size) throw const HttpException('Unduhan terputus');
      if (!await _valid(part.path)) {
        await part.delete();
        received = 0;
        error = 'Berkas tidak cocok. Unduh ulang model.';
        return;
      }
      await part.rename(file.path);
      path = file.path;
    } on FileSystemException {
      if (!_paused) error = 'Model gagal disimpan. Periksa ruang penyimpanan.';
    } on PlatformException {
      error = 'Penyimpanan AI tidak tersedia.';
    } on TimeoutException {
      error = 'Koneksi terlalu lambat. Lanjutkan saat jaringan stabil.';
    } on IOException {
      if (!_paused)
        error = 'Unduhan terputus. Periksa internet lalu coba lagi.';
    } finally {
      client.close(force: true);
      _client = null;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => ListenableBuilder(
      listenable: this,
      builder: (context, _) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                ready ? 'AI siap digunakan' : 'AI di perangkat',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              Text(
                ready
                    ? 'Qwen3 0.6B tersedia di HP. Chat bisa digunakan tanpa internet.'
                    : 'Opsional untuk tanya jawab offline. Catatan, laporan dan notifikasi bisa dipakai tanpa model. Unduh Qwen3 0.6B sekali dari Hugging Face (397 MB) lewat Wi-Fi.',
              ),
              const SizedBox(height: 14),
              if (!ready && (busy || received > 0)) ...[
                LinearProgressIndicator(
                  value: received == size ? null : received / size,
                ),
                const SizedBox(height: 8),
                Text(
                  received == size
                      ? 'Memeriksa integritas model…'
                      : '${received ~/ 1000000} MB dari 397 MB${busy ? '' : ' · dijeda'}',
                ),
              ],
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 14),
              if (!ready)
                FilledButton(
                  onPressed: busy
                      ? (received == size ? null : pause)
                      : download,
                  child: Text(
                    busy
                        ? 'Jeda'
                        : received > 0
                        ? 'Lanjutkan unduhan'
                        : 'Unduh AI · 397 MB',
                  ),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  ready
                      ? 'Selesai'
                      : busy
                      ? 'Lanjut di latar aplikasi'
                      : 'Nanti saja',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
