import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/chess_dna_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/analytics_engine.dart';

/// Clean, honest rating progression line chart built on real imported game ratings.
class RatingLineChart extends StatelessWidget {
  const RatingLineChart({super.key, required this.points, this.height = 175});

  final List<RatingPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    if (points.length < 2) {
      return SizedBox(
        height: 80,
        child: Center(
          child: Text(
            'Need at least 2 rated games in this time control to plot a trend.',
            style: context.textStyles.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final spots = <FlSpot>[];
    var minY = points.first.rating.toDouble();
    var maxY = points.first.rating.toDouble();
    for (var i = 0; i < points.length; i++) {
      final y = points[i].rating.toDouble();
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
      spots.add(FlSpot(i.toDouble(), y));
    }
    final pad = math.max(15.0, (maxY - minY) * 0.2);

    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.only(right: 14),
        child: LineChart(
          LineChartData(
            minY: (minY - pad).floorToDouble(),
            maxY: (maxY + pad).ceilToDouble(),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: math.max(
                20.0,
                ((maxY - minY + pad * 2) / 3).roundToDouble(),
              ),
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: dna.border, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 42,
                  getTitlesWidget: (val, meta) {
                    if (val == meta.min || val == meta.max) {
                      return const SizedBox.shrink();
                    }
                    return Text(
                      val.round().toString(),
                      style: context.textStyles.bodySmall?.copyWith(
                        fontSize: 10.5,
                      ),
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  interval: math.max(1, (points.length - 1) / 3),
                  getTitlesWidget: (val, _) {
                    final idx = val.round().clamp(0, points.length - 1);
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        Formatters.shortDate(points[idx].date),
                        style: context.textStyles.bodySmall?.copyWith(
                          fontSize: 10,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => dna.surface,
                tooltipBorder: BorderSide(color: dna.border),
                getTooltipItems: (items) => items.map((spot) {
                  final pt = points[spot.x.round().clamp(0, points.length - 1)];
                  return LineTooltipItem(
                    '${pt.rating}\n${Formatters.shortDate(pt.date)} · ${pt.result.toUpperCase()}',
                    TextStyle(
                      fontFamily: ChessDnaTheme.bodyFont,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: dna.ink,
                    ),
                  );
                }).toList(),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                curveSmoothness: 0.25,
                color: dna.primary,
                barWidth: 2.4,
                dotData: FlDotData(
                  show: points.length <= 16,
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 3,
                    color: dna.accent,
                    strokeColor: dna.surface,
                    strokeWidth: 1.5,
                  ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  color: dna.primary.withValues(alpha: 0.09),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
