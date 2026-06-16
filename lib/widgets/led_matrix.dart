import 'dart:async';
import 'package:flutter/material.dart';

/// Capacity alert card widget.
///
/// Shows a styled card with a live countdown timer when the venue is full:
///   • 0–59 s  → red-accent border + "FULL FOR Xs"
///   • ≥ 60 s  → bright red border + pulsing glow + "⚠ PLEASE FREE UP SPACE"
class LedMatrix extends StatefulWidget {
  final String displayText;
  final bool isFull;

  /// The moment the venue became full. Pass [NotificationService.instance.fullSince].
  /// When null no timer is shown.
  final DateTime? fullSince;

  const LedMatrix({
    super.key,
    required this.displayText,
    this.isFull = false,
    this.fullSince,
  });

  @override
  State<LedMatrix> createState() => _LedMatrixState();
}

class _LedMatrixState extends State<LedMatrix>
    with SingleTickerProviderStateMixin {
  Timer? _ticker;
  int _secondsFull = 0;
  late AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _startTicker();
  }

  @override
  void didUpdateWidget(LedMatrix old) {
    super.didUpdateWidget(old);
    if (old.fullSince != widget.fullSince || old.isFull != widget.isFull) {
      _startTicker();
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _pulseCtrl.stop();
    _pulseCtrl.reset();

    if (widget.isFull && widget.fullSince != null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final secs = DateTime.now()
            .difference(widget.fullSince!)
            .inSeconds
            .clamp(0, 9999);
        setState(() => _secondsFull = secs);
        if (secs >= 60 && !_pulseCtrl.isAnimating) {
          _pulseCtrl.repeat(reverse: true);
        }
      });
      _secondsFull = DateTime.now()
          .difference(widget.fullSince!)
          .inSeconds
          .clamp(0, 9999);
      if (_secondsFull >= 60) _pulseCtrl.repeat(reverse: true);
    } else {
      _secondsFull = 0;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  bool get _isOverOneMinute => _secondsFull >= 60;

  Color get _borderColor => _isOverOneMinute
      ? Colors.red
      : (widget.isFull ? Colors.redAccent : Colors.amber);

  Color get _glowColor => _isOverOneMinute
      ? Colors.red
      : (widget.isFull ? Colors.red : Colors.amber);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (context, child) {
        final opacity =
            _isOverOneMinute ? (0.4 + _pulseCtrl.value * 0.6) : 1.0;
        return Opacity(opacity: opacity, child: child);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: _isOverOneMinute
              ? Colors.red.withOpacity(0.08)
              : (widget.isFull
                  ? Colors.redAccent.withOpacity(0.06)
                  : const Color(0xFF111827)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _borderColor,
            width: widget.isFull ? 2.5 : 1.5,
          ),
          boxShadow: widget.isFull
              ? [
                  BoxShadow(
                    color: _glowColor.withOpacity(
                        _isOverOneMinute ? 0.45 : 0.25),
                    blurRadius: _isOverOneMinute ? 24 : 16,
                    spreadRadius: _isOverOneMinute ? 4 : 2,
                  ),
                ]
              : [],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // ── Status icon + main label ──────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _isOverOneMinute
                      ? Icons.warning_rounded
                      : (widget.isFull
                          ? Icons.block
                          : Icons.check_circle_outline),
                  color: widget.isFull ? _borderColor : Colors.green,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(
                  widget.displayText,
                  style: TextStyle(
                    color: widget.isFull ? _borderColor : Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.4,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),

            // ── Timer row (only when full and timer is running) ───────
            if (widget.isFull && widget.fullSince != null) ...[
              const SizedBox(height: 14),
              _TimerDisplay(
                secondsFull: _secondsFull,
                isOverOneMinute: _isOverOneMinute,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Timer display ─────────────────────────────────────────────────────────────

class _TimerDisplay extends StatelessWidget {
  final int secondsFull;
  final bool isOverOneMinute;

  const _TimerDisplay({
    required this.secondsFull,
    required this.isOverOneMinute,
  });

  @override
  Widget build(BuildContext context) {
    final mins = secondsFull ~/ 60;
    final secs = secondsFull % 60;
    final timeStr = mins > 0
        ? '${mins}m ${secs.toString().padLeft(2, '0')}s'
        : '${secs}s';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isOverOneMinute
            ? Colors.red.withOpacity(0.15)
            : Colors.redAccent.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOverOneMinute ? Colors.red : Colors.redAccent,
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isOverOneMinute ? Icons.timer_off : Icons.timer,
                color: isOverOneMinute ? Colors.red : Colors.redAccent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'FULL FOR  $timeStr',
                style: TextStyle(
                  color: isOverOneMinute ? Colors.red : Colors.redAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  fontFamily: 'monospace',
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          if (isOverOneMinute) ...[
            const SizedBox(height: 6),
            const Text(
              '⚠   PLEASE FREE UP SPACE IMMEDIATELY',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
