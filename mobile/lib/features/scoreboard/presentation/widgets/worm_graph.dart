import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// Cumulative-runs-per-over comparison between the two innings — the
/// classic cricket "worm" graph. Each series is a list of (over,
/// cumulativeRuns) points from ScorecardCalculator.wormGraphPoints.
class WormGraph extends StatelessWidget {
  const WormGraph({
    required this.innings1Points,
    required this.innings1Label,
    this.innings2Points,
    this.innings2Label,
    super.key,
  });

  final List<(int, int)> innings1Points;
  final String innings1Label;
  final List<(int, int)>? innings2Points;
  final String? innings2Label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (innings1Points.length <= 1) {
      return const SizedBox(
        height: 160,
        child: Center(child: Text('Not enough overs yet to graph.')),
      );
    }

    return SizedBox(
      height: 220,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: scheme.primary, label: innings1Label),
              if (innings2Points != null && innings2Label != null) ...[
                const SizedBox(width: 16),
                _LegendDot(color: scheme.secondary, label: innings2Label!),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                titlesData: const FlTitlesData(
                  topTitles: AxisTitles(),
                  rightTitles: AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 24),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 36),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (final (over, runs) in innings1Points)
                        FlSpot(over.toDouble(), runs.toDouble()),
                    ],
                    color: scheme.primary,
                    dotData: const FlDotData(show: false),
                  ),
                  if (innings2Points != null)
                    LineChartBarData(
                      spots: [
                        for (final (over, runs) in innings2Points!)
                          FlSpot(over.toDouble(), runs.toDouble()),
                      ],
                      color: scheme.secondary,
                      dotData: const FlDotData(show: false),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, color: color),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
