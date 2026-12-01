enum AccountType { bank, cash, wallet, creditCard }

extension AccountTypeValue on AccountType {
  String get value => switch (this) {
    AccountType.bank => 'bank',
    AccountType.cash => 'cash',
    AccountType.wallet => 'wallet',
    AccountType.creditCard => 'credit_card',
  };

  String get label => switch (this) {
    AccountType.bank => 'Bank account',
    AccountType.cash => 'Cash',
    AccountType.wallet => 'Wallet',
    AccountType.creditCard => 'Credit card',
  };

  static AccountType fromValue(String value) => switch (value) {
    'cash' => AccountType.cash,
    'wallet' => AccountType.wallet,
    'credit_card' => AccountType.creditCard,
    _ => AccountType.bank,
  };
}

class LedgerAccount {
  const LedgerAccount({
    required this.id,
    required this.name,
    required this.type,
    required this.openingBalancePaise,
    required this.balancePaise,
    required this.currencyCode,
    required this.isArchived,
    this.institution,
    this.maskedNumber,
    this.creditLimitPaise,
    this.statementDay,
    this.paymentDueDay,
  });

  final String id;
  final String name;
  final AccountType type;
  final String? institution;
  final String? maskedNumber;
  final String currencyCode;
  final int openingBalancePaise;
  final int balancePaise;
  final int? creditLimitPaise;
  final int? statementDay;
  final int? paymentDueDay;
  final bool isArchived;
}

class AccountDraft {
  const AccountDraft({
    required this.name,
    required this.type,
    this.institution,
    this.maskedNumber,
    this.openingBalancePaise = 0,
    this.creditLimitPaise,
    this.statementDay,
    this.paymentDueDay,
  });

  final String name;
  final AccountType type;
  final String? institution;
  final String? maskedNumber;
  final int openingBalancePaise;
  final int? creditLimitPaise;
  final int? statementDay;
  final int? paymentDueDay;
}
