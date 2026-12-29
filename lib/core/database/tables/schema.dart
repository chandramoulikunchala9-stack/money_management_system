import 'package:drift/drift.dart';

class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get type => text().withDefault(const Constant('bank'))();
  TextColumn get institution => text().nullable()();
  TextColumn get maskedNumber => text().nullable()();
  TextColumn get currencyCode => text().withDefault(const Constant('INR'))();
  IntColumn get openingBalancePaise =>
      integer().withDefault(const Constant(0))();
  IntColumn get creditLimitPaise => integer().nullable()();
  IntColumn get statementDay => integer().nullable()();
  IntColumn get paymentDueDay => integer().nullable()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get kind => text()();
  TextColumn get iconName => text()();
  IntColumn get colorValue => integer()();
  TextColumn get parentId => text().nullable().references(Categories, #id)();
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Merchants extends Table {
  TextColumn get id => text()();
  TextColumn get canonicalName => text().unique()();
  TextColumn get displayName => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MerchantRules extends Table {
  TextColumn get id => text()();
  TextColumn get pattern => text()();
  TextColumn get matchType => text().withDefault(const Constant('contains'))();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get merchantId => text().nullable().references(Merchants, #id)();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SmsRecords extends Table {
  TextColumn get id => text()();
  // Ledger evidence from SMS, mail, notifications and statements.
  TextColumn get source => text().withDefault(const Constant('sms'))();
  TextColumn get fingerprint => text().unique()();
  TextColumn get sender => text()();
  TextColumn get messageBody => text().nullable()();
  DateTimeColumn get receivedAt => dateTime()();
  DateTimeColumn get processedAt => dateTime().nullable()();
  TextColumn get parseStatus => text().withDefault(const Constant('pending'))();
  TextColumn get parsedTransactionId => text().nullable()();
  TextColumn get failureReason => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Transactions extends Table {
  TextColumn get id => text()();
  @ReferenceName('accountTransactions')
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get merchantId => text().nullable().references(Merchants, #id)();
  TextColumn get smsRecordId => text().nullable().references(SmsRecords, #id)();
  @ReferenceName('transferAccountTransactions')
  TextColumn get transferAccountId =>
      text().nullable().references(Accounts, #id)();
  TextColumn get transferGroupId => text().nullable()();
  TextColumn get originalTransactionId =>
      text().nullable().references(Transactions, #id)();
  IntColumn get amountPaise => integer()();
  TextColumn get direction => text()();
  TextColumn get status => text().withDefault(const Constant('posted'))();
  TextColumn get source => text().withDefault(const Constant('manual'))();
  TextColumn get description => text().withLength(min: 1, max: 240)();
  TextColumn get note => text().nullable()();
  TextColumn get externalReference => text().nullable()();
  TextColumn get dedupeKey => text().nullable().unique()();
  BoolColumn get isExcluded => boolean().withDefault(const Constant(false))();
  BoolColumn get needsReview => boolean().withDefault(const Constant(false))();
  TextColumn get reviewReason => text().nullable()();
  TextColumn get possibleDuplicateId => text().nullable()();
  BoolColumn get reviewBeforeTransfer =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text().references(Categories, #id)();
  IntColumn get limitPaise => integer()();
  TextColumn get period => text().withDefault(const Constant('monthly'))();
  DateTimeColumn get startsOn => dateTime()();
  BoolColumn get rollover => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class RecurringTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get merchantId => text().nullable().references(Merchants, #id)();
  TextColumn get name => text()();
  IntColumn get expectedAmountPaise => integer()();
  TextColumn get direction => text()();
  TextColumn get frequency => text()();
  DateTimeColumn get nextExpectedAt => dateTime().nullable()();
  DateTimeColumn get lastSeenAt => dateTime().nullable()();
  RealColumn get confidence => real().withDefault(const Constant(1.0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SavingsGoals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get targetPaise => integer()();
  IntColumn get savedPaise => integer().withDefault(const Constant(0))();
  TextColumn get accountId => text().nullable().references(Accounts, #id)();
  DateTimeColumn get targetDate => dateTime().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  IntColumn get colorValue => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TransactionTags extends Table {
  TextColumn get transactionId => text().references(Transactions, #id)();
  TextColumn get tagId => text().references(Tags, #id)();

  @override
  Set<Column<Object>> get primaryKey => {transactionId, tagId};
}

class AiSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get provider => text().withDefault(const Constant('none'))();
  TextColumn get model => text().nullable()();
  TextColumn get baseUrl => text().nullable()();
  BoolColumn get cloudEnabled => boolean().withDefault(const Constant(false))();
  BoolColumn get onDeviceEnabled =>
      boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class SyncState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();
  DateTimeColumn get checkpointAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
