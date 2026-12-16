import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/geo.dart';
import '../../domain/harvest_check.dart';
import '../../domain/models.dart';
import '../../theme/app_theme.dart';

/// A titled card with an optional icon and action.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.icon,
    this.trailing,
    this.subtitle,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 16),
    this.onTap,
  });

  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final String? subtitle;
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[Icon(icon, size: 20, color: theme.colorScheme.primary), const SizedBox(width: 8)],
                Expanded(child: Text(title!, style: theme.textTheme.titleMedium)),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: theme.textTheme.bodySmall)],
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// A big number with a small label.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.icon, this.color, this.caption});

  final String label;
  final String value;
  final IconData? icon;
  final Color? color;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ),
        if (caption != null)
          Text(caption!, style: theme.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

/// A grid of [StatTile]s, two per row on phones.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth > 560 ? 3 : 2;
        final width = (c.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 16,
          children: [for (final w in children) SizedBox(width: width, child: w)],
        );
      },
    );
  }
}

enum Tone { info, ok, warning, problem, neutral }

Color toneColor(BuildContext context, Tone tone) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  switch (tone) {
    case Tone.ok:
      return dark ? const Color(0xFF8FD4A6) : Brand.ok;
    case Tone.warning:
      return dark ? const Color(0xFFF2C46D) : Brand.warning;
    case Tone.problem:
      return dark ? const Color(0xFFF2B8B5) : Brand.problem;
    case Tone.info:
      return dark ? const Color(0xFFA7C4D3) : Brand.info;
    case Tone.neutral:
      return Theme.of(context).colorScheme.onSurfaceVariant;
  }
}

Tone severityTone(FlagSeverity s) => switch (s) {
  FlagSeverity.problem => Tone.problem,
  FlagSeverity.warning => Tone.warning,
  FlagSeverity.info => Tone.info,
};

IconData severityIcon(FlagSeverity s) => switch (s) {
  FlagSeverity.problem => Icons.error_rounded,
  FlagSeverity.warning => Icons.warning_amber_rounded,
  FlagSeverity.info => Icons.info_outline_rounded,
};

/// A tinted note with an icon.
class Callout extends StatelessWidget {
  const Callout({
    super.key,
    required this.text,
    this.title,
    this.icon = Icons.info_outline_rounded,
    this.tone = Tone.info,
    this.action,
  });

  final String text;
  final String? title;
  final IconData icon;
  final Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(context, tone);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) Text(title!, style: theme.textTheme.titleSmall?.copyWith(color: color)),
                Text(text, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface)),
                if (action != null) ...[const SizedBox(height: 4), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A friendly placeholder for an empty list.
class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.icon, required this.title, required this.message, this.action});

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
            child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(height: 10),
          Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(message, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

/// A labeled progress bar, used for harvest against cruise.
class ProgressRow extends StatelessWidget {
  const ProgressRow({
    super.key,
    required this.label,
    required this.fraction,
    required this.trailing,
    this.caption,
    this.over = false,
  });

  final String label;
  final double? fraction;
  final String trailing;
  final String? caption;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = over ? toneColor(context, Tone.warning) : theme.colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
            Text(trailing, style: theme.textTheme.labelLarge?.copyWith(color: color)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: fraction == null ? 0 : fraction!.clamp(0, 1).toDouble(),
            minHeight: 8,
            color: color,
          ),
        ),
        if (caption != null) ...[const SizedBox(height: 4), Text(caption!, style: theme.textTheme.bodySmall)],
      ],
    );
  }
}

/// A small colored pill.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.tone = Tone.neutral, this.icon});

  final String text;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Text(
            text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

Tone statusTone(SaleStatus s) => switch (s) {
  SaleStatus.planning => Tone.info,
  SaleStatus.marketing => Tone.warning,
  SaleStatus.underContract => Tone.ok,
  SaleStatus.harvesting => Tone.ok,
  SaleStatus.closed => Tone.neutral,
};

/// A to-scale outline of the stands, for cards and previews.
class StandSketch extends StatelessWidget {
  const StandSketch({
    super.key,
    required this.stands,
    this.highlight,
    this.plots = const [],
    this.height = 160,
    this.showLabels = true,
  });

  final List<Stand> stands;
  final String? highlight;
  final List<GeoPoint> plots;
  final double height;
  final bool showLabels;

  /// The color the sketch uses for the stand at [index].
  static Color colorFor(int index) => _StandPainter._colors[index % _StandPainter._colors.length];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.dark ? const Color(0xFF1A231C) : const Color(0xFFF1EEE3),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: CustomPaint(
          painter: _StandPainter(
            stands: stands.where((s) => s.hasBoundary).toList(),
            highlight: highlight,
            plots: plots,
            labelStyle: theme.textTheme.labelSmall!.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
            showLabels: showLabels,
            grid: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _StandPainter extends CustomPainter {
  _StandPainter({
    required this.stands,
    required this.highlight,
    required this.plots,
    required this.labelStyle,
    required this.showLabels,
    required this.grid,
  });

  final List<Stand> stands;
  final String? highlight;
  final List<GeoPoint> plots;
  final TextStyle labelStyle;
  final bool showLabels;
  final Color grid;

  static const _colors = [Brand.forest, Brand.bark, Color(0xFF3F7F8C), Color(0xFF8C6D1F)];

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (stands.isEmpty) return;
    final bounds = Geo.bounds([...stands.expand((s) => s.boundary), ...plots])!;
    final cosLat = math.cos(bounds.center.latitude * math.pi / 180);
    const pad = 22.0;
    final spanX = math.max(bounds.width * cosLat, 1e-9);
    final spanY = math.max(bounds.height, 1e-9);
    final scale = math.min((size.width - 2 * pad) / spanX, (size.height - 2 * pad) / spanY);
    final offX = (size.width - spanX * scale) / 2;
    final offY = (size.height - spanY * scale) / 2;
    Offset project(GeoPoint p) => Offset(
      offX + (p.longitude - bounds.west) * cosLat * scale,
      size.height - (offY + (p.latitude - bounds.south) * scale),
    );

    for (var i = 0; i < stands.length; i++) {
      final s = stands[i];
      final color = _colors[i % _colors.length];
      final dim = highlight != null && highlight != s.id;
      final path = Path()..addPolygon(s.boundary.map(project).toList(), true);
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: dim ? 0.08 : 0.22));
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: dim ? 0.35 : 1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      );
    }
    final dot = Paint()..color = Brand.amber;
    final ring = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final p in plots) {
      final o = project(p);
      canvas.drawCircle(o, 4, dot);
      canvas.drawCircle(o, 4, ring);
    }
    if (!showLabels) return;
    for (final s in stands) {
      final c = Geo.centroid(s.boundary);
      if (c == null) continue;
      final tp = TextPainter(
        text: TextSpan(text: '${s.name}\n${s.acres.toStringAsFixed(1)} ac', style: labelStyle),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 140);
      final o = project(c);
      final rect = Rect.fromCenter(center: o, width: tp.width + 10, height: tp.height + 6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
      tp.paint(canvas, Offset(o.dx - tp.width / 2, o.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_StandPainter old) => old.stands != stands || old.highlight != highlight || old.plots != plots;
}

/// The Stumpbook mark: a stump's growth rings with a check.
class StumpLogo extends StatelessWidget {
  const StumpLogo({super.key, this.size = 64, this.rounded = true});

  final double size;
  final bool rounded;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _LogoPainter(rounded)),
  );
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.rounded);
  final bool rounded;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    canvas.scale(s);
    final bg = Paint()..color = Brand.forest;
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 512, 512), Radius.circular(rounded ? 112 : 0)),
      bg,
    );
    canvas.drawCircle(const Offset(256, 256), 172, Paint()..color = Brand.bark);
    canvas.drawCircle(const Offset(256, 256), 150, Paint()..color = const Color(0xFFF3E3C3));
    final ringPaint = Paint()
      ..color = Brand.amber
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11;
    canvas.drawCircle(const Offset(259, 253), 120, ringPaint);
    canvas.drawCircle(const Offset(263, 249), 89, ringPaint);
    canvas.drawCircle(const Offset(266, 246), 58, ringPaint);
    canvas.drawCircle(const Offset(268, 244), 14, Paint()..color = Brand.bark);
    final check = Path()
      ..moveTo(168, 262)
      ..lineTo(230, 324)
      ..lineTo(356, 192);
    canvas.drawPath(
      check,
      Paint()
        ..color = const Color(0xFFF3E3C3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 64
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      check,
      Paint()
        ..color = Brand.forest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 40
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.rounded != rounded;
}

/// Shows a short message at the bottom of the screen.
void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Asks a yes/no question.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String action = 'Delete',
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}
