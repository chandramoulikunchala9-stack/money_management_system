class RawSms {
  const RawSms({
    required this.id,
    required this.sender,
    required this.body,
    required this.receivedAt,
    this.source = 'sms',
  });

  factory RawSms.fromMap(Map<Object?, Object?> map) => RawSms(
    id: map['id']?.toString() ?? '',
    sender: map['sender']?.toString() ?? '',
    body: map['body']?.toString() ?? '',
    receivedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['receivedAtMillis'] as num?)?.toInt() ?? 0,
    ),
  );

  final String source;
  final String id;
  final String sender;
  final String body;
  final DateTime receivedAt;
}
