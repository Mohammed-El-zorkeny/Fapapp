import 'package:flutter/material.dart';
import '../utils/auth_theme.dart';

/// Shared building blocks of the new FAP Auto Parts look (customer screens).
/// Colors come from [BrandColors]; all text inherits the app font (Cairo).

enum BrandTone { crimson, ok, warn, blue, grey, gold }

class _ToneColors {
  final Color bg;
  final Color fg;
  const _ToneColors(this.bg, this.fg);
}

_ToneColors _tone(BrandTone t) {
  switch (t) {
    case BrandTone.ok:
      return const _ToneColors(Color(0xFFE7F2EB), Color(0xFF2F7D52));
    case BrandTone.warn:
      return const _ToneColors(Color(0xFFFBF1DE), Color(0xFF9A6408));
    case BrandTone.blue:
      return const _ToneColors(Color(0xFFEAF0F8), Color(0xFF35507A));
    case BrandTone.grey:
      return const _ToneColors(Color(0xFFF1ECEB), Color(0xFF6E6366));
    case BrandTone.gold:
      return const _ToneColors(Color(0xFFF5EEDF), Color(0xFFB08A4A));
    case BrandTone.crimson:
      return _ToneColors(BrandColors.crimson08, BrandColors.crimson);
  }
}

/// White rounded square with a soft tinted shadow (back button, actions, icons).
class BrandTile extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double size;
  final int? badge;

  const BrandTile({super.key, required this.child, this.onTap, this.size = 44, this.badge});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(size * 0.32),
              boxShadow: BrandColors.softShadow,
            ),
            child: child,
          ),
          if (badge != null && badge! > 0)
            Positioned(
              top: -6,
              left: -6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: BrandColors.crimson,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BrandColors.background, width: 2),
                ),
                child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Icon on a soft square (list leading icons).
class BrandIconBox extends StatelessWidget {
  final IconData icon;
  final BrandTone tone;
  final double size;
  final bool raised;

  const BrandIconBox(this.icon, {super.key, this.tone = BrandTone.crimson, this.size = 44, this.raised = false});

  @override
  Widget build(BuildContext context) {
    final c = _tone(tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: raised ? Colors.white : c.bg,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: raised ? BrandColors.softShadow : null,
      ),
      child: Icon(icon, color: c.fg, size: size * 0.5),
    );
  }
}

/// Screen header: back tile, title (+ optional subtitle) and trailing actions.
class BrandHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;

  const BrandHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          if (showBack) ...[
            BrandTile(
              onTap: onBack ?? () => Navigator.maybePop(context),
              child: const Icon(Icons.arrow_forward_ios_rounded, size: 18, color: BrandColors.ink),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BrandColors.ink, height: 1.3)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
              ],
            ),
          ),
          for (final a in actions) ...[const SizedBox(width: 8), a],
        ],
      ),
    );
  }
}

/// White rounded card.
class BrandCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool highlight;
  final Color? accent; // colored start border (unread items)

  const BrandCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.highlight = false,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFFFFBFB) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: highlight ? Border.all(color: BrandColors.crimson.withOpacity(0.25), width: 1.5) : null,
        boxShadow: [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: child,
    );
    final Widget body = accent == null
        ? card
        : ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: accent!, width: 4))),
              child: card,
            ),
          );
    if (onTap == null) return body;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: body);
  }
}

/// Small rounded status pill.
class BrandChip extends StatelessWidget {
  final String text;
  final BrandTone tone;
  final IconData? icon;

  const BrandChip(this.text, {super.key, this.tone = BrandTone.crimson, this.icon});

  @override
  Widget build(BuildContext context) {
    final c = _tone(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: c.fg), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.fg)),
        ],
      ),
    );
  }
}

/// Soft colored message box.
class BrandNote extends StatelessWidget {
  final String text;
  final BrandTone tone;
  final IconData icon;

  const BrandNote(this.text, {super.key, this.tone = BrandTone.crimson, this.icon = Icons.info_outline_rounded});

  @override
  Widget build(BuildContext context) {
    final c = _tone(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: c.fg),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 12, color: c.fg, height: 1.7, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

/// Crimson gradient summary card (totals, balance, status).
class BrandHero extends StatelessWidget {
  final Widget child;
  const BrandHero({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: BrandColors.header,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.15), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -90,
            bottom: -110,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.05), width: 28),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Small translucent box inside a [BrandHero] (two figures side by side).
class BrandHeroStat extends StatelessWidget {
  final String label;
  final String value;
  const BrandHeroStat(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.72))),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
        ],
      ),
    );
  }
}

/// Pill tabs (scrollable). [counts] are optional numbers shown next to labels.
class BrandTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;
  final List<int?>? counts;

  const BrandTabs({super.key, required this.labels, required this.index, required this.onTap, this.counts});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final bool on = i == index;
          final int? count = counts != null && i < counts!.length ? counts![i] : null;
          return GestureDetector(
            onTap: () => onTap(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: on ? BrandColors.crimson : Colors.white,
                borderRadius: BorderRadius.circular(99),
                boxShadow: on ? null : [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
              ),
              child: Text(
                count != null ? '${labels[i]}  $count' : labels[i],
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: on ? Colors.white : BrandColors.ink60),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Primary (crimson) or secondary (soft) button.
class BrandButton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool secondary;
  final bool small;
  final bool loading;

  const BrandButton(
    this.text, {
    super.key,
    this.icon,
    this.onTap,
    this.secondary = false,
    this.small = false,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color fg = secondary ? BrandColors.crimson : Colors.white;
    final bool disabled = onTap == null || loading;
    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null && !loading ? 0.5 : 1,
        child: Container(
          height: small ? 40 : 52,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: secondary ? BrandColors.crimson.withOpacity(0.05) : BrandColors.crimson,
            borderRadius: BorderRadius.circular(small ? 12 : 16),
            boxShadow: secondary
                ? null
                : [BoxShadow(color: BrandColors.crimson.withOpacity(0.28), blurRadius: small ? 14 : 22, offset: Offset(0, small ? 6 : 10))],
          ),
          child: loading
              ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[Icon(icon, size: small ? 16 : 20, color: fg), const SizedBox(width: 6)],
                    Flexible(
                      child: Text(text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: small ? 12.5 : 14.5, fontWeight: FontWeight.w800, color: fg)),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Crimson − qty + stepper.
class BrandStepper extends StatelessWidget {
  final int value;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onValueTap;

  const BrandStepper({super.key, required this.value, this.onIncrement, this.onDecrement, this.onValueTap});

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, VoidCallback? onTap) => GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(width: 34, height: 36, child: Icon(icon, size: 18, color: Colors.white)),
        );
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: BrandColors.crimson,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: BrandColors.crimson.withOpacity(0.22), blurRadius: 12, offset: const Offset(0, 5))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.add_rounded, onIncrement),
          GestureDetector(
            onTap: onValueTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 24),
              child: Text('$value',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
            ),
          ),
          btn(Icons.remove_rounded, onDecrement),
        ],
      ),
    );
  }
}

/// White search field.
class BrandSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;

  const BrandSearchField({super.key, required this.controller, required this.hint, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: BrandColors.ink40, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: const TextStyle(fontSize: 14, color: BrandColors.ink),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(fontSize: 13, color: BrandColors.ink40),
                border: InputBorder.none,
                isCollapsed: true,
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, v, _) => v.text.isEmpty
                ? const SizedBox.shrink()
                : GestureDetector(
                    onTap: () {
                      controller.clear();
                      onChanged?.call('');
                    },
                    child: Icon(Icons.close_rounded, size: 18, color: BrandColors.ink40),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Empty / error state.
class BrandEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionText;
  final VoidCallback? onAction;

  const BrandEmpty({super.key, required this.icon, required this.title, this.subtitle, this.actionText, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandIconBox(icon, size: 72, raised: true),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BrandColors.ink)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: BrandColors.ink60)),
            ],
            if (actionText != null && onAction != null) ...[
              const SizedBox(height: 20),
              SizedBox(width: 220, child: BrandButton(actionText!, onTap: onAction)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Section title row with an optional trailing widget.
class BrandSection extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const BrandSection(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink))),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// White bottom panel holding the screen's main action.
class BrandBottomPanel extends StatelessWidget {
  final Widget child;
  const BrandBottomPanel({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.10), blurRadius: 30, offset: const Offset(0, -10))],
      ),
      child: child,
    );
  }
}

/// Shimmer-less loading placeholder card.
class BrandLoadingList extends StatelessWidget {
  final int count;
  final double height;
  const BrandLoadingList({super.key, this.count = 4, this.height = 92});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        height: height,
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.7), borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}

/// "1,234.5" style number (no trailing .0).
String brandMoney(num v) {
  final bool whole = v == v.roundToDouble();
  final String s = whole ? v.round().toString() : v.toStringAsFixed(2);
  final parts = s.split('.');
  final String intPart = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
}
