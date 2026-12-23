import 'dart:async';

import 'package:flutter/material.dart';

import 'agent.dart';
import 'mascot.dart';
import 'models.dart';
import 'ocr.dart';
import 'theme.dart';
import 'voice.dart';

/// Lembar catat cepat: teks multi-item, suara, atau hasil scan struk.
class QuickAddSheet extends StatefulWidget {
  final VoiceHelper voice;
  final Future<void> Function()? onScanRequested;

  const QuickAddSheet({super.key, required this.voice, this.onScanRequested});

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  final controller = TextEditingController();
  List<ParsedItem> preview = const [];
  bool listening = false;
  StreamSubscription<String>? sub;
  StreamSubscription<String>? errSub;

  void _updatePreview(String text) {
    setState(() => preview = MoneyAgent.parseExpenseItems(text));
  }

  @override
  void dispose() {
    sub?.cancel();
    errSub?.cancel();
    if (listening) unawaited(widget.voice.stop());
    controller.dispose();
    super.dispose();
  }

  Future<void> _voice() async {
    if (listening) {
      await widget.voice.stop();
      if (mounted) setState(() => listening = false);
      return;
    }
    final ok = await widget.voice.initialize();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pengenalan suara tidak tersedia di HP ini.'),
        ),
      );
      return;
    }
    setState(() => listening = true);
    sub ??= widget.voice.results.listen((text) {
      if (!mounted) return;
      listening = widget.voice.isListening;
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _updatePreview(text);
    });
    errSub ??= widget.voice.errors.listen((text) {
      if (!mounted) return;
      setState(() => listening = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    });
    await widget.voice.start();
  }

  void _submit(String text) {
    if (preview.isNotEmpty) Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      children: [
        Row(
          children: [
            Mascot(mood: listening ? Mood.listening : Mood.idle, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                listening ? 'Mendengarkan…' : 'Titip pengeluaran',
                style: _heading,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: 'Makan bakso 25 ribu, kopi 7k',
            hintMaxLines: 2,
            filled: true,
            fillColor: context.colors.surfaceContainer,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: context.colors.outlineVariant),
            ),
          ),
          onChanged: _updatePreview,
          onSubmitted: _submit,
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () {
                Navigator.of(
                  context,
                ).pop(widget.onScanRequested == null ? '::scan' : null);
                widget.onScanRequested?.call();
              },
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Scan struk'),
            ),
            TextButton.icon(
              onPressed: _voice,
              icon: Icon(
                listening ? Icons.stop_circle_outlined : Icons.mic_none_rounded,
              ),
              label: Text(listening ? 'Berhenti' : 'Rekam suara'),
            ),
          ],
        ),
        if (preview.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.colors.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${preview.length} pengeluaran terbaca',
                  style: TextStyle(
                    color: context.colors.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                for (final item in preview)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        CategoryBadge(item.category),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            children: [
                              Text(item.merchant),
                              Text(
                                formatRupiah(item.amount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        _Actions(
          label: 'Catat',
          onSave: preview.isEmpty ? null : () => _submit(controller.text),
        ),
      ],
    );
  }
}

/// Lembar konfirmasi hasil scan struk — pilih baris yang mau dicatat.
class ScanConfirmSheet extends StatelessWidget {
  final List<ScannedLine> lines;

  const ScanConfirmSheet({super.key, required this.lines});

  @override
  Widget build(BuildContext context) {
    if (lines.isNotEmpty) return _ScanPicker(lines: lines);
    return _Sheet(
      children: [
        const Center(child: Mascot(size: 80, mood: Mood.surprised)),
        const SizedBox(height: 12),
        const Text(
          'Tidak ada nominal terbaca dari struk ini.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tutup'),
        ),
      ],
    );
  }
}

class _ScanPicker extends StatefulWidget {
  final List<ScannedLine> lines;

  const _ScanPicker({required this.lines});

  @override
  State<_ScanPicker> createState() => _ScanPickerState();
}

class _ScanPickerState extends State<_ScanPicker> {
  late final lines = widget.lines.toList();

  @override
  Widget build(BuildContext context) {
    final selected = lines.where((line) => line.selected);
    final total = selected.fold<int>(0, (sum, line) => sum + line.item.amount);
    return _Sheet(
      children: [
        const Text('Baris struk terbaca', style: _heading),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainer,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                'Total dipilih',
                style: TextStyle(color: context.colors.onSurfaceVariant),
              ),
              Text(formatRupiah(total), style: _heading),
            ],
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < lines.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: lines[i].selected,
            onChanged: (value) =>
                setState(() => lines[i] = ScannedLine(lines[i].item, value!)),
            title: Text(
              lines[i].item.rawSegment,
              style: const TextStyle(fontSize: 14),
            ),
            subtitle: Text(formatRupiah(lines[i].item.amount)),
          ),
        _Actions(
          label: 'Catat yang dipilih',
          onSave: selected.isEmpty
              ? null
              : () => Navigator.of(
                  context,
                ).pop(selected.map((line) => line.item).toList()),
        ),
      ],
    );
  }
}

const _heading = TextStyle(
  fontWeight: FontWeight.w700,
  fontSize: 19,
  letterSpacing: -0.4,
);

class _Sheet extends StatelessWidget {
  final List<Widget> children;

  const _Sheet({required this.children});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: context.colors.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          ...children,
        ],
      ),
    ),
  );
}

class _Actions extends StatelessWidget {
  final String label;
  final VoidCallback? onSave;

  const _Actions({required this.label, required this.onSave});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 8,
      children: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: onSave,
          icon: const Icon(Icons.check),
          label: Text(label),
        ),
      ],
    ),
  );
}
