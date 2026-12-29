import 'dart:math' as math;
import 'package:flutter/material.dart';

const pine = Color(0xff134b3c);
const paper = Color(0xfff7f8f2);
const mint = Color(0xffe4efe3);
const gold = Color(0xfffada83);
const ink = Color(0xff172e28);

class Load<T> extends StatelessWidget {
  const Load(this.future, this.retry, this.content, {super.key});
  final Future<T> future;
  final VoidCallback retry;
  final Widget Function(T) content;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (s.hasError) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.error.toString(), textAlign: TextAlign.center),
                TextButton.icon(
                  onPressed: retry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        );
      }
      return content(s.requireData);
    },
  );
}

void notice(BuildContext context, Object message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message.toString())));

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
  );
}

class BadgeIcon extends StatelessWidget {
  const BadgeIcon(this.icon, {this.color = mint, super.key});
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, color: pine, size: 23),
  );
}

class Landscape extends StatelessWidget {
  const Landscape({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: ColoredBox(
      color: pine,
      child: CustomPaint(
        painter: _Hills(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 55),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _Hills extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final paint = Paint()..color = gold;
    c.drawCircle(Offset(w - 53, h - 66), 24, paint);
    paint.color = const Color(0xff609876);
    c.drawPath(
      Path()
        ..moveTo(w * .28, h)
        ..quadraticBezierTo(w * .72, h - 66, w, h - 60)
        ..lineTo(w, h)
        ..close(),
      paint,
    );
    paint.color = const Color(0xff307159);
    c.drawPath(
      Path()
        ..moveTo(0, h - 28)
        ..quadraticBezierTo(w * .4, h - 61, w, h)
        ..lineTo(0, h)
        ..close(),
      paint,
    );
    paint.color = const Color(0xffaac777);
    c.drawPath(
      Path()
        ..moveTo(w * .47, h)
        ..quadraticBezierTo(w * .77, h - 40, w, h - 33)
        ..lineTo(w, h)
        ..close(),
      paint,
    );
    paint
      ..color = const Color(0xff779f59)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < 8; i++) {
      final x = w * .48 + i * w * .078;
      c.drawPath(
        Path()
          ..moveTo(x, h)
          ..quadraticBezierTo(
            x + 34,
            h - 17,
            w + 10,
            h - math.max(2, 32 - i * 4),
          ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Hills oldDelegate) => false;
}
