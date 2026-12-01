enum DateRangePreset { week, month, year, custom }

class DateRangeSelection {
  const DateRangeSelection({
    required this.preset,
    required this.start,
    required this.endExclusive,
  });

  factory DateRangeSelection.forPreset(
    DateRangePreset preset, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    return switch (preset) {
      DateRangePreset.week => DateRangeSelection(
        preset: preset,
        start: today.subtract(Duration(days: today.weekday - 1)),
        endExclusive: today
            .subtract(Duration(days: today.weekday - 1))
            .add(const Duration(days: 7)),
      ),
      DateRangePreset.year => DateRangeSelection(
        preset: preset,
        start: DateTime(today.year),
        endExclusive: DateTime(today.year + 1),
      ),
      DateRangePreset.month || DateRangePreset.custom => DateRangeSelection(
        preset: DateRangePreset.month,
        start: DateTime(today.year, today.month),
        endExclusive: DateTime(today.year, today.month + 1),
      ),
    };
  }

  factory DateRangeSelection.custom(DateTime start, DateTime endInclusive) =>
      DateRangeSelection(
        preset: DateRangePreset.custom,
        start: DateTime(start.year, start.month, start.day),
        endExclusive: DateTime(
          endInclusive.year,
          endInclusive.month,
          endInclusive.day,
        ).add(const Duration(days: 1)),
      );

  final DateRangePreset preset;
  final DateTime start;
  final DateTime endExclusive;

  DateTime get endInclusive => endExclusive.subtract(const Duration(days: 1));
}
