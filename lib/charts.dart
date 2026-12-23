import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

class DailyBucket {
  final String date;
  final int total;
  const DailyBucket(this.date, this.total);
}

List<DailyBucket> dailyBuckets(List<Expense> list) {
  final byDay = <String, int>{};
  for (final e in list) {
    byDay[e.dateKey] = (byDay[e.dateKey] ?? 0) + e.amount;
  }
  final keys = byDay.keys.toList()..sort();
  return keys.map((k) => DailyBucket(k, byDay[k] ?? 0)).toList();
}

Map<String, int> categoryTotals(List<Expense> list) {
  final out = <String, int>{};
  for (final e in list) {
    out[e.category] = (out[e.category] ?? 0) + e.amount;
  }
  return out;
}

class ChartView extends StatelessWidget {
  final ChartKind kind;
  final List<Expense> expenses;

  const ChartView({super.key, required this.kind, required this.expenses});

  @override
  Widget build(BuildContext context) {
    if (kind == ChartKind.pie) {
      return _ChartPie(expenses: expenses);
    }
    return _ChartBarsLine(kind: kind, expenses: expenses);
  }
}

class _ChartBarsLine extends StatelessWidget {
  final ChartKind kind;
  final List<Expense> expenses;

  const _ChartBarsLine({required this.kind, required this.expenses});

  @override
  Widget build(BuildContext context) {
    final buckets = dailyBuckets(expenses);
    if (buckets.isEmpty) {
      return emptyChart();
    }
    final view = buckets.length > 14
        ? buckets.sublist(buckets.length - 14)
        : buckets;
    final peak = view.reduce((a, b) => a.total >= b.total ? a : b);
    String date(DailyBucket day) => day.date.split('-').reversed.join('/');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Tertinggi · ${date(peak)}',
          style: TextStyle(
            fontSize: 12,
            color: context.colors.onSurfaceVariant,
          ),
        ),
        Text(
          formatRupiah(peak.total),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Semantics(
          image: true,
          label: view
              .map((b) => '${date(b)}: ${formatRupiah(b.total)}')
              .join(', '),
          child: Container(
            decoration: BoxDecoration(
              color: context.colors.surfaceContainer,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
            ),
            height: 144,
            padding: const EdgeInsets.all(14),
            child: CustomPaint(
              painter: _BarsLinePainter(
                view,
                math.max(1, peak.total),
                kind == ChartKind.line,
                context.colors,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: view.length == 1
              ? WrapAlignment.center
              : WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            for (final day in [view.first, if (view.length > 1) view.last])
              Text(
                date(day),
                style: TextStyle(
                  fontSize: 12,
                  color: context.colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget emptyChart() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 28),
    child: Center(child: Text('Belum ada data di rentang ini')),
  );
}

class _BarsLinePainter extends CustomPainter {
  final List<DailyBucket> days;
  final int maxValue;
  final bool drawLine;

  final ColorScheme colors;
  _BarsLinePainter(this.days, this.maxValue, this.drawLine, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / days.length;
    final width = math.min(32.0, slot * 0.6);
    final paint = Paint()..color = colors.outlineVariant;
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    final points = <Offset>[];
    for (var i = 0; i < days.length; i++) {
      final day = days[i];
      final y = size.height * (1 - day.total / maxValue);
      if (drawLine) {
        final x = days.length == 1
            ? size.width / 2
            : size.width * i / (days.length - 1);
        points.add(Offset(x, y));
      } else {
        final x = (i + 0.5) * slot;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(x - width / 2, y, x + width / 2, size.height),
            const Radius.circular(6),
          ),
          paint
            ..color = day.total == maxValue
                ? colors.onSurface
                : colors.onSurfaceVariant,
        );
      }
    }
    if (!drawLine) return;
    final line = Path()..addPolygon(points, false);
    if (points.length > 1) {
      final area = Path.from(line)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.onSurface.withValues(alpha: .18),
              colors.onSurface.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        line,
        paint
          ..color = colors.onSurfaceVariant
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round,
      );
    }
    paint.style = PaintingStyle.fill;
    for (final point in points) {
      canvas.drawCircle(point, 4.5, paint..color = colors.onSurface);
      canvas.drawCircle(
        point,
        2.5,
        paint..color = point.dy == 0 ? colors.onSurface : colors.surface,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsLinePainter oldDelegate) =>
      colors != oldDelegate.colors ||
      days != oldDelegate.days ||
      drawLine != oldDelegate.drawLine;
}

class _ChartPie extends StatelessWidget {
  final List<Expense> expenses;

  const _ChartPie({required this.expenses});

  @override
  Widget build(BuildContext context) {
    final totals = categoryTotals(expenses);
    final total = totals.values.fold<int>(0, (sum, amount) => sum + amount);
    if (total == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: Text('Belum ada data kategori')),
      );
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final share = (entries.first.value * 100 / total).round();
    return Column(
      children: [
        SizedBox.square(
          dimension: 144,
          child: CustomPaint(
            painter: _PiePainter(entries: entries, total: total),
            child: FractionallySizedBox(
              widthFactor: 0.56,
              heightFactor: 0.4,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$share%',
                  semanticsLabel: '${entries.first.key}, $share persen',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < entries.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                CategoryBadge(entries[i].key),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      Text(
                        entries[i].key,
                        style: TextStyle(color: context.colors.onSurfaceVariant),
                      ),
                      Text(
                        formatRupiah(entries[i].value),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  final List<MapEntry<String, int>> entries;
  final int total;

  _PiePainter({required this.entries, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide * 0.41;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.16;
    var start = -math.pi / 2;
    for (var i = 0; i < entries.length; i++) {
      final sweep = 2 * math.pi * entries[i].value / total;
      final gap = entries.length == 1 ? 0.0 : math.min(0.04, sweep / 4);
      paint.color = C.category(entries[i].key).$1;
      canvas.drawArc(rect, start + gap / 2, sweep - gap, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_PiePainter oldDelegate) => entries != oldDelegate.entries;
}
