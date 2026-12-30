import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Small chart widgets drawn with Flutter's own painting, so the app needs no chart package.
/// Colours always come from the caller or the theme, so charts work in light and dark mode.

/// One slice of a [DonutChart] or one row of a [ChartLegend].
class ChartSegment {
  const ChartSegment({required this.label, required this.value, required this.color});

  final String label;
  final double value;
  final Color color;
}

/// Colour for a 0-100 score: good (75+), fair (50-75) or low (under 50).
Color percentColor(ColorScheme colors, double percent) {
  if (percent >= 75) return colors.primary;
  if (percent >= 50) return colors.tertiary;
  return colors.error;
}

/// `62.5` -> `62.5%`, `80.0` -> `80%`.
String formatPercent(double percent) {
  final rounded = (percent * 10).round() / 10;
  return rounded == rounded.roundToDouble() ? '${rounded.round()}%' : '$rounded%';
}

/// Ring chart with a label in the middle. Zero-value segments are skipped.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    required this.centerLabel,
    this.centerCaption = '',
    this.size = 150,
    this.strokeWidth = 18,
  });

  final List<ChartSegment> segments;
  final String centerLabel;
  final String centerCaption;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = segments
        .where((segment) => segment.value > 0)
        .map((segment) => '${segment.label} ${segment.value.round()}')
        .join(', ');
    return Semantics(
      label: '$centerLabel $centerCaption. $summary',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DonutPainter(
            segments: segments,
            strokeWidth: strokeWidth,
            trackColor: theme.colorScheme.surfaceContainerHighest,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerLabel,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (centerCaption.isNotEmpty)
                  Text(
                    centerCaption,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.segments, required this.strokeWidth, required this.trackColor});

  final List<ChartSegment> segments;
  final double strokeWidth;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (math.min(size.width, size.height) - strokeWidth) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = trackColor);

    final total = segments.fold<double>(0, (sum, segment) => sum + math.max(segment.value, 0));
    if (total <= 0) return;
    // A small gap between slices keeps neighbouring colours readable.
    final visible = segments.where((segment) => segment.value > 0).toList();
    final gap = visible.length > 1 ? 0.03 : 0.0;
    var start = -math.pi / 2;
    for (final segment in visible) {
      final sweep = segment.value / total * math.pi * 2;
      canvas.drawArc(rect, start + gap / 2, math.max(sweep - gap, 0.01), false,
          paint..color = segment.color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.segments != segments || old.trackColor != trackColor || old.strokeWidth != strokeWidth;
}

/// Coloured dots with a label and count, shown next to or below a [DonutChart].
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.segments});

  final List<ChartSegment> segments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final segment in segments)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: segment.color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(segment.label, style: theme.textTheme.bodySmall),
              const SizedBox(width: 4),
              Text(
                '${segment.value.round()}',
                style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
      ],
    );
  }
}

/// One bar of a [PercentBarChart].
class ChartBar {
  const ChartBar({required this.label, required this.percent});

  final String label;

  /// 0 to 100.
  final double percent;
}

/// Vertical bars on a 0-100 scale, coloured by [percentColor]. Scrolls sideways when there
/// are more bars than fit.
class PercentBarChart extends StatelessWidget {
  const PercentBarChart({super.key, required this.bars, this.height = 170, this.barWidth = 28});

  final List<ChartBar> bars;
  final double height;
  final double barWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const labelSpace = 40.0;
    final plotHeight = height - labelSpace;
    return Semantics(
      label: bars.map((bar) => '${bar.label} ${formatPercent(bar.percent)}').join(', '),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slot = math.max(barWidth + 24, constraints.maxWidth / math.max(bars.length, 1));
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final bar in bars)
                    SizedBox(
                      width: slot,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            formatPercent(bar.percent),
                            style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: barWidth,
                            height: math.max(plotHeight * (bar.percent.clamp(0, 100) / 100) - 18, 3),
                            decoration: BoxDecoration(
                              color: percentColor(colors, bar.percent),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                            ),
                          ),
                          SizedBox(
                            height: labelSpace - 6,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                bar.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A labelled horizontal bar on a 0-100 scale, for ranked lists such as subject scores.
class PercentProgressRow extends StatelessWidget {
  const PercentProgressRow({
    super.key,
    required this.label,
    required this.percent,
    this.caption = '',
  });

  final String label;
  final double percent;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      label: '$label ${formatPercent(percent)}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: theme.textTheme.bodyMedium, overflow: TextOverflow.ellipsis),
              ),
              if (caption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    caption,
                    style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
              Text(
                formatPercent(percent),
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: percent.clamp(0, 100) / 100,
              minHeight: 8,
              backgroundColor: colors.surfaceContainerHighest,
              color: percentColor(colors, percent),
            ),
          ),
        ],
      ),
    );
  }
}
