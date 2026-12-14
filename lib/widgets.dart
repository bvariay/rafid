import 'package:flutter/material.dart';

/// The Rafid "R" mark, drawn in code so no image asset is needed.
class RafidMark extends StatelessWidget {
  final double size;
  const RafidMark({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: size, height: size, child: CustomPaint(painter: _MarkPainter()));
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 256;
    final bg = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height), Radius.circular(58 * k));
    canvas.drawRRect(bg, Paint()..color = const Color(0xFF0F766E));

    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 24 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final r = Path()
      ..moveTo(94 * k, 196 * k)
      ..lineTo(94 * k, 62 * k)
      ..lineTo(138 * k, 62 * k)
      ..arcToPoint(Offset(138 * k, 140 * k), radius: Radius.circular(39 * k), clockwise: true)
      ..lineTo(94 * k, 140 * k);
    final leg = Path()
      ..moveTo(138 * k, 140 * k)
      ..cubicTo(156 * k, 150 * k, 162 * k, 176 * k, 184 * k, 196 * k);
    canvas.drawPath(r, stroke);
    canvas.drawPath(leg, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Future<bool> confirmDialog(BuildContext context, String title, String body) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تأكيد')),
      ],
    ),
  );
  return ok == true;
}

/// Asks for an amount and an optional note. Returns null if cancelled.
Future<({double amount, String note})?> amountDialog(BuildContext context, String title) {
  final amount = TextEditingController();
  final note = TextEditingController();
  return showDialog<({double amount, String note})>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'المبلغ', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: note,
              decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)', border: OutlineInputBorder()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        FilledButton(
          onPressed: () {
            final v = double.tryParse(amount.text.trim());
            if (v == null || v <= 0) return;
            Navigator.pop(ctx, (amount: v, note: note.text.trim()));
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}

/// Name + phone form used for both customers and suppliers.
Future<({String name, String phone})?> contactDialog(
    BuildContext context, String title, {String name = '', String phone = ''}) {
  final n = TextEditingController(text: name);
  final p = TextEditingController(text: phone);
  return showDialog<({String name, String phone})>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: n,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'الاسم', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: p,
              decoration: const InputDecoration(labelText: 'الهاتف (اختياري)', border: OutlineInputBorder()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        FilledButton(
          onPressed: () {
            if (n.text.trim().isEmpty) return;
            Navigator.pop(ctx, (name: n.text.trim(), phone: p.text.trim()));
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}

String shortDate(Object? iso) {
  final d = DateTime.tryParse('$iso');
  if (d == null) return '$iso';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';
}
