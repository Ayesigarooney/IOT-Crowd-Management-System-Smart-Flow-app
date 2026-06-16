import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../core/utils.dart';

class RadialGauge extends StatelessWidget {
  final int current;
  final int max;

  const RadialGauge({super.key, required this.current, required this.max});

  @override
  Widget build(BuildContext context) {
    final percent = (current / max).clamp(0.0, 1.0);
    final color = Utils.getOccupancyColor(current, max);

    return SizedBox(
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            height: 220,
            width: 220,
            child: PieChart(
              PieChartData(
                sectionsSpace: 0,
                centerSpaceRadius: 70,
                sections: [
                  PieChartSectionData(
                    value: percent * 100,
                    color: color,
                    radius: 100,
                    showTitle: false,
                  ),
                  PieChartSectionData(
                    value: 100 - percent * 100,
                    color: Colors.grey[800],
                    radius: 100,
                    showTitle: false,
                  ),
                ],
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$current',
                style: const TextStyle(fontSize: 68, fontWeight: FontWeight.bold),
              ),
              Text(
                '/ $max',
                style: const TextStyle(fontSize: 22, color: Colors.grey),
              ),
              Text(
                Utils.getStatusText(current, max),
                style: TextStyle(fontSize: 18, color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }
}