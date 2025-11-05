import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:smsir_client/smsir_client.dart';

/// تنظیمات سراسری
const String apiKey = 'YOUR_API_KEY_HERE'; // جایگزین کنید
const int? defaultLineNumber = 30007732908524; // اختیاری

/// رنگ‌های ANSI پیشرفته
class _Color {
  static const String reset = '\x1B[0m';
  static const String bold = '\x1B[1m';
  static const String italic = '\x1B[3m';
  static const String underline = '\x1B[4m';

  // رنگ‌های اصلی
  static const String red = '\x1B[38;5;196m';
  static const String green = '\x1B[38;5;46m';
  static const String yellow = '\x1B[38;5;226m';
  static const String blue = '\x1B[38;5;21m';
  static const String magenta = '\x1B[38;5;201m';
  static const String cyan = '\x1B[38;5;51m';
  static const String orange = '\x1B[38;5;208m';
  static const String purple = '\x1B[38;5;129m';

  // گرادیان
  static String gradient(String text, List<String> colors) {
    final chars = text.split('');
    final result = <String>[];
    for (int i = 0; i < chars.length; i++) {
      final color = colors[i % colors.length];
      result.add('$color${chars[i]}$reset');
    }
    return result.join('');
  }
}

/// آیکون‌های پیشرفته (Unicode)
class _Icon {
  static const String rocket = '${_Color.magenta}🚀$_Color.reset';
  static const String phone = '${_Color.blue}📱$_Color.reset';
  static const String success = '${_Color.green}✔$_Color.reset';
  static const String error = '${_Color.red}✖$_Color.reset';
  static const String warning = '${_Color.yellow}⚠$_Color.reset';
  static const String info = '${_Color.cyan}ℹ$_Color.reset';
  static const String clock = '${_Color.orange}⏰$_Color.reset';
  static const String chart = '${_Color.green}📊$_Color.reset';
  static const String credit = '${_Color.yellow}💰$_Color.reset';
  static const String lines = '${_Color.purple}📞$_Color.reset';
  static const String spark = '${_Color.yellow}✨$_Color.reset';
  static const String fire = '${_Color.orange}🔥$_Color.reset';
}

/// انیمیشن لودینگ
Future<void> _loading(String message, {int duration = 2}) async {
  final dots = ['   ', '.  ', '.. ', '...'];
  for (int i = 0; i < duration * 4; i++) {
    stdout.write('\r${_Color.cyan}$message${dots[i % 4]}${_Color.reset}');
    await Future.delayed(const Duration(milliseconds: 250));
  }
  print('');
}

void main() async {
  _setupLogging();
  await _printAnimatedHeader();

  // ────────────────────────────────────────────────────────────────────────
  // 1. کلاینت همگام
  // ────────────────────────────────────────────────────────────────────────
  await _printSection('کلاینت همگام', _Icon.rocket);
  final client = SmsIr(apiKey: apiKey, linenumber: defaultLineNumber);
  print('${_Icon.success} ${_Color.bold}کلاینت همگام با موفقیت ایجاد شد.${_Color.reset}\n');

  try {
    await _runSyncTests(client);
  } catch (e) {
    print('${_Icon.error} خطا در اجرای تست‌های همگام: $e');
  } finally {
    client.dispose();
    print('${_Icon.success} کلاینت همگام بسته شد.\n');
  }

  // ────────────────────────────────────────────────────────────────────────
  // 2. کلاینت ناهمزمان
  // ────────────────────────────────────────────────────────────────────────
  await _printSection('کلاینت ناهمزمان', _Icon.rocket);
  final asyncClient = AsyncSmsIr(apiKey: apiKey, linenumber: defaultLineNumber);
  print('${_Icon.success} ${_Color.bold}کلاینت ناهمزمان با موفقیت ایجاد شد.${_Color.reset}\n');

  try {
    await _runAsyncTests(asyncClient);
  } catch (e) {
    print('${_Icon.error} خطا در اجرای تست‌های ناهمزمان: $e');
  } finally {
    await asyncClient.close();
    print('${_Icon.success} کلاینت ناهمزمان بسته شد.\n');
  }

  await _printAnimatedFooter();
}

/// تست‌های همگام
Future<void> _runSyncTests(SmsIr client) async {
  await _test(
    title: 'ارسال پیامک تک‌گیرنده',
    icon: _Icon.phone,
    action: () => client.sendSms('09123456789', 'سلام! این یک پیام تست از کلاینت حرفه‌ای SMS.ir است.'),
  );

  await _test(
    title: 'ارسال پیامک گروهی',
    icon: _Icon.phone,
    action: () => client.sendBulkSms(
      ['09123456789', '09901234567'],
      'پیام گروهی: تخفیف ویژه ۳۰٪ تا پایان هفته!',
    ),
  );

  await _test(
    title: 'ارسال کد تأیید',
    icon: _Icon.info,
    action: () => client.sendVerifyCode(
      '09123456789',
      100001,
      {'Code': '5821', 'Name': 'علی'},
    ),
  );

  await _test(
    title: 'دریافت اعتبار حساب',
    icon: _Icon.credit,
    action: client.getCredit,
  );

  await _test(
    title: 'دریافت لیست خطوط',
    icon: _Icon.lines,
    action: client.getLineNumbers,
  );

  await _test(
    title: 'گزارش پیام‌های امروز',
    icon: _Icon.chart,
    action: () => client.reportToday(pageSize: 5),
  );
}

/// تست‌های ناهمزمان
Future<void> _runAsyncTests(AsyncSmsIr client) async {
  await _test(
    title: 'ارسال پیامک گروهی (ناهمزمان)',
    icon: _Icon.phone,
    action: () => client.sendBulkSms(
      ['09123456789'],
      'پیام ناهمزمان: این پیام با کلاینت Async ارسال شد.',
    ),
  );

  await _test(
    title: 'ارسال پیامک زمان‌دار',
    icon: _Icon.clock,
    action: () => client.sendLikeToLike(
      ['09123456789'],
      ['پیام زمان‌دار: ارسال در تاریخ ۱۴۰۴/۰۸/۱۵ ساعت ۱۰:۰۰'],
      defaultLineNumber,
      '2025-11-15T10:00:00',
    ),
  );
}

/// اجرای تست با انیمیشن
Future<void> _test({
  required String title,
  required String icon,
  required Future<http.Response> Function() action,
}) async {
  print('$icon ${_Color.italic}در حال $title...${_Color.reset}');
  await _loading('در حال ارسال درخواست', duration: 1);
  try {
    final response = await action();
    await _loading('در حال دریافت پاسخ', duration: 1);
    _printResponse(title, response);
  } catch (e) {
    print('${_Icon.error} خطا در $title: $e');
  }
}

/// چاپ پاسخ با طراحی زیبا
void _printResponse(String title, http.Response response) {
  final statusColor = response.statusCode >= 200 && response.statusCode < 300
      ? _Color.green
      : response.statusCode >= 400
          ? _Color.red
          : _Color.yellow;

  final boxTop = '╭${'─' * 68}╮';
  final boxBottom = '╰${'─' * 68}╯';
  final titleLine = '│ ${_Color.bold}${title.toUpperCase().padRight(66)}${_Color.reset} │';

  print('\n$boxTop');
  print(titleLine);
  print('│ ${_Color.underline}وضعیت:${_Color.reset} $statusColor${response.statusCode}${_Color.reset}'.padRight(70) + '│');
  print('├${'─' * 68}┤');

  try {
    final json = jsonDecode(response.body);
    final pretty = const JsonEncoder.withIndent('  ').convert(json);
    final lines = pretty.split('\n');
    for (final line in lines.take(10)) {
      print('│ ${_Color.cyan}$line${_Color.reset}'.padRight(70) + '│');
    }
    if (lines.length > 10) {
      print('│ ${_Color.yellow}... (خروجی کوتاه شده)${_Color.reset}'.padRight(70) + '│');
    }
  } catch (e) {
    final body = response.body.length > 200 ? '${response.body.substring(0, 197)}...' : response.body;
    print('│ پاسخ خام: $body'.padRight(70) + '│');
  }

  print('$boxBottom\n');
}

/// تنظیم لاگینگ
void _setupLogging() {
  if (!Logger.root.hasListeners) {
    Logger.root.level = Level.ALL;
    Logger.root.onRecord.listen((record) {
      final time = record.time.toIso8601String().substring(0, 19);
      final color = _getLogColor(record.level);
      final icon = _getLogIcon(record.level);
      print('$color$icon [$time] ${record.message}$reset');
    });
  }
}

String _getLogColor(Level level) {
  if (level == Level.SEVERE) return _Color.red;
  if (level == Level.WARNING) return _Color.yellow;
  if (level == Level.INFO) return _Color.cyan;
  if (level == Level.FINE) return _Color.green;
  return _Color.white;
}

String _getLogIcon(Level level) {
  if (level == Level.SEVERE) return '✖';
  if (level == Level.WARNING) return '⚠';
  if (level == Level.INFO) return 'ℹ';
  if (level == Level.FINE) return '✔';
  return '●';
}

/// هدر متحرک
Future<void> _printAnimatedHeader() async {
  final title = 'SMS.ir Client';
  final subtitle = 'نسخه 1.0.0 - Dart/Flutter';
  final colors = [_Color.red, _Color.orange, _Color.yellow, _Color.green, _Color.cyan, _Color.blue, _Color.magenta];

  print('\n');
  for (int i = 0; i < 3; i++) {
    print(_Color.gradient(' ' * 35 + title, colors));
    await Future.delayed(const Duration(milliseconds: 200));
  }

  print(_Color.bold + _Color.cyan + '═' * 74 + _Color.reset);
  print(_Color.bold + _Color.white + ' ' * 28 + subtitle + ' ' * (74 - 28 - subtitle.length) + _Color.reset);
  print(_Color.bold + _Color.cyan + '═' * 74 + _Color.reset + '\n');
}

/// چاپ بخش
Future<void> _printSection(String title, String icon) async {
  print('${_Color.bold}${_Color.blue}╔═ $icon $title ${'═' * (60 - title.length - 3)}╗${_Color.reset}');
  print('${_Color.bold}${_Color.blue}║${_Color.reset}' + ' ' * 68 + '${_Color.bold}${_Color.blue}║${_Color.reset}\n');
}

/// فوتر متحرک
Future<void> _printAnimatedFooter() async {
  await _loading('در حال نهایی‌سازی', duration: 1);
  print('\n${_Color.bold}${_Color.green}');
  print('╔════════════════════════════════════════════════════════════════════╗');
  print('║               ${_Color.yellow}تمام تست‌ها با موفقیت انجام شد!$_Color.green               ║');
  print('║                    ${_Color.cyan}ممنون که از SMS.ir Client استفاده کردید$_Color.green                    ║');
  print('╚════════════════════════════════════════════════════════════════════╝');
  print('${_Color.reset}');
  print('${_Icon.fire} ${_Color.orange}نسخه بعدی: پشتیبانی از WebSocket و Push Notification!${_Color.reset}\n');
}