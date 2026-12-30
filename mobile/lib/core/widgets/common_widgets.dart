import 'package:material_ui/material_ui.dart';

import '../theme/chess_dna_theme.dart';

/// Compact section heading with modern sans hierarchy and optional trailing link.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.textStyles.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 1),
                Text(subtitle!, style: context.textStyles.bodySmall),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: context.textStyles.labelMedium?.copyWith(
                      color: dna.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 1),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: dna.primary,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Restrained surface container reserved for primary focal blocks and grouped controls.
class DnaSurface extends StatelessWidget {
  const DnaSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color,
    this.borderColor,
    this.bordered = true,
    this.onTap,
    this.borderRadius = 14,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final bool bordered;
  final VoidCallback? onTap;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final radius = BorderRadius.circular(borderRadius);
    return Material(
      color: color ?? dna.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: bordered
            ? BorderSide(color: borderColor ?? dna.border)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Open-canvas list divider container avoiding repetitive card boxes around every row.
class DnaListGroup extends StatelessWidget {
  const DnaListGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1)
            Divider(height: 1, thickness: 1, color: dna.border.withValues(alpha: 0.7)),
        ],
      ],
    );
  }
}

/// Compact uppercase category eyebrow label.
class EyebrowLabel extends StatelessWidget {
  const EyebrowLabel(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Text(
      text.toUpperCase(),
      style: context.textStyles.labelSmall?.copyWith(
        color: color ?? dna.accent,
        letterSpacing: 0.9,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// Compact semantic tag pill.
class DnaTag extends StatelessWidget {
  const DnaTag({
    super.key,
    required this.label,
    this.color,
    this.backgroundColor,
    this.icon,
  });

  final String label;
  final Color? color;
  final Color? backgroundColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final fg = color ?? dna.primary;
    final bg = backgroundColor ?? dna.primarySoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textStyles.labelSmall?.copyWith(
                color: fg,
                letterSpacing: 0.05,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean empty-state panel with clear single primary action.
class DnaEmptyState extends StatelessWidget {
  const DnaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return DnaSurface(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: dna.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 24, color: dna.primary),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.textStyles.titleLarge,
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.textStyles.bodyMedium,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ),
          ],
          if (secondaryLabel != null && onSecondary != null) ...[
            const SizedBox(height: 6),
            TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Crisp error state card with retry affordance.
class DnaErrorState extends StatelessWidget {
  const DnaErrorState({
    super.key,
    required this.message,
    this.title = 'Something went wrong',
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return DnaSurface(
      borderColor: dna.loss.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: 26, color: dna.loss),
          const SizedBox(height: 8),
          Text(
            title,
            style: context.textStyles.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: context.textStyles.bodyMedium,
            textAlign: TextAlign.center,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Subtle loading placeholder.
class DnaLoadingBlock extends StatelessWidget {
  const DnaLoadingBlock({super.key, this.label = 'Loading…'});
  final String label;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: dna.primary,
              ),
            ),
            const SizedBox(height: 10),
            Text(label, style: context.textStyles.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Tabular inline metric cell designed for clean 3-up strips without loud card chrome.
class MetricValue extends StatelessWidget {
  const MetricValue({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.valueColor,
    this.compact = false,
  });

  final String label;
  final String value;
  final String? caption;
  final Color? valueColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textStyles.bodySmall,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: (compact
                  ? context.textStyles.titleLarge
                  : context.textStyles.headlineMedium)
              ?.copyWith(
                fontWeight: FontWeight.w700,
                color: valueColor ?? dna.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 1),
          Text(
            caption!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textStyles.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ],
    );
  }
}

/// Bulletproof Win / Draw / Loss segmented bar rendered via CustomPainter.
class WdlBar extends StatelessWidget {
  const WdlBar({
    super.key,
    required this.wins,
    required this.draws,
    required this.losses,
    this.height = 8,
  });

  final int wins;
  final int draws;
  final int losses;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _WdlBarPainter(
          wins: wins,
          draws: draws,
          losses: losses,
          winColor: dna.win,
          drawColor: dna.draw.withValues(alpha: 0.55),
          lossColor: dna.loss,
          trackColor: dna.surfaceMuted,
        ),
      ),
    );
  }
}

class _WdlBarPainter extends CustomPainter {
  const _WdlBarPainter({
    required this.wins,
    required this.draws,
    required this.losses,
    required this.winColor,
    required this.drawColor,
    required this.lossColor,
    required this.trackColor,
  });

  final int wins;
  final int draws;
  final int losses;
  final Color winColor;
  final Color drawColor;
  final Color lossColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final trackRect = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas.save();
    canvas.clipRRect(trackRect);
    canvas.drawRect(Offset.zero & size, Paint()..color = trackColor);

    final total = wins + draws + losses;
    if (total > 0) {
      const gap = 1.5;
      final segments = <(int, Color)>[
        if (wins > 0) (wins, winColor),
        if (draws > 0) (draws, drawColor),
        if (losses > 0) (losses, lossColor),
      ];
      final usableW = (size.width - gap * (segments.length - 1)).clamp(
        0.0,
        size.width,
      );
      var x = 0.0;
      for (var i = 0; i < segments.length; i++) {
        final (count, color) = segments[i];
        final w = (i == segments.length - 1)
            ? (size.width - x).clamp(0.0, size.width)
            : usableW * (count / total);
        canvas.drawRect(
          Rect.fromLTWH(x, 0, w, size.height),
          Paint()..color = color,
        );
        x += w + gap;
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WdlBarPainter old) =>
      old.wins != wins ||
      old.draws != draws ||
      old.losses != losses ||
      old.winColor != winColor ||
      old.trackColor != trackColor;
}

/// Compact 7-day rolling activity indicator dots.
class WeeklyActivityStrip extends StatelessWidget {
  const WeeklyActivityStrip({super.key, required this.heatmapCounts});
  final Map<String, int> heatmapCounts;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final now = DateTime.now();
    const dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (i) {
        final dt = now.subtract(Duration(days: 6 - i));
        final key =
            '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
        final count = heatmapCounts[key] ?? 0;
        final isToday = i == 6;
        final active = count > 0;
        return Column(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? (count >= 3
                          ? dna.primary
                          : dna.primary.withValues(alpha: 0.25))
                    : dna.surfaceMuted,
                borderRadius: BorderRadius.circular(7),
                border: isToday
                    ? Border.all(color: dna.accent, width: 1.5)
                    : null,
              ),
              child: active
                  ? Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: count >= 3 ? dna.onPrimary : dna.primary,
                    )
                  : null,
            ),
            const SizedBox(height: 3),
            Text(
              dayLetters[dt.weekday - 1],
              style: context.textStyles.bodySmall?.copyWith(
                fontSize: 10,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                color: isToday ? dna.ink : dna.inkMuted,
              ),
            ),
          ],
        );
      }),
    );
  }
}
