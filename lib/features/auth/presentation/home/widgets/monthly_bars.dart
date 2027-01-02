import '../../../../../core/utils/currency_formatter.dart';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class MonthlyBars extends StatelessWidget {
  const MonthlyBars({
    super.key,
    required this.months,
    required this.values,
    required this.colors,
    required this.labels,
    this.onMonthTap,
  });
  final List<DateTime> months;
  final List<List<int>> values;
  final List<Color> colors;
  final List<String> labels;
  final ValueChanged<int>? onMonthTap;

  @override
  Widget build(BuildContext context) {
    final max = values.expand((row) => row).fold<int>(0, math.max);
    final scale = max > 0 ? max.toDouble() : 1.0;
    final compact = NumberFormat.compact(locale: 'en_US');
    final date = DateFormat('MMM yyyy');
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    final width = math.max(74, colors.length * 40 + 12);
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: SizedBox(
              width: math.max(box.maxWidth, months.length * width.toDouble()),
              height: 260,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  minY: 0,
                  maxY: scale * 1.18,
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: scale / 4,
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: Colors.grey.shade200, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: hidden,
                    rightTitles: hidden,
                    topTitles: hidden,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= months.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              date.format(months[index]),
                              style: const TextStyle(fontSize: 11),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    handleBuiltInTouches: false,
                    touchCallback: (event, response) {
                      final spot = response?.spot;
                      if (event is FlTapUpEvent && spot != null) {
                        onMonthTap?.call(spot.touchedBarGroupIndex);
                      }
                    },
                    touchTooltipData: BarTouchTooltipData(
                      tooltipMargin: 4,
                      tooltipPadding: EdgeInsets.zero,
                      getTooltipColor: (_) => Colors.transparent,
                      getTooltipItem: (group, i, rod, j) => rod.toY == 0
                          ? null
                          : BarTooltipItem(
                              compact.format(rod.toY),
                              TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                                color: rod.color,
                              ),
                            ),
                    ),
                  ),
                  barGroups: [
                    for (final (i, row) in values.indexed)
                      BarChartGroupData(
                        x: i,
                        barsSpace: 10,
                        showingTooltipIndicators: [
                          for (final (j, value) in row.indexed)
                            if (value > 0) j,
                        ],
                        barRods: [
                          for (final (j, value) in row.indexed)
                            BarChartRodData(
                              toY: value.toDouble(),
                              color: colors[j],
                              width: 30,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(5),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ExpansionTile(
          title: const Text('Monthly values'),
          children: [
            for (int i = months.length - 1; i >= 0; i--)
              ListTile(
                title: Text(date.format(months[i])),
                subtitle: Text(
                  [
                    for (final (j, amount) in values[i].indexed)
                      '${labels[j]}: ${CurrencyFormatter.formatVNDWithSymbol(amount)}',
                  ].join('\n'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
