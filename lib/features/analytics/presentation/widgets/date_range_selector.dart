import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/features/analytics/domain/entities/date_range_selection.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';

class DateRangeSelector extends ConsumerWidget {
  const DateRangeSelector({super.key});

  Future<void> _pickCustomRange(BuildContext context, WidgetRef ref) async {
    final current = ref.read(dateRangeProvider);
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(
        start: current.start,
        end: current.endInclusive,
      ),
    );
    if (result != null) {
      ref.read(dateRangeProvider.notifier).setCustom(result.start, result.end);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(dateRangeProvider);
    return Row(
      children: [
        Expanded(
          child: SegmentedButton<DateRangePreset>(
            segments: const [
              ButtonSegment(value: DateRangePreset.week, label: Text('Week')),
              ButtonSegment(value: DateRangePreset.month, label: Text('Month')),
              ButtonSegment(value: DateRangePreset.year, label: Text('Year')),
            ],
            selected: {
              range.preset == DateRangePreset.custom
                  ? DateRangePreset.month
                  : range.preset,
            },
            showSelectedIcon: false,
            onSelectionChanged: (selection) =>
                ref.read(dateRangeProvider.notifier).setPreset(selection.first),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: range.preset == DateRangePreset.custom
              ? '${DateFormat.MMMd().format(range.start)} – '
                    '${DateFormat.MMMd().format(range.endInclusive)}'
              : 'Choose custom dates',
          onPressed: () => _pickCustomRange(context, ref),
          icon: Icon(
            range.preset == DateRangePreset.custom
                ? Icons.event_available_outlined
                : Icons.date_range_outlined,
          ),
        ),
      ],
    );
  }
}
