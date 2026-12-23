import 'package:llamadart/llamadart.dart';

class LocalAi {
  LlamaEngine? _engine;
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  bool _disposed = false;
  List<LlamaChatMessage> _previous = const [];

  void clearHistory() => _previous = const [];

  void stop() {
    _cancelled = true;
    _engine?.cancelGeneration();
  }

  Future<void> dispose() async {
    _disposed = true;
    stop();
    await _engine?.dispose();
  }

  Stream<String> answer(String path, String question) async* {
    _cancelled = false;
    if (_engine == null) {
      await LlamaLogging.configure(level: LlamaLogLevel.none);
      final engine = await LlamaEngine.load(
        LlamaModel(ModelSource.path(path)),
        params: const ModelParams(
          device: ComputeDevice.cpu,
          gpuLayers: 0,
          contextSize: 2048,
          numberOfThreads: 3,
          numberOfThreadsBatch: 3,
          batchSize: 128,
        ),
      );
      if (_disposed) {
        await engine.dispose();
        return;
      }
      _engine = engine;
    }
    if (_cancelled) return;
    final user = LlamaChatMessage.fromText(
      role: LlamaChatRole.user,
      text: question,
    );
    final messages = [
      LlamaChatMessage.fromText(
        role: LlamaChatRole.system,
        text:
            'Kamu Saku, asisten keuangan pribadi. Jawab dalam bahasa Indonesia sederhana tanpa Markdown. '
            'Jawab inti pertanyaan dengan satu tindakan spesifik dan alasannya, maksimal dua kalimat. '
            'Sesuaikan contoh dengan topik yang ditanyakan. Jangan mengulang jawaban. '
            'Jika informasi kurang, tanyakan yang belum diketahui. Saldo dan gaji tidak tercatat. '
            'Kamu tidak memiliki akses ke catatan pribadi. Jangan mengarang nominal, saldo atau transaksi.',
      ),
      ..._previous,
      user,
    ];
    final reply = StringBuffer();
    await for (final token
        in _engine!
            .create(
              messages,
              enableThinking: false,
              params: const GenerationParams(
                maxTokens: 128,
                temp: 0.25,
                seed: 42,
              ),
            )
            .textDeltas()) {
      if (_cancelled) return;
      reply.write(token);
      yield token;
    }
    if (!_cancelled && reply.isNotEmpty) {
      _previous = [
        user,
        LlamaChatMessage.fromText(
          role: LlamaChatRole.assistant,
          text: reply.toString(),
        ),
      ];
    }
  }
}
