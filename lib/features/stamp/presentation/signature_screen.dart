import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../shared/providers/app_providers.dart';

class SignatureScreen extends ConsumerStatefulWidget {
  const SignatureScreen({super.key});

  @override
  ConsumerState<SignatureScreen> createState() => _SignatureScreenState();
}

class _SignatureScreenState extends ConsumerState<SignatureScreen> {
  final _boundaryKey = GlobalKey();
  final _points = <Offset?>[];
  Color _color = Colors.black;
  double _strokeWidth = 4;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.go('/stamps'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Draw Signature'),
        actions: [
          IconButton(
            tooltip: 'Clear',
            onPressed: _points.isEmpty ? null : () => setState(_points.clear),
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton.filled(
            tooltip: 'Save',
            onPressed: _points.whereType<Offset>().isEmpty ? null : () => _save(context),
            icon: const Icon(Icons.check_rounded),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassPanel(
              padding: const EdgeInsets.all(12),
              child: AspectRatio(
                aspectRatio: 1.7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: GestureDetector(
                      onPanStart: (details) => _addPoint(details.localPosition),
                      onPanUpdate: (details) => _addPoint(details.localPosition),
                      onPanEnd: (_) => _addPoint(null),
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: CustomPaint(
                          painter: _SignaturePainter(_points, _color, _strokeWidth),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            GlassPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ink', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final color in [Colors.black, Colors.blueGrey, Colors.indigo, Colors.red.shade800])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => setState(() => _color = color),
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: color,
                              child: _color == color ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.line_weight_rounded),
                      Expanded(
                        child: Slider(
                          min: 2,
                          max: 9,
                          value: _strokeWidth,
                          onChanged: (value) => setState(() => _strokeWidth = value),
                        ),
                      ),
                      Text(_strokeWidth.toStringAsFixed(0)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addPoint(Offset? point) {
    setState(() => _points.add(point));
  }

  Future<void> _save(BuildContext context) async {
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final data = bytes?.buffer.asUint8List();
      if (data == null) throw StateError('Could not render signature');

      final stamp = await ref.read(fileServiceProvider).saveSignature(Uint8List.fromList(data));
      await ref.read(stampsControllerProvider.notifier).saveSignature(stamp);
      if (!context.mounted) return;
      showAppSnackBar(context, 'Signature saved');
      Navigator.pop(context);
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not save signature: $error');
    }
  }
}

class _SignaturePainter extends CustomPainter {
  const _SignaturePainter(this.points, this.color, this.strokeWidth);

  final List<Offset?> points;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    for (var i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      if (current != null && next != null) {
        canvas.drawLine(current, next, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
