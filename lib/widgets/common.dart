import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/theme.dart';

/// Mobile-first frame: every portal in the web app is capped at 480px and
/// centred, so the same layout reads correctly on a desktop browser.
class Shell extends StatelessWidget {
  final Widget child;
  final Color background;
  final Widget? bottomNav;

  const Shell({super.key, required this.child, this.background = AppColors.background, this.bottomNav});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: context.i18n.dir,
      child: Scaffold(
        backgroundColor: background,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kShellMaxWidth),
            child: child,
          ),
        ),
        // `heightFactor: 1` makes the Align hug the bar's own height — a
        // Center here would expand to fill the whole Scaffold.
        bottomNavigationBar: bottomNav == null
            ? null
            : Align(
                alignment: Alignment.bottomCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: kShellMaxWidth),
                  child: bottomNav,
                ),
              ),
      ),
    );
  }
}

/// `SwiftCard` — the rounded, softly lifted surface used everywhere.
class SwiftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Border? border;
  final VoidCallback? onTap;
  final double radius;
  final List<BoxShadow> shadow;

  const SwiftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.border,
    this.onTap,
    this.radius = kRadius,
    this.shadow = kShadowSoft,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.card,
        borderRadius: BorderRadius.circular(radius),
        border: border ?? Border.all(color: AppColors.border),
        boxShadow: shadow,
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// `SwiftButton` — filled / tonal / ghost, with an optional gradient face.
enum SwiftButtonVariant { filled, tonal, ghost, danger }

class SwiftButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final SwiftButtonVariant variant;
  final Gradient? gradient;
  final bool loading;
  final bool expand;

  const SwiftButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.variant = SwiftButtonVariant.filled,
    this.gradient,
    this.loading = false,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;

    final (bg, fg) = switch (variant) {
      SwiftButtonVariant.filled => (AppColors.primary, Colors.white),
      SwiftButtonVariant.tonal => (AppColors.brand50, AppColors.primary),
      SwiftButtonVariant.ghost => (Colors.transparent, AppColors.slate600),
      SwiftButtonVariant.danger => (AppColors.destructive, Colors.white),
    };

    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (icon != null) ...[
          Icon(icon, size: 18, color: fg),
        ],
        if ((icon != null || loading) && label.isNotEmpty) const SizedBox(width: 8),
        if (label.isNotEmpty)
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );

    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: Material(
        color: gradient == null ? bg : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: gradient == null
              ? null
              : BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(16)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: disabled ? null : onPressed,
            child: Container(
              width: expand ? double.infinity : null,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
              alignment: Alignment.center,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// A pill used for statuses, priorities and filters.
class SwiftBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool solid;

  const SwiftBadge({
    super.key,
    required this.label,
    this.color = AppColors.primary,
    this.icon,
    this.solid = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: solid ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: solid ? Colors.white : color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: solid ? Colors.white : color,
            ),
          ),
        ],
      ),
    );
  }
}

/// `SwiftInput` — a labelled field with the app's rounded outline.
class SwiftInput extends StatelessWidget {
  final String? label;
  final String? hint;
  final IconData? icon;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final bool obscure;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool required;
  final String? Function(String?)? validator;
  final bool enabled;

  const SwiftInput({
    super.key,
    this.label,
    this.hint,
    this.icon,
    this.controller,
    this.onChanged,
    this.obscure = false,
    this.keyboardType,
    this.maxLines = 1,
    this.required = false,
    this.validator,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Row(
            children: [
              Text(
                label!,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate600,
                  letterSpacing: 0.3,
                ),
              ),
              if (required)
                const Text(' *', style: TextStyle(color: AppColors.destructive, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 6),
        ],
        TextFormField(
          controller: controller,
          onChanged: onChanged,
          obscureText: obscure,
          keyboardType: keyboardType,
          maxLines: obscure ? 1 : maxLines,
          enabled: enabled,
          validator: validator ??
              (required
                  ? (v) => (v == null || v.trim().isEmpty) ? context.i18n.pick(ar: 'مطلوب', en: 'Required', ur: 'ضروری') : null
                  : null),
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: icon == null ? null : Icon(icon, size: 18, color: AppColors.slate400),
          ),
        ),
      ],
    );
  }
}

/// `EmptyState` — the illustration-free placeholder used across all portals.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.brand50,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: AppColors.primary, size: 24),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.mutedForeground),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// Section heading with an optional trailing count, as used by the admin views.
class SectionTitle extends StatelessWidget {
  final IconData icon;
  final String text;
  final int? count;
  final Widget? trailing;

  const SectionTitle({super.key, required this.icon, required this.text, this.count, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          if (count != null) ...[
            const SizedBox(width: 8),
            SwiftBadge(label: '$count'),
          ],
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// A label/value row, the workhorse of every details sheet.
class DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final Color? valueColor;
  final bool strong;

  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.valueColor,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: AppColors.slate400),
            const SizedBox(width: 6),
          ],
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.mutedForeground)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                color: valueColor ?? AppColors.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Toast helper mirroring `sonner`'s success / error / info tones.
void showToast(BuildContext context, String message, {bool error = false, bool success = false}) {
  final color = error
      ? AppColors.destructive
      : success
          ? AppColors.success
          : AppColors.slate900;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(12),
        duration: const Duration(seconds: 3),
      ),
    );
}

/// The language cycle button (en → ar → ur) present in every header.
class LangButton extends StatelessWidget {
  final Color? color;
  final Color? background;
  const LangButton({super.key, this.color, this.background});

  @override
  Widget build(BuildContext context) {
    final i18n = context.i18n;
    return Material(
      color: background ?? AppColors.muted,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: i18n.cycle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            i18n.lang.nextLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color ?? AppColors.slate700,
            ),
          ),
        ),
      ),
    );
  }
}
