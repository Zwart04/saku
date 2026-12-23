part of 'wallet.dart';

int walletColor(String name) {
  final key = name.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
  const brands = {
    'bankmas': 0xffda1926,
    'bca': 0xff0755a4,
    'blu': 0xff038ea9,
    'bri': 0xff00549a,
    'mandiri': 0xff003d79,
    'livin': 0xff007cd4,
    'bni': 0xff007b85,
    'wondr': 0xff007b85,
    'bsi': 0xff008d8a,
    'btn': 0xff174a95,
    'cimb': 0xffba1024,
    'octo': 0xffba1024,
    'ocbc': 0xffd71920,
    'danamon': 0xffd95415,
    'permata': 0xff057a64,
    'jago': 0xffdb7017,
    'jenius': 0xff008bc4,
    'seabank': 0xffef5516,
    'bankneo': 0xffcb8308,
    'gopay': 0xff008eb7,
    'gojek': 0xff008d46,
    'dana': 0xff108de4,
    'ovo': 0xff51358c,
    'shopee': 0xffed4928,
    'linkaja': 0xffd62430,
    'isaku': 0xff096fbd,
    'tunai': 0xff008760,
    'cash': 0xff008760,
    'investasi': 0xff146e69,
    'pinjaman': 0xff964027,
  };
  for (final brand in brands.entries) {
    if (key.contains(brand.key)) return brand.value;
  }
  return 0xff2354a7;
}

class _CardFace extends StatelessWidget {
  const _CardFace({
    required this.card,
    required this.amount,
    required this.hidden,
  });

  final WalletCard card;
  final int amount;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final icon = switch (card.kind) {
      'Bank' => Icons.account_balance_rounded,
      'Kartu kredit' => Icons.credit_card_rounded,
      'Dompet digital' => Icons.account_balance_wallet_rounded,
      'Tunai' => Icons.payments_rounded,
      'Investasi' => Icons.show_chart_rounded,
      'Pinjaman' => Icons.handshake_rounded,
      _ => Icons.savings_rounded,
    };
    final bank = card.kind == 'Bank' || card.kind == 'Kartu kredit';
    final balance = hidden ? 'Rp ••••••••' : formatRupiah(amount);
    return AspectRatio(
      aspectRatio: 1.6,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = constraints.maxWidth / 320;
          final mark = Icon(icon, color: Colors.white, size: 21 * scale);
          final title = TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            height: 1.1,
            fontSize: 17 * scale,
          );
          return ClipRRect(
            borderRadius: BorderRadius.circular(19 * scale),
            child: CustomPaint(
              painter: _CardArt(Color(card.color), card.kind),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (card.cover case final bytes?)
                    Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0, .38, .52, 1],
                        colors: [
                          const Color(0xa000081c),
                          Colors.transparent,
                          Colors.transparent,
                          const Color(0xed090e24),
                        ],
                      ),
                    ),
                  ),
                  if (!bank && card.cover == null)
                    Positioned(
                      right: 14 * scale,
                      top: 45 * scale,
                      child: Icon(
                        icon,
                        size: 96 * scale,
                        color: Colors.white24,
                      ),
                    ),
                  Positioned(
                    left: 14 * scale,
                    top: 9 * scale,
                    height: 26 * scale,
                    right: 52,
                    child: Row(
                      children: [
                        if (card.logo case final bytes?)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6 * scale),
                            child: Image.memory(
                              bytes,
                              width: 25 * scale,
                              height: 25 * scale,
                              fit: BoxFit.contain,
                              excludeFromSemantics: true,
                              errorBuilder: (_, _, _) => mark,
                            ),
                          )
                        else
                          mark,
                        SizedBox(width: 6 * scale),
                        Expanded(
                          child: Text(
                            card.name,
                            style: title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!card.included)
                          Flexible(
                            flex: 1,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: DecoratedBox(
                                decoration: const ShapeDecoration(
                                  color: Color(0x990a1220),
                                  shape: StadiumBorder(),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    'Dikecualikan',
                                    style: title.copyWith(
                                      fontSize: 11 * scale,
                                      color: const Color(0xffffdf91),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 14 * scale,
                    right: 14 * scale,
                    bottom: 14 * scale,
                    height: 42 * scale,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  card.last4.isEmpty ? 'Saldo' : card.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: title.copyWith(fontSize: 11 * scale),
                                ),
                              ),
                              if (card.last4.isNotEmpty)
                                Text(
                                  ' • ${card.last4}',
                                  style: title.copyWith(fontSize: 11 * scale),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                flex: 7,
                                child: FittedBox(
                                  alignment: Alignment.centerLeft,
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    balance,
                                    semanticsLabel: hidden
                                        ? 'Saldo disembunyikan'
                                        : balance,
                                    style: title.copyWith(
                                      fontSize: 22 * scale,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 6 * scale),
                              Expanded(
                                flex: 3,
                                child: FittedBox(
                                  alignment: Alignment.bottomRight,
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    card.kind,
                                    style: title.copyWith(fontSize: 11 * scale),
                                  ),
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
          );
        },
      ),
    );
  }
}

class _CardArt extends CustomPainter {
  const _CardArt(this.tint, this.kind);
  final Color tint;
  final String kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 200);
    const bounds = Rect.fromLTWH(0, 0, 320, 200);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(const Color(0x50ffb34a), tint),
          tint,
          Color.alphaBlend(const Color(0x68000c2e), tint),
        ],
        stops: const [0, .36, 1],
      ).createShader(bounds);
    canvas.drawRect(bounds, paint);
    // Preserve the brand hue while keeping light custom colors readable.
    if (tint.computeLuminance() > .45) {
      canvas.drawRect(bounds, Paint()..color = Colors.black26);
    }
    paint.shader = null;
    switch (kind) {
      case 'Bank':
      case 'Kartu kredit':
        final wave = Path()
          ..moveTo(0, 126)
          ..cubicTo(125, 158, 204, -7, 320, 32)
          ..lineTo(320, 200)
          ..lineTo(0, 200)
          ..close();
        canvas.drawPath(
          wave.shift(const Offset(0, -35)),
          paint..color = const Color(0x47000018),
        );
        canvas.drawPath(
          wave,
          paint
            ..shader = const LinearGradient(
              colors: [Color(0x77ffdbad), Color(0x24000019), Color(0x99ffbd91)],
            ).createShader(bounds),
        );
        paint.shader = null;
        canvas.drawPath(
          wave.shift(const Offset(0, 6)),
          paint..color = tint.withValues(alpha: .88),
        );
        _chip(canvas);
      case 'Dompet digital':
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 15;
        for (var i = 0; i < 6; i++) {
          canvas.drawCircle(
            const Offset(258, 92),
            60 + 26.0 * i,
            paint..color = const Color(0x16ffffff),
          );
        }
      case 'Tunai':
        paint
          ..style = PaintingStyle.stroke
          ..color = const Color(0x30ffffff);
        canvas.translate(245, 96);
        for (var i = 0; i < 32; i++) {
          canvas.rotate(math.pi / 32);
          canvas.drawOval(const Rect.fromLTWH(-137, -64, 274, 128), paint);
        }
      default:
        final peak = Path()
          ..moveTo(0, 136)
          ..lineTo(118, 62)
          ..lineTo(173, 87)
          ..lineTo(320, 5)
          ..lineTo(320, 200)
          ..lineTo(0, 200)
          ..close();
        for (var i = 0; i < 4; i++) {
          canvas.drawPath(peak, paint..color = const Color(0x18ffffff));
          canvas.translate(0, 17);
        }
    }
    canvas.restore();
  }

  void _chip(Canvas canvas) {
    const rect = Rect.fromLTWH(34, 71, 41, 32);
    final metal = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xffafa99e), Color(0xfff9f7ef), Color(0xffaaa9ad)],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      metal,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = Colors.black45;
    canvas.drawPath(
      Path()
        ..moveTo(47, 71)
        ..lineTo(47, 80)
        ..quadraticBezierTo(51, 87, 47, 94)
        ..lineTo(47, 103)
        ..moveTo(62, 71)
        ..lineTo(62, 80)
        ..quadraticBezierTo(58, 87, 62, 94)
        ..lineTo(62, 103)
        ..moveTo(34, 82)
        ..lineTo(48, 82)
        ..moveTo(34, 92)
        ..lineTo(48, 92)
        ..moveTo(61, 82)
        ..lineTo(75, 82)
        ..moveTo(61, 92)
        ..lineTo(75, 92),
      line,
    );
    line
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    for (var i = 0; i < 4; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(81, 87), radius: 6 + i * 5.0),
        -.55,
        1.1,
        false,
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_CardArt oldDelegate) =>
      oldDelegate.tint != tint || oldDelegate.kind != kind;
}
