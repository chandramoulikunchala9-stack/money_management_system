class SmsImportSummary {
  const SmsImportSummary({
    this.scanned = 0,
    this.imported = 0,
    this.duplicates = 0,
    this.ignored = 0,
    this.needsReview = 0,
  });

  final int scanned;
  final int imported;
  final int duplicates;
  final int ignored;
  final int needsReview;

  SmsImportSummary combine(SmsImportSummary other) => SmsImportSummary(
    scanned: scanned + other.scanned,
    imported: imported + other.imported,
    duplicates: duplicates + other.duplicates,
    ignored: ignored + other.ignored,
    needsReview: needsReview + other.needsReview,
  );

  SmsImportSummary add(SmsImportOutcome outcome) => SmsImportSummary(
    scanned: scanned + 1,
    imported: imported + (outcome.imported ? 1 : 0),
    duplicates: duplicates + (outcome.duplicate ? 1 : 0),
    ignored: ignored + (outcome.ignored ? 1 : 0),
    needsReview: needsReview + (outcome.needsReview ? 1 : 0),
  );
}

class SmsImportOutcome {
  const SmsImportOutcome({
    this.imported = false,
    this.duplicate = false,
    this.ignored = false,
    this.needsReview = false,
  });

  final bool imported;
  final bool duplicate;
  final bool ignored;
  final bool needsReview;
}
