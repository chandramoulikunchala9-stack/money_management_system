enum TransactionDirection { expense, income, transferOut, transferIn, refund }

extension TransactionDirectionValue on TransactionDirection {
  String get value => switch (this) {
    TransactionDirection.expense => 'expense',
    TransactionDirection.income => 'income',
    TransactionDirection.transferOut => 'transfer_out',
    TransactionDirection.transferIn => 'transfer_in',
    TransactionDirection.refund => 'refund',
  };

  String get label => switch (this) {
    TransactionDirection.expense => 'Expense',
    TransactionDirection.income => 'Income',
    TransactionDirection.transferOut => 'Transfer out',
    TransactionDirection.transferIn => 'Transfer in',
    TransactionDirection.refund => 'Refund',
  };

  bool get isCredit => switch (this) {
    TransactionDirection.income ||
    TransactionDirection.transferIn ||
    TransactionDirection.refund => true,
    _ => false,
  };

  static TransactionDirection fromValue(String value) => switch (value) {
    'income' => TransactionDirection.income,
    'transfer_out' => TransactionDirection.transferOut,
    'transfer_in' => TransactionDirection.transferIn,
    'refund' => TransactionDirection.refund,
    _ => TransactionDirection.expense,
  };
}

class LedgerTransaction {
  const LedgerTransaction({
    required this.id,
    required this.accountId,
    required this.accountName,
    required this.amountPaise,
    required this.direction,
    required this.status,
    required this.source,
    required this.description,
    required this.occurredAt,
    required this.isExcluded,
    required this.needsReview,
    this.categoryId,
    this.categoryName,
    this.categoryColorValue,
    this.merchantId,
    this.merchantName,
    this.note,
    this.externalReference,
    this.reviewReason,
    this.possibleDuplicateId,
    this.transferAccountId,
    this.transferGroupId,
  });

  final String id;
  final String accountId;
  final String accountName;
  final String? categoryId;
  final String? categoryName;
  final int? categoryColorValue;
  final String? merchantId;
  final String? merchantName;
  final String? reviewReason;
  final String? possibleDuplicateId;
  final String? transferAccountId;
  final String? transferGroupId;
  final int amountPaise;
  final TransactionDirection direction;
  final String status;
  final String source;
  final String description;
  final String? note;
  final String? externalReference;
  final bool isExcluded;
  final bool needsReview;
  final DateTime occurredAt;

  int get signedAmountPaise => direction.isCredit ? amountPaise : -amountPaise;
}

class TransactionDraft {
  const TransactionDraft({
    required this.accountId,
    required this.amountPaise,
    required this.direction,
    required this.description,
    required this.occurredAt,
    this.categoryId,
    this.note,
    this.status = 'posted',
    this.isExcluded = false,
  });

  final String accountId;
  final String? categoryId;
  final int amountPaise;
  final TransactionDirection direction;
  final String description;
  final String? note;
  final String status;
  final bool isExcluded;
  final DateTime occurredAt;
}

class TransactionFilter {
  const TransactionFilter({
    this.search = '',
    this.direction,
    this.accountId,
    this.categoryId,
    this.start,
    this.end,
    this.needsReview,
  });

  final String search;
  final TransactionDirection? direction;
  final String? accountId;
  final String? categoryId;
  final DateTime? start;
  final DateTime? end;
  final bool? needsReview;

  TransactionFilter copyWith({
    String? search,
    TransactionDirection? direction,
    bool clearDirection = false,
    String? accountId,
    bool clearAccount = false,
    String? categoryId,
    bool clearCategory = false,
    DateTime? start,
    DateTime? end,
    bool clearDates = false,
    bool? needsReview,
    bool clearReview = false,
  }) => TransactionFilter(
    search: search ?? this.search,
    direction: clearDirection ? null : direction ?? this.direction,
    accountId: clearAccount ? null : accountId ?? this.accountId,
    categoryId: clearCategory ? null : categoryId ?? this.categoryId,
    start: clearDates ? null : start ?? this.start,
    end: clearDates ? null : end ?? this.end,
    needsReview: clearReview ? null : needsReview ?? this.needsReview,
  );
}
