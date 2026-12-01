import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';

abstract interface class AnalyticsRepository {
  Stream<AnalyticsSummary> watchSummary({
    required DateTime start,
    required DateTime endExclusive,
  });
}
