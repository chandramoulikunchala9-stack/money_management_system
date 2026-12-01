import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/features/analytics/data/repositories/drift_analytics_repository.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:money_matters/features/analytics/domain/entities/date_range_selection.dart';
import 'package:money_matters/features/analytics/domain/repositories/analytics_repository.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

class DateRangeController extends Notifier<DateRangeSelection> {
  @override
  DateRangeSelection build() =>
      DateRangeSelection.forPreset(DateRangePreset.month);

  void setPreset(DateRangePreset preset) {
    state = DateRangeSelection.forPreset(preset);
  }

  void setCustom(DateTime start, DateTime endInclusive) {
    state = DateRangeSelection.custom(start, endInclusive);
  }
}

final dateRangeProvider =
    NotifierProvider<DateRangeController, DateRangeSelection>(
      DateRangeController.new,
    );

final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => DriftAnalyticsRepository(ref.watch(databaseProvider)),
);

final analyticsSummaryProvider = StreamProvider<AnalyticsSummary>((ref) {
  final range = ref.watch(dateRangeProvider);
  return ref
      .watch(analyticsRepositoryProvider)
      .watchSummary(start: range.start, endExclusive: range.endExclusive);
});

final previousMonthSummaryProvider =
    StreamProvider.autoDispose<AnalyticsSummary>((ref) {
      final now = DateTime.now();
      return ref
          .watch(analyticsRepositoryProvider)
          .watchSummary(
            start: DateTime(now.year, now.month - 1),
            endExclusive: DateTime(now.year, now.month),
          );
    });
