import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

/// تنظیمات سراسری
const String _endpoint = 'https://api.sms.ir';

/// هدرهای پیش‌فرض
const Map<String, String> _defaultHeaders = {
  'ACCEPT': 'application/json',
};

/// فعال‌سازی لاگینگ سراسری (یک‌بار)
void _setupLogging() {
  if (!Logger.root.hasListeners) {
    Logger.root.level = Level.INFO;
    Logger.root.onRecord.listen((record) {
      final time = record.time.toIso8601String().substring(0, 19);
      print('[$time] [${record.level.name}] ${record.message}');
    });
  }
}

/// کلاس پایه برای درخواست‌کننده‌ها
abstract class _BaseRequester {
  final String endpoint = _endpoint;
  late final Logger logger;
  final Map<String, String> _headers;
  late final http.Client _client;

  _BaseRequester(Map<String, String> headers)
      : _headers = {..._defaultHeaders, ...headers} {
    logger = Logger(runtimeType.toString());
    _client = http.Client();
  }

  /// ایجاد پاسخ جعلی در صورت خطای شبکه
  http.Response _fakeResponse(String url, int statusCode, {String method = 'GET'}) {
    final body = jsonEncode({
      'status': statusCode,
      'message': 'Network error or timeout',
    });
    return http.Response(
      body,
      statusCode,
      request: http.Request(method, Uri.parse(url)),
    );
  }

  /// متد مشترک برای درخواست‌ها
  Future<http.Response> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? params,
  }) async {
    final queryParameters = params
        ?.map((k, v) => MapEntry(k, v?.toString() ?? ''))
        .cast<String, String>();

    final uri = Uri.parse('$endpoint$path').replace(queryParameters: queryParameters);
    final headers = <String, String>{..._headers};
    String? encodedBody;

    if (body != null) {
      headers['Content-Type'] = 'application/json';
      encodedBody = jsonEncode(body);
    }

    try {
      logger.info('$method → $uri');
      switch (method) {
        case 'POST':
          return await _client.post(uri, headers: headers, body: encodedBody);
        case 'GET':
          return await _client.get(uri, headers: headers);
        case 'DELETE':
          return await _client.delete(uri, headers: headers);
        default:
          return _fakeResponse(uri.toString(), 400, method: method);
      }
    } on SocketException {
      logger.severe('$method failed (Network): $uri');
      return _fakeResponse(uri.toString(), 503, method: method);
    } catch (e) {
      logger.severe('$method failed: $e');
      return _fakeResponse(uri.toString(), 500, method: method);
    }
  }

  /// بستن کلاینت
  void close() {
    try {
      _client.close();
      logger.fine('$runtimeType closed');
    } catch (e) {
      logger.warning('Failed to close $runtimeType: $e');
    }
  }
}

/// درخواست‌کننده مشترک (همگام و ناهمزمان)
class _Requester extends _BaseRequester {
  _Requester(super.headers);

  Future<http.Response> post(String path, Map<String, dynamic> json) =>
      _request('POST', path, body: json);

  Future<http.Response> get(String path, [Map<String, dynamic>? params]) =>
      _request('GET', path, params: params);

  Future<http.Response> delete(String path) => _request('DELETE', path);
}

/// کلاینت همگام برای API اس‌ام‌اس‌دات‌آی‌آر
class SmsIr {
  final int? _linenumber;
  final _Requester _requester;

  /// سازنده
  /// 
  /// [apiKey] کلید API
  /// [linenumber] شماره خط پیش‌فرض (اختیاری)
  SmsIr({required String apiKey, int? linenumber})
      : _linenumber = linenumber,
        _requester = _Requester({'X-API-KEY': apiKey});

  /// آزادسازی منابع
  void dispose() {
    try {
      _requester.close();
    } catch (e) {
      // جلوگیری از خطا در dispose
    }
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // ارسال پیامک
  // ─────────────────────────────────────────────────────────────────────────────

  Future<http.Response> sendSms(String mobile, String message, [int? linenumber]) =>
      sendBulkSms([mobile], message, linenumber);

  Future<http.Response> sendBulkSms(List<String> mobiles, String message, [int? linenumber]) async {
    final data = {
      'lineNumber': linenumber ?? _linenumber,
      'MessageText': message,
      'Mobiles': mobiles,
    };
    return await _requester.post('/v1/send/bulk/', data);
  }

  Future<http.Response> sendLikeToLike(
    List<String> mobiles,
    List<String> messages, [
    int? linenumber,
    String? sendDateTime,
  ]) async {
    final data = {
      'lineNumber': linenumber ?? _linenumber,
      'MessageTexts': messages,
      'Mobiles': mobiles,
      if (sendDateTime != null) 'SendDateTime': sendDateTime,
    };
    return await _requester.post('/v1/send/liketolike/', data);
  }

  Future<http.Response> deleteScheduled(int packId) =>
      _requester.delete('/v1/send/scheduled/$packId/');

  Future<http.Response> sendVerifyCode(
    String mobile,
    int templateId,
    Map<String, String> parameters,
  ) async {
    final data = {
      'Mobile': mobile,
      'TemplateId': templateId,
      'Parameters': parameters.entries
          .map((e) => {'name': e.key, 'value': e.value})
          .toList(),
    };
    return await _requester.post('/v1/send/verify/', data);
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // گزارش‌گیری
  // ─────────────────────────────────────────────────────────────────────────────

  Future<http.Response> reportMessage(int messageId) => _requester.get('/v1/send/$messageId/');
  Future<http.Response> reportPack(int packId) => _requester.get('/v1/send/pack/$packId/');

  Future<http.Response> reportToday({int pageSize = 10, int pageNumber = 1}) =>
      _requester.get('/v1/send/live/', {'pageSize': pageSize, 'pageNumber': pageNumber});

  Future<http.Response> reportArchived({
    int? fromDate,
    int? toDate,
    int pageSize = 10,
    int pageNumber = 1,
  }) =>
      _requester.get('/v1/send/archive/', {
        if (fromDate != null) 'fromDate': fromDate,
        if (toDate != null) 'toDate': toDate,
        'pageSize': pageSize,
        'pageNumber': pageNumber,
      });

  Future<http.Response> reportLatestReceived(int count) =>
      _requester.get('/v1/receive/latest/', {'count': count});

  Future<http.Response> reportTodayReceived({int pageSize = 10, int pageNumber = 1}) =>
      _requester.get('/v1/receive/live/', {'pageSize': pageSize, 'pageNumber': pageNumber});

  Future<http.Response> reportArchivedReceived({
    int? fromDate,
    int? toDate,
    int pageSize = 10,
    int pageNumber = 1,
  }) =>
      _requester.get('/v1/receive/archive/', {
        if (fromDate != null) 'fromDate': fromDate,
        if (toDate != null) 'toDate': toDate,
        'pageSize': pageSize,
        'pageNumber': pageNumber,
      });

  Future<http.Response> getCredit() => _requester.get('/v1/credit/');
  Future<http.Response> getLineNumbers() => _requester.get('/v1/line/');
}

/// کلاینت ناهمزمان برای API اس‌ام‌اس‌دات‌آی‌آر
class AsyncSmsIr {
  final int? _linenumber;
  final _Requester _requester;

  AsyncSmsIr({required String apiKey, int? linenumber})
      : _linenumber = linenumber,
        _requester = _Requester({'X-API-KEY': apiKey});

  Future<void> close() async {
    try {
      _requester.close();
    } catch (e) {
      // جلوگیری از خطا در close
    }
  }

  Future<http.Response> sendSms(String mobile, String message, [int? linenumber]) =>
      sendBulkSms([mobile], message, linenumber);

  Future<http.Response> sendBulkSms(List<String> mobiles, String message, [int? linenumber]) async {
    final data = {
      'lineNumber': linenumber ?? _linenumber,
      'MessageText': message,
      'Mobiles': mobiles,
    };
    return await _requester.post('/v1/send/bulk/', data);
  }

  Future<http.Response> sendLikeToLike(
    List<String> mobiles,
    List<String> messages, [
    int? linenumber,
    String? sendDateTime,
  ]) async {
    final data = {
      'lineNumber': linenumber ?? _linenumber,
      'MessageTexts': messages,
      'Mobiles': mobiles,
      if (sendDateTime != null) 'SendDateTime': sendDateTime,
    };
    return await _requester.post('/v1/send/liketolike/', data);
  }

  Future<http.Response> deleteScheduled(int packId) => _requester.delete('/v1/send/scheduled/$packId/');

  Future<http.Response> sendVerifyCode(
    String mobile,
    int templateId,
    Map<String, String> parameters,
  ) async {
    final data = {
      'Mobile': mobile,
      'TemplateId': templateId,
      'Parameters': parameters.entries
          .map((e) => {'name': e.key, 'value': e.value})
          .toList(),
    };
    return await _requester.post('/v1/send/verify/', data);
  }

  Future<http.Response> reportMessage(int messageId) => _requester.get('/v1/send/$messageId/');
  Future<http.Response> reportPack(int packId) => _requester.get('/v1/send/pack/$packId/');
  Future<http.Response> reportToday({int pageSize = 10, int pageNumber = 1}) =>
      _requester.get('/v1/send/live/', {'pageSize': pageSize, 'pageNumber': pageNumber});

  Future<http.Response> reportArchived({
    int? fromDate,
    int? toDate,
    int pageSize = 10,
    int pageNumber = 1,
  }) =>
      _requester.get('/v1/send/archive/', {
        if (fromDate != null) 'fromDate': fromDate,
        if (toDate != null) 'toDate': toDate,
        'pageSize': pageSize,
        'pageNumber': pageNumber,
      });

  Future<http.Response> reportLatestReceived(int count) =>
      _requester.get('/v1/receive/latest/', {'count': count});

  Future<http.Response> reportTodayReceived({int pageSize = 10, int pageNumber = 1}) =>
      _requester.get('/v1/receive/live/', {'pageSize': pageSize, 'pageNumber': pageNumber});

  Future<http.Response> reportArchivedReceived({
    int? fromDate,
    int? toDate,
    int pageSize = 10,
    int pageNumber = 1,
  }) =>
      _requester.get('/v1/receive/archive/', {
        if (fromDate != null) 'fromDate': fromDate,
        if (toDate != null) 'toDate': toDate,
        'pageSize': pageSize,
        'pageNumber': pageNumber,
      });

  Future<http.Response> getCredit() => _requester.get('/v1/credit/');
  Future<http.Response> getLineNumbers() => _requester.get('/v1/line/');
}

/// مثال استفاده (برای تست)
void main() async {
  _setupLogging();

  print('=== تست همگام ===');
  final client = SmsIr(apiKey: 'your_api_key_here');
  final resp = await client.sendSms('09123456789', 'تست پیامک همگام');
  print('Status: ${resp.statusCode}');
  try {
    final json = jsonDecode(resp.body);
    print('Response: $json');
  } catch (e) {
    print('JSON Error: $e');
  }
  client.dispose();

  print('\n=== تست ناهمزمان ===');
  final asyncClient = AsyncSmsIr(apiKey: 'your_api_key_here');
  final respAsync = await asyncClient.sendSms('09123456789', 'تست ناهمزمان');
  print('Async Status: ${respAsync.statusCode}');
  try {
    final json = jsonDecode(respAsync.body);
    print('Async Response: $json');
  } catch (e) {
    print('Async JSON Error: $e');
  }
  await asyncClient.close();
}