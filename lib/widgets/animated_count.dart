import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class AnimatedCount extends StatelessWidget {
  final int value;

  const AnimatedCount({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: const Duration(milliseconds: 800),
      builder: (context, value, child) {
        return Text(
          value.toString(),
          style: const TextStyle(fontSize: 72, fontWeight: FontWeight.bold),
        ).animate().fadeIn().scale();
      },
    );
  }
}