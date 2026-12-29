import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/theme/app_colors.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/imports/data/source_sync.dart';

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.inset = 0});
  final Widget child;
  final double inset;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(padding: EdgeInsets.all(inset), child: child),
    );
  }
}

class Glyph extends StatelessWidget {
  const Glyph(this.icon, {super.key, this.color});
  final IconData icon;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = color ?? colors.primary;
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, size: 22, color: tint),
    );
  }
}

class MenuRow extends StatelessWidget {
  const MenuRow(
    this.icon,
    this.title,
    this.subtitle,
    this.action, {
    super.key,
    this.tail,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? action;
  final Widget? tail;
  @override
  Widget build(BuildContext context) => ListTile(
    enabled: action != null,
    minVerticalPadding: 14,
    leading: Glyph(icon),
    onTap: action,
    title: Text(title, style: Theme.of(context).textTheme.titleMedium),
    subtitle: Text(subtitle),
    trailing: tail ?? const Icon(Icons.chevron_right_rounded),
  );
}

class BlockTitle extends StatelessWidget {
  const BlockTitle(this.title, {super.key, this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (action != null) TextButton(onPressed: onTap, child: Text(action!)),
      ],
    ),
  );
}

/// A single recurring visual motif, painted behind the main financial total.
class SummaryPanel extends StatelessWidget {
  const SummaryPanel({
    super.key,
    required this.label,
    required this.amount,
    this.bottom,
    this.action,
  });
  final String label, amount;
  final Widget? bottom, action;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.emerald, Color(0xFF073D38), Color(0xFF0C6051)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: CustomPaint(
        painter: const _FlowLines(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFD2F5E8),
                          fontSize: 15,
                        ),
                      ),
                    ),
                    ?action,
                  ],
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 37,
                      height: 1.18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (bottom != null) ...[const SizedBox(height: 19), bottom!],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _FlowLines extends CustomPainter {
  const _FlowLines();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0x2269EFC1);
    for (var i = 0; i < 15; i++) {
      final d = i * 6.0;
      final w = size.width;
      canvas.drawPath(
        Path()
          ..moveTo(w * .34 + d, -8)
          ..cubicTo(w * .75 + d, -14, w * .56 + d, 122, w + 16, 72 + d * .85),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_FlowLines oldDelegate) => false;
}

IconData categoryIcon(String? id, bool credit) => switch (id) {
  'expense-food' => Icons.restaurant_rounded,
  'expense-transport' => Icons.directions_car_outlined,
  'expense-shopping' => Icons.shopping_bag_outlined,
  'expense-groceries' => Icons.local_grocery_store_outlined,
  'expense-health' => Icons.health_and_safety_outlined,
  'expense-bills' => Icons.receipt_long_outlined,
  'expense-housing' => Icons.home_outlined,
  'income-salary' => Icons.work_outline,
  'transfer' => Icons.swap_horiz_rounded,
  'income-refund' => Icons.replay_rounded,
  'income-interest' => Icons.percent_rounded,
  _ => credit ? Icons.south_west_rounded : Icons.north_east_rounded,
};

class LedgerRow extends StatelessWidget {
  const LedgerRow(this.item, {super.key, this.showSource = false});
  final LedgerTransaction item;
  final bool showSource;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final color = item.needsReview || item.isExcluded
        ? c.onSurfaceVariant
        : item.transferGroupId != null
        ? c.primary
        : item.direction.isCredit
        ? c.secondary
        : c.error;
    final symbol = categoryIcon(item.categoryId, item.direction.isCredit);
    final extra = item.needsReview
        ? 'Needs review'
        : item.status != 'posted'
        ? item.status
        : item.isExcluded
        ? 'Excluded'
        : item.transferGroupId != null
        ? 'Transfer'
        : item.categoryName ?? 'Uncategorized';
    return InkWell(
      onTap: () => context.push('/transactions/view/${item.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        child: Row(
          children: [
            Glyph(
              item.transferGroupId == null ? symbol : Icons.swap_horiz_rounded,
              color:
                  item.transferGroupId == null &&
                      item.categoryColorValue != null
                  ? Color(item.categoryColorValue!)
                  : color,
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$extra · ${DateFormat.MMMd().format(item.occurredAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: c.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              flex: 4,
              fit: FlexFit.tight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      MoneyFormatter.format(
                        item.signedAmountPaise,
                        showSign: true,
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: color,
                        decoration: item.isExcluded
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    showSource
                        ? '${item.accountName} · ${sourceLabel(item.source)}'
                        : item.accountName,
                    maxLines: 2,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: c.onSurfaceVariant,
                    ),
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
