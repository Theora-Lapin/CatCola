import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:catcola/theme/app_theme.dart';

import 'train.dart';

/// 一次余票查询的结果。
class TrainQueryResult {
  const TrainQueryResult({required this.trains, required this.stationMap});

  final List<Train> trains;
  final Map<String, String> stationMap;
}

/// 12306 余票查询接口。
///
/// 直接请求查询地址往往会被 12306 拒绝，因此先访问一次查询页拿到会话
/// Cookie（JSESSIONID、BIGipServerotn 等），再带上 Cookie 请求查询接口。
class TrainApi {
  TrainApi._();

  static String get _host => AppTheme.instance.apiHost;
  static const String _userAgent =
      'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  /// 查询指定日期、出发站与到达站之间的余票信息。
  ///
  /// [fromCode] / [toCode] 为车站电报码（如北京南 VNP、北京 BJP）。
  static Future<TrainQueryResult> query({
    required String fromCode,
    required String toCode,
    required DateTime date,
  }) async {
    try {
      return await _run(fromCode: fromCode, toCode: toCode, date: date)
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw TrainApiException('查询超时，请检查网络后重试');
    }
  }

  static Future<TrainQueryResult> _run({
    required String fromCode,
    required String toCode,
    required DateTime date,
  }) async {
    final Uri initUri = Uri.parse('https://$_host/otn/leftTicket/init');
    final String dateText = _formatDate(date);
    final Uri queryUri = Uri.parse(
      'https://$_host/otn/leftTicket/queryG'
      '?leftTicketDTO.train_date=$dateText'
      '&leftTicketDTO.from_station=$fromCode'
      '&leftTicketDTO.to_station=$toCode'
      '&purpose_codes=ADULT',
    );

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    final Map<String, String> cookies = <String, String>{};

    try {
      // 1) 预热：读取会话 Cookie
      final HttpClientRequest initRequest = await client.getUrl(initUri);
      _applyHeaders(initRequest, acceptHtml: true);
      final HttpClientResponse initResponse = await initRequest.close();
      _collectCookies(initResponse, cookies);
      try {
        await initResponse.drain<void>();
      } catch (_) {
        // 正文读取失败不影响已拿到的 Cookie，继续查询。
      }

      // 2) 正式查询
      final HttpClientRequest queryRequest = await client.getUrl(queryUri);
      _applyHeaders(queryRequest, acceptHtml: false);
      if (cookies.isNotEmpty) {
        queryRequest.headers.set('Cookie', _cookieHeader(cookies));
      }
      final HttpClientResponse queryResponse = await queryRequest.close();
      final String body = await queryResponse.transform(utf8.decoder).join();

      if (queryResponse.statusCode != HttpStatus.ok) {
        throw TrainApiException('查询失败（HTTP ${queryResponse.statusCode}）');
      }
      if (!body.trimLeft().startsWith('{')) {
        throw TrainApiException('12306 接口返回异常（可能被风控拦截），请稍后重试');
      }

      final dynamic decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw TrainApiException('返回数据格式异常');
      }

      final dynamic data = decoded['data'];
      if (data is! Map<String, dynamic>) {
        final dynamic messages = decoded['messages'];
        throw TrainApiException(
          '暂时无法查询，请稍后重试'
          '${messages == null ? '' : '（$messages）'}',
        );
      }

      final Map<String, String> stationMap = <String, String>{};
      final dynamic rawMap = data['map'];
      if (rawMap is Map) {
        rawMap.forEach((dynamic key, dynamic value) {
          stationMap[key.toString()] = value.toString();
        });
      }

      final List<Train> trains = <Train>[];
      final dynamic rawResult = data['result'];
      if (rawResult is List) {
        for (final dynamic row in rawResult) {
          final List<String> cells = row.toString().split('|');
          if (cells.length < 14) {
            continue;
          }
          final Train train = Train.fromRow(cells, stationMap);
          if (train.trainCode.isNotEmpty) {
            trains.add(train);
          }
        }
      }

      return TrainQueryResult(trains: trains, stationMap: stationMap);
    } on TrainApiException {
      rethrow;
    } on SocketException catch (error) {
      throw TrainApiException('网络连接失败：${error.message}');
    } on HttpException catch (error) {
      throw TrainApiException('网络请求失败：${error.message}');
    } on FormatException {
      throw TrainApiException('返回数据解析失败');
    } finally {
      client.close(force: true);
    }
  }

  static void _applyHeaders(
    HttpClientRequest request, {
    required bool acceptHtml,
  }) {
    request.headers.set('User-Agent', _userAgent);
    request.headers.set('Referer', 'https://$_host/otn/leftTicket/init');
    request.headers.set(
      'Accept',
      acceptHtml
          ? 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8'
          : 'application/json, text/javascript, */*; q=0.01',
    );
    request.headers.set('Accept-Language', 'zh-CN,zh;q=0.9');
    request.headers.set('X-Requested-With', 'XMLHttpRequest');
    request.headers.set('Connection', 'keep-alive');
  }

  static void _collectCookies(
    HttpClientResponse response,
    Map<String, String> cookies,
  ) {
    response.headers.forEach((String name, List<String> values) {
      if (name.toLowerCase() != 'set-cookie') {
        return;
      }
      for (final String raw in values) {
        final String pair = raw.split(';').first.trim();
        final int equalIndex = pair.indexOf('=');
        if (equalIndex > 0) {
          cookies[pair.substring(0, equalIndex)] =
              pair.substring(equalIndex + 1);
        }
      }
    });
  }

  static String _cookieHeader(Map<String, String> cookies) {
    return cookies.entries
        .map((MapEntry<String, String> e) => '${e.key}=${e.value}')
        .join('; ');
  }

  /// 查询某车次各席别票价，返回 席别编码 -> 价格 文本。
  static Future<Map<String, String>> queryTicketPrice(Train train) async {
    final Uri uri = Uri.parse(
      'https://$_host/otn/leftTicket/queryTicketPrice'
      '?train_no=${train.trainNo}'
      '&from_station_no=${train.fromStationNo}'
      '&to_station_no=${train.toStationNo}'
      '&seat_types=${train.seatTypes}'
      '&train_date=${_dashDate(train.startDate)}',
    );
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set('User-Agent', _userAgent);
      request.headers.set('Referer', 'https://$_host/otn/leftTicket/init');
      request.headers.set(
        'Accept',
        'application/json, text/javascript, */*; q=0.01',
      );
      request.headers.set('X-Requested-With', 'XMLHttpRequest');
      final HttpClientResponse response = await request.close();
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200 ||
          !text.trimLeft().startsWith('{')) {
        return const <String, String>{};
      }
      final dynamic decoded = jsonDecode(text);
      final dynamic data = decoded is Map ? decoded['data'] : null;
      if (data is! Map) {
        return const <String, String>{};
      }
      final Map<String, String> prices = <String, String>{};
      data.forEach((dynamic key, dynamic value) {
        if (value is String && value.trim().isNotEmpty) {
          prices[key.toString()] = _formatPrice(value.trim());
        }
      });
      return prices;
    } catch (_) {
      return const <String, String>{};
    } finally {
      client.close(force: true);
    }
  }

  /// 统一价格格式：确保带 ¥ 符号且保留一位小数。
  ///
  /// 12306 对部分席别（软卧/硬卧/硬座等）返回的是「角」（整数），
  /// 例如 3725 实际为 372.5 元，需要除以 10；带 ¥ 或小数点的按元处理。
  static String _formatPrice(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) {
      return value;
    }
    final bool marked = value.contains('¥') || value.contains('￥');
    final bool decimal = value.contains('.');
    final String numeric =
        value.replaceAll('¥', '').replaceAll('￥', '').trim();
    final double? amount = double.tryParse(numeric);
    if (amount == null) {
      return raw;
    }
    final double yuan = (!marked && !decimal) ? amount / 10 : amount;
    return '¥${yuan.toStringAsFixed(1)}';
  }

  static String _dashDate(String yyyymmdd) {
    if (yyyymmdd.length == 8) {
      return '${yyyymmdd.substring(0, 4)}-'
          '${yyyymmdd.substring(4, 6)}-'
          '${yyyymmdd.substring(6, 8)}';
    }
    return yyyymmdd;
  }

  static String _formatDate(DateTime date) {
    final String year = date.year.toString().padLeft(4, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

/// 根据席别名称从票价映射中取价格。
String? seatPrice(Map<String, String> prices, String seatLabel) {
  const Map<String, String> codeMap = <String, String>{
    '商务座': '9',
    '特等座': 'P',
    '一等座': 'M',
    '二等座': 'O',
    '高级软卧': '6',
    '软卧': '4',
    '硬卧': '3',
    '软座': '2',
    '硬座': '1',
    '无座': 'WZ',
  };
  final String? code = codeMap[seatLabel];
  if (code == null) {
    return null;
  }
  // 12306 对部分席别同时返回 A 前缀（已格式化）与原始编码（角）两种键。
  return prices['A$code'] ?? prices[code];
}

/// 查询过程中的业务异常。
class TrainApiException implements Exception {
  TrainApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
