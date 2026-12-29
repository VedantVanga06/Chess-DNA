import 'package:material_ui/material_ui.dart';

import '../theme/chess_dna_theme.dart';

/// Editorial section heading with optional trailing action link.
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
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.textStyles.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: context.textStyles.bodySmall),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(48, 36),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(actionLabel!, style: TextStyle(color: dna.primary)),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 18, color: dna.primary),
              ],
            ),
          ),
      ],
    );
  }
}

/// Restrained editorial surface container with crisp hairline border.
class DnaSurface extends StatelessWidget {
  const DnaSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.onTap,
    this.borderRadius = 16,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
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
        side: BorderSide(color: borderColor ?? dna.border),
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

/// Compact eyebrow / category label without loud badges.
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
        letterSpacing: 1.1,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// Restrained status/confidence tag pill.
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.5, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textStyles.labelSmall?.copyWith(
                color: fg,
                letterSpacing: 0.1,
                fontWeight: FontWeight.w600,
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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: dna.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 26, color: dna.primary),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.textStyles.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.textStyles.bodyMedium,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ),
          ],
          if (secondaryLabel != null && onSecondary != null) ...[
            const SizedBox(height: 8),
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
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: 30, color: dna.loss),
          const SizedBox(height: 10),
          Text(
            title,
            style: context.textStyles.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: context.textStyles.bodyMedium,
            textAlign: TextAlign.center,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Subtle loading placeholder matching editorial card geometry.
class DnaLoadingBlock extends StatelessWidget {
  const DnaLoadingBlock({super.key, this.label = 'Loading…'});
  final String label;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: dna.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(label, style: context.textStyles.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Inline metric cell designed for 2-up or 3-up strips without loud card chrome.
class MetricValue extends StatelessWidget {
  const MetricValue({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.valueColor,
  });

  final String label;
  final String value;
  final String? caption;
  final Color? valueColor;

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
          style: context.textStyles.headlineSmall?.copyWith(
            fontFamily: ChessDnaTheme.bodyFont,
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

/// Horizontal split bar for win/draw/loss proportions.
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
    final total = wins + draws + losses;
    if (total == 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: dna.surfaceMuted,
          borderRadius: BorderRadius.circular(height),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            if (wins > 0)
              Expanded(
                flex: wins,
                child: ColoredBox(color: dna.win),
              ),
            if (draws > 0)
              Expanded(
                flex: draws,
                child: ColoredBox(color: dna.draw.withValues(alpha: 0.55)),
              ),
            if (losses > 0)
              Expanded(
                flex: losses,
                child: ColoredBox(color: dna.loss),
              ),
          ],
        ),
      ),
    );
  }
}
