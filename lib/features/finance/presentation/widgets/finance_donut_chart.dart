import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';

const List<Color> kFinanceChartPalette = [
  Color(0xFF3B82F6), // Soft Blue
  Color(0xFF10B981), // Sage Emerald
  Color(0xFFF59E0B), // Warm Amber
  Color(0xFFEF4444), // Soft Coral
  Color(0xFF8B5CF6), // Soft Lavender
  Color(0xFF06B6D4), // Muted Cyan
  Color(0xFFEC4899), // Soft Rose
  Color(0xFF64748B), // Slate Gray
];

class FinanceDonutSegment {
  final String label;
  final double amount;
  final int count;
  final double percentage;
  final Color color;

  const FinanceDonutSegment({
    required this.label,
    required this.amount,
    required this.count,
    required this.percentage,
    required this.color,
  });
}

class FinanceDonutChart extends StatefulWidget {
  final List<FinanceDonutSegment> segments;
  final bool hideAmounts;
  final int? selectedIndex;
  final ValueChanged<int?>? onSelectSegment;

  const FinanceDonutChart({
    super.key,
    required this.segments,
    this.hideAmounts = false,
    this.selectedIndex,
    this.onSelectSegment,
  });

  @override
  State<FinanceDonutChart> createState() => _FinanceDonutChartState();
}

class _FinanceDonutChartState extends State<FinanceDonutChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant FinanceDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segments.length != widget.segments.length ||
        _segmentsSignature(oldWidget.segments) !=
            _segmentsSignature(widget.segments)) {
      _controller.forward(from: 0);
    }
  }

  String _segmentsSignature(List<FinanceDonutSegment> items) =>
      items.map((e) => '${e.label}:${e.amount.toStringAsFixed(0)}').join('|');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details, double size) {
    if (widget.segments.isEmpty || widget.onSelectSegment == null) return;
    final center = Offset(size / 2, size / 2);
    final delta = details.localPosition - center;
    final dist = delta.distance;
    final outerRadius = size / 2;
    final innerRadius = outerRadius * 0.44;
    if (dist < innerRadius || dist > outerRadius) {
      widget.onSelectSegment!(null);
      return;
    }

    var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;

    final total = widget.segments.fold<double>(0, (s, e) => s + e.amount);
    if (total <= 0) return;

    double running = 0;
    for (int i = 0; i < widget.segments.length; i++) {
      final sweep = (widget.segments[i].amount / total) * math.pi * 2;
      if (angle >= running && angle <= running + sweep) {
        widget.onSelectSegment!(widget.selectedIndex == i ? null : i);
        return;
      }
      running += sweep;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeIdx = widget.selectedIndex;
    final activeSeg =
        activeIdx != null && activeIdx >= 0 && activeIdx < widget.segments.length
        ? widget.segments[activeIdx]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GestureDetector(
              onTapDown: (details) => _handleTapDown(details, 148),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  size: const Size(148, 148),
                  painter: _DonutPainter(
                    segments: widget.segments,
                    progress: Curves.easeOutCubic.transform(_controller.value),
                    selectedIndex: activeIdx,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < widget.segments.length; i++)
                    InkWell(
                      onTap: widget.onSelectSegment == null
                          ? null
                          : () => widget.onSelectSegment!(
                              activeIdx == i ? null : i,
                            ),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: activeIdx == i
                              ? widget.segments[i].color.withValues(alpha: 0.1)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: widget.segments[i].color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.segments[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: activeIdx == i
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${widget.segments[i].percentage.toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: activeIdx == i
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (activeSeg != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: activeSeg.color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: activeSeg.color.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: activeSeg.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${activeSeg.label} (${activeSeg.count} trx · ${activeSeg.percentage.toStringAsFixed(1)}%)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Text(
                  widget.hideAmounts
                      ? 'Rp ••••••'
                      : AppFormatters.rupiah(activeSeg.amount),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: activeSeg.color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<FinanceDonutSegment> segments;
  final double progress;
  final int? selectedIndex;

  const _DonutPainter({
    required this.segments,
    required this.progress,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final total = segments.fold<double>(0, (sum, e) => sum + e.amount);

    if (segments.isEmpty || total <= 0) {
      final emptyPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28
        ..color = const Color(0xFFE2E8F0);
      canvas.drawCircle(center, (size.width / 2) - 18, emptyPaint);
      return;
    }

    var startAngle = -math.pi / 2;
    for (int i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final isSelected = selectedIndex == i;
      final strokeWidth = isSelected ? 28.0 : 24.0;
      final radius = (size.width / 2) - 18;
      final sweep = (seg.amount / total) * math.pi * 2 * progress;
      if (sweep <= 0) continue;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..color = seg.color;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.segments != segments ||
      oldDelegate.progress != progress ||
      oldDelegate.selectedIndex != selectedIndex;
}

class FinanceCategoryBreakdownRow extends StatelessWidget {
  final String category;
  final double amount;
  final int count;
  final double percentage;
  final Color color;
  final bool hideAmounts;
  final VoidCallback? onTap;

  const FinanceCategoryBreakdownRow({
    super.key,
    required this.category,
    required this.amount,
    required this.count,
    required this.percentage,
    required this.color,
    this.hideAmounts = false,
    this.onTap,
  });

  IconData _iconForCategory(String cat) {
    final low = cat.toLowerCase();
    if (low.contains('material') || low.contains('bahan')) {
      return Icons.inventory_2_outlined;
    }
    if (low.contains('upah') || low.contains('tukang') || low.contains('gaji')) {
      return Icons.engineering_outlined;
    }
    if (low.contains('alat') || low.contains('sewa')) {
      return Icons.construction_outlined;
    }
    if (low.contains('transport') || low.contains('bbm') || low.contains('kirim')) {
      return Icons.local_shipping_outlined;
    }
    if (low.contains('termin') || low.contains('dp') || low.contains('invoice')) {
      return Icons.payments_outlined;
    }
    if (low.contains('operasional') || low.contains('kantor')) {
      return Icons.receipt_long_outlined;
    }
    return Icons.category_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final clampedRatio = (percentage / 100.0).clamp(0.0, 1.0);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(_iconForCategory(category), color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        hideAmounts
                            ? 'Rp ••••••'
                            : AppFormatters.rupiah(amount),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: clampedRatio,
                            minHeight: 6,
                            backgroundColor: const Color(0xFFE2E8F0),
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$count trx · ${percentage.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
