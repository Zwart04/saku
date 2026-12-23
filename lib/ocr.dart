import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'agent.dart';

class ScannedLine {
  final ParsedItem item;
  final bool selected;

  const ScannedLine(this.item, this.selected);

  static final _summary = RegExp(
    r'\b(?:sub\s*total|total|tunai|cash|kembali(?:an)?|bayar|change|diskon|discount|tanggal|invoice|struk)\b',
    caseSensitive: false,
  );

  static ScannedLine? parse(String text) {
    final amount = MoneyAgent.parseAmountOf(text);
    if (amount == null) return null;
    final (category, merchant) = MoneyAgent.guessCategoryAndMerchant(text);
    return ScannedLine(
      ParsedItem(
        amount: amount,
        category: category,
        merchant: merchant,
        rawSegment: text,
      ),
      !_summary.hasMatch(text),
    );
  }
}

/// Baca struk dari foto (offline, ML Kit) lalu ubah per-baris bernominal jadi draft.
class BillScanner {
  TextRecognizer? _recognizer;

  TextRecognizer get _rx =>
      _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  Future<List<ScannedLine>> scanFromPath(String filePath) async {
    try {
      final inputImage = InputImage.fromFilePath(filePath);
      final result = await _rx.processImage(inputImage);
      final lines = <ScannedLine>[];
      for (final block in result.blocks) {
        for (final line in block.lines) {
          final parsed = ScannedLine.parse(line.text.trim());
          if (parsed != null) lines.add(parsed);
        }
      }
      return lines;
    } catch (e) {
      return <ScannedLine>[];
    }
  }

  Future<void> dispose() async {
    try {
      await _recognizer?.close();
    } catch (_) {}
    _recognizer = null;
  }
}
