import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';

class SmsPlatformService {
  static const _methods = MethodChannel('com.moneymatters/sms');
  static const _events = EventChannel('com.moneymatters/sms_events');

  Future<bool> isSupported() async {
    if (!Platform.isAndroid) return false;
    return await _methods.invokeMethod<bool>('isSupported') ?? false;
  }

  Future<List<RawSms>> scanInbox({DateTime? since, int limit = 1000}) async {
    return page(since: since, limit: limit);
  }

  Future<List<RawSms>> page({
    DateTime? since,
    required int limit,
    RawSms? after,
  }) async {
    if (!Platform.isAndroid) return const [];
    final result = await _methods.invokeListMethod<Object?>('scanInbox', {
      'sinceMillis': since?.millisecondsSinceEpoch,
      'limit': limit,
      'afterDate': after?.receivedAt.millisecondsSinceEpoch,
      'afterId': after?.id,
    });
    return _decode(result);
  }

  Stream<RawSms> get liveMessages {
    if (!Platform.isAndroid) return const Stream.empty();
    return _events.receiveBroadcastStream().map((event) {
      return RawSms.fromMap(Map<Object?, Object?>.from(event as Map));
    });
  }

  List<RawSms> _decode(List<Object?>? values) => [
    for (final value in values ?? const [])
      if (value is Map) RawSms.fromMap(Map<Object?, Object?>.from(value)),
  ];
}
