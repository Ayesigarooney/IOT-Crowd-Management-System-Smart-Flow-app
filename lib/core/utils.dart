import 'package:flutter/material.dart';

class Utils {
  static Color getOccupancyColor(int current, int max) {
    final percent = current / max;
    if (percent < 0.7) return Colors.green;
    if (percent < 0.9) return Colors.orange;
    return Colors.redAccent;
  }

  static String getStatusText(int current, int max) {
    final percent = current / max;
    if (percent >= 1.0) return "FULL";
    if (percent >= 0.8) return "BUSY";
    return "SAFE";
  }
}