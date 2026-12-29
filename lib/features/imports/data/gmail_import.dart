import 'dart:convert';
import 'dart:typed_data';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';

/// Authorization is obtained from Android for a single sync. No tokens, mail
/// addresses, attachments or copies of the mailbox are saved in the ledger.
class GmailImport {
  GmailImport(this.client);
  final http.Client client;

  static const _terms =
      '{debited credited spent deposited withdrawn "transaction alert" "payment received" "payment successful" refund reversed} -in:sent -in:drafts -category:promotions -subject:OTP';
  Future<Map<String, dynamic>> _get(
    String token,
    String path,
    Map<String, String> params,
  ) async {
    final request =
        http.Request(
            'GET',
            Uri.https(
              'gmail.googleapis.com',
              '/gmail/v1/users/me/messages$path',
              params,
            ),
          )
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $token';
    final response = await client
        .send(request)
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      await response.stream.listen(null).cancel();
      throw FormatException(switch (response.statusCode) {
        401 || 403 => 'Gmail access was denied. Check Google authorization and the Gmail API.',
        429 => 'Gmail is busy. Try again later.',
        _ => 'Gmail sync stopped. Try again when connected.',
      });
    }
    final bytes = BytesBuilder(copy: false);
    await for (final part in response.stream.timeout(
      const Duration(seconds: 25),
    )) {
      if (bytes.length + part.length > 8 * 1024 * 1024) {
        throw const FormatException(
          'An email exceeded the size limit. Import its text directly.',
        );
      }
      bytes.add(part);
    }
    return jsonDecode(utf8.decode(bytes.takeBytes())) as Map<String, dynamic>;
  }

  Stream<RawSms> alerts(
    String token,
    DateTime since, {
    bool Function()? active,
  }) async* {
    String? next;
    final pages = <String>{};
    do {
      if (active?.call() == false) return;
      final page = await _get(token, '', {
        'q': 'after:${since.millisecondsSinceEpoch ~/ 1000} $_terms',
        'maxResults': '100',
        'fields': 'messages(id),nextPageToken',
        'pageToken': ?next,
      });
      final ids = [
        for (final m in page['messages'] as List? ?? []) m['id'] as String,
      ];
      for (var offset = 0; offset < ids.length; offset += 4) {
        if (active?.call() == false) return;
        final messages = await Future.wait(
          ids
              .skip(offset)
              .take(4)
              .map(
                (id) => _get(token, '/$id', {
                  'format': 'full',
                  'fields':
                      'id,internalDate,payload(mimeType,headers,body,parts)',
                }),
              ),
        );
        for (final message in messages) {
          if (active?.call() == false) return;
          final alert = decode(message);
          if (alert != null) yield alert;
        }
      }
      next = page['nextPageToken'] as String?;
      if (next != null && !pages.add(next)) {
        throw const FormatException(
          'Gmail returned an incomplete page. Try again.',
        );
      }
    } while (next != null);
  }

  static RawSms? decode(Map<String, dynamic> message) {
    final payload = message['payload'];
    final ms = int.tryParse(message['internalDate'].toString());
    if (payload is! Map || ms == null) return null;
    String header(String name) {
      for (final row in payload['headers'] as List? ?? []) {
        if (row['name'].toString().toLowerCase() == name) {
          return row['value'].toString();
        }
      }
      return '';
    }

    String? plain, formatted;
    void visit(Map part, int depth) {
      if (depth > 12 || (part['filename'] ?? '').toString().isNotEmpty) return;
      final type = part['mimeType'];
      final data = part['body']?['data'];
      if (data is String &&
          data.length < 1500000 &&
          (type == 'text/plain' || type == 'text/html')) {
        try {
          final content = utf8
              .decode(
                base64Url.decode(base64Url.normalize(data)),
                allowMalformed: true,
              )
              .trim();
          if (content.isEmpty) return;
          if (type == 'text/plain') {
            plain ??= content;
          } else if (formatted == null) {
            final body = html.parse(content).body;
            body
                ?.querySelectorAll('script,style,head')
                .forEach((node) => node.remove());
            body
                ?.querySelectorAll('br,td,p,div,tr')
                .forEach((node) => node.append(dom.Text(' ')));
            formatted = body?.text;
          }
        } on FormatException {
          return;
        }
      }
      for (final sub in part['parts'] as List? ?? []) {
        if (sub is Map) visit(sub, depth + 1);
      }
    }

    visit(payload, 0);
    final text = (plain ?? formatted ?? '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final subject = header('subject');
    if (RegExp(
      r'\b(OTP|PIN|verification code|one.time password)\b',
      caseSensitive: false,
    ).hasMatch(subject)) {
      return null;
    }
    final content = text.isEmpty ? subject : text;
    if (content.isEmpty) return null;
    final sender = header('from');
    return RawSms(
      id: message['id'].toString(),
      sender: sender,
      source: 'gmail',
      body: content.length > 12000 ? content.substring(0, 12000) : content,
      receivedAt: DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }
}
