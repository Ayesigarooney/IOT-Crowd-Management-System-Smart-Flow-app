import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TrendIndicator extends StatelessWidget {
  final String trend;
  final double? value;
  final bool showValue;

  const TrendIndicator({
    super.key,
    required this.trend,
    this.value,
    this.showValue = true,
  });

  @override
  Widget build(BuildContext context) {
    final trendData = _getTrendData();
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: trendData['color'].withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: trendData['color'].withOpacity(0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            trendData['icon'],
            size: 14,
            color: trendData['color'],
          ),
          const SizedBox(width: 6),
          Text(
            trendData['label'],
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: trendData['color'],
            ),
          ),
          if (showValue && value != null) ...[
            const SizedBox(width: 4),
            Text(
              '${value!.toStringAsFixed(1)}%',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: trendData['color'],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Map<String, dynamic> _getTrendData() {
    switch (trend.toLowerCase()) {
      case 'rapidly_increasing':
      case 'increasing':
        return {
          'icon': Icons.trending_up,
          'label': 'Increasing',
          'color': const Color(0xFFEF4444),
        };
      case 'rapidly_decreasing':
      case 'decreasing':
        return {
          'icon': Icons.trending_down,
          'label': 'Decreasing',
          'color': const Color(0xFF10B981),
        };
      case 'stable':
        return {
          'icon': Icons.trending_flat,
          'label': 'Stable',
          'color': const Color(0xFF3B82F6),
        };
      default:
        return {
          'icon': Icons.help_outline,
          'label': 'Unknown',
          'color': Colors.grey,
        };
    }
  }
}
