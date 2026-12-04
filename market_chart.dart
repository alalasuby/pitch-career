part of 'main.dart';

class _MarketHistoryChart extends StatefulWidget {
  const _MarketHistoryChart({required this.valuations, required this.rounds, required this.formatValue});

  final List<MarketValuation> valuations;
  final int rounds;
  final String Function(int) formatValue;

  @override
  State<_MarketHistoryChart> createState() => _MarketHistoryChartState();
}

class _MarketHistoryChartState extends State<_MarketHistoryChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    const height = 154.0;
    const pointSize = 24.0;
    final history = widget.valuations;
    final minimum = history.map((point) => point.value).reduce(min);
    final maximum = history.map((point) => point.value).reduce(max);
    final step = (max(100, (maximum - minimum) / 2) / 10).ceil() * 10;
    final low = max(0, minimum ~/ step * step - step);
    final high = (maximum ~/ step + 1) * step;
    final positions = [for (final (index, point) in history.indexed) Offset(
      history.length == 1 ? .5 : .05 + .90 * index / (history.length - 1),
      .08 + .84 * (high - point.value) / (high - low),
    )];
    final index = (_selected ?? history.length - 1).clamp(0, history.length - 1).toInt();
    final selected = history[index];
    final delta = index > 0 ? selected.value - history[index - 1].value : null;
    final accent = Theme.of(context).colorScheme.primary;

    return _Box(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Section('市場価値の推移'),
      const SizedBox(height: 8),
      Row(children: [
        SizedBox(height: height, child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.end,
          children: [for (final amount in [high, ((high + low) / 2).round(), low])
            Text(widget.formatValue(amount), style: const TextStyle(color: _muted, fontSize: 11))])),
        const SizedBox(width: 8),
        Expanded(child: LayoutBuilder(builder: (context, constraints) {
          final width = max(constraints.maxWidth, history.length * pointSize).toDouble();
          return SingleChildScrollView(scrollDirection: Axis.horizontal, reverse: true, child: SizedBox(width: width, height: height,
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned.fill(child: CustomPaint(painter: _MarketLinePainter(positions, accent, _frameColor(context)))),
              for (final (i, point) in positions.indexed)
                Positioned(left: point.dx * width - pointSize / 2, top: point.dy * height - pointSize / 2,
                  child: Semantics(selected: i == index, child: IconButton(
                    constraints: const BoxConstraints.tightFor(width: pointSize, height: pointSize),
                    padding: EdgeInsets.zero, visualDensity: VisualDensity.compact,
                    tooltip: '${history[i].label(widget.rounds)} ${widget.formatValue(history[i].value)}',
                    onPressed: () => setState(() => _selected = i),
                    icon: Icon(i == index ? Icons.circle : Icons.circle_outlined, color: accent, size: i == index ? 12 : 9),
                  ))),
            ]),
          ));
        })),
      ]),
      if (history.length > 1) Padding(padding: const EdgeInsets.only(top: 4), child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [_Hint(history.first.label(widget.rounds)), _Hint(history.last.label(widget.rounds))],
      )),
      const SizedBox(height: 8),
      Semantics(liveRegion: true, child: Text('${selected.label(widget.rounds)}　${widget.formatValue(selected.value)}',
        style: const TextStyle(fontWeight: FontWeight.w800))),
      if (delta != null) _Hint(delta == 0 ? '前回比 変動なし' : '前回比 ${delta > 0 ? '+' : '−'}${widget.formatValue(delta.abs())}'),
    ]));
  }
}

class _MarketLinePainter extends CustomPainter {
  const _MarketLinePainter(this.points, this.accent, this.grid);

  final List<Offset> points;
  final Color accent;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final guides = Paint()..color = grid;
    for (final fraction in [.08, .5, .92]) {
      final y = size.height * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guides);
    }
    final stroke = Paint()
      ..color = accent
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      canvas.drawLine(Offset(a.dx * size.width, a.dy * size.height), Offset(b.dx * size.width, b.dy * size.height), stroke);
    }
  }

  @override
  bool shouldRepaint(_MarketLinePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.accent != accent || oldDelegate.grid != grid;
}
