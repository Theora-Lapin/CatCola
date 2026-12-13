import 'dart:convert';
import 'dart:io';

import 'package:catcola/theme/app_theme.dart';

import 'train.dart';

/// 12306 购票接口：提交订单请求 + 校验乘车人 + 排队 + 确认占座。
///
/// 全流程共用同一个 [_Session]，会把 12306 在响应里下发的 Cookie 继续带到
/// 后续请求，避免因会话不一致导致订单页取不到令牌。
class PurchaseApi {
  PurchaseApi._();

  static const String _ua =
      'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  static String get _host => AppTheme.instance.apiHost;

  /// 完整下单流程。
  static Future<void> submitOrder({
    required String cookie,
    required Train train,
    required String seatLabel,
  }) async {
    final _Session session = _Session(cookie);

    // 余票结果里的 secretStr 具有时效性，提交前重新拉一次，避免“系统忙”。
    final Train fresh = await _refreshTrain(session, train);

    await _submitOrderRequest(session, fresh);

    try {
      final String html = await _fetchInitDcHtml(session);
    final _InitDcData initDc = _parseInitDc(html);

    final String? seatCode = initDc.seatTypes[seatLabel];
    if (seatCode == null) {
      throw PurchaseException('该席别不可购买，请重新选择');
    }

    final List<Passenger> passengers =
        await _fetchPassengers(session, initDc.repeatSubmitToken);
    if (passengers.isEmpty) {
      throw PurchaseException('没有可用乘车人，请先在 12306 添加乘车人');
    }
    final Passenger passenger = passengers.first;

    final String passengerTicketStr =
        '$seatCode,0,${passenger.type},${passenger.name},'
        '${passenger.idType},${passenger.idNo},${passenger.mobile},,N';
    final String oldPassengerStr =
        '${passenger.name},${passenger.idType},${passenger.idNo},'
        '${passenger.type}_';

    await _checkOrderInfo(
      session: session,
      token: initDc.repeatSubmitToken,
      passengerTicketStr: passengerTicketStr,
      oldPassengerStr: oldPassengerStr,
    );
    await _getQueueCount(
      session: session,
      initDc: initDc,
      train: fresh,
      seatCode: seatCode,
    );
    await _confirmSingleForQueue(
      session: session,
      initDc: initDc,
      train: fresh,
      passengerTicketStr: passengerTicketStr,
      oldPassengerStr: oldPassengerStr,
    );
    } on PurchaseException catch (error) {
      // 接口链路被 12306 拦截（如验证码/风控）时，引导用户到官方订单页完成。
      throw PurchaseException(error.message, openWebView: true);
    }
  }

  /// 只提交购票请求（单独调用时使用）。
  static Future<void> submitOrderRequest({
    required String cookie,
    required Train train,
  }) async {
    await _submitOrderRequest(_Session(cookie), train);
  }

  static Future<void> _submitOrderRequest(
    _Session session,
    Train train,
  ) async {
    if (train.secretStr.isEmpty) {
      throw PurchaseException('该车次暂不可购票');
    }

    final String body = 'secretStr=${train.secretStr}'
        '&train_date=${_dashDate(train.startDate)}'
        '&back_train_date=${_todayDashed()}'
        '&tour_flag=dc'
        '&purpose_codes=ADULT'
        '&query_from_station_name=${Uri.encodeQueryComponent(train.fromName)}'
        '&query_to_station_name=${Uri.encodeQueryComponent(train.toName)}'
        '&undefined=';

    final Map<String, dynamic> json = await _postJson(
      session,
      'https://$_host/otn/leftTicket/submitOrderRequest',
      body,
      'https://$_host/otn/leftTicket/init',
    );
    _ensureOk(json, '提交订单失败');
  }

  // ---------------------------------------------------------------------------
  // 订单页
  // ---------------------------------------------------------------------------

  static Future<String> _fetchInitDcHtml(_Session session) async {
    final Uri uri = Uri.parse(
      'https://$_host/otn/confirmPassenger/initDc'
      '?${DateTime.now().millisecondsSinceEpoch}',
    );
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set('User-Agent', _ua);
      request.headers.set('Referer', 'https://$_host/otn/leftTicket/init');
      request.headers.set('Cookie', session.cookie);
      final HttpClientResponse response = await request.close();
      session.absorb(response);
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw PurchaseException('读取订单页失败（HTTP ${response.statusCode}）');
      }
      return text;
    } finally {
      client.close(force: true);
    }
  }

  static _InitDcData _parseInitDc(String html) {
    final String? token = RegExp(
      r"""globalRepeatSubmitToken\s*=\s*['"]([^'"]+)['"]""",
    ).firstMatch(html)?.group(1);
    final String? key = RegExp(
      r"""['"]key_check_isChange['"]\s*:\s*['"]([^'"]+)['"]""",
    ).firstMatch(html)?.group(1);
    final String? left = RegExp(
      r"""['"]leftTicketStr['"]\s*:\s*['"]([^'"]+)['"]""",
    ).firstMatch(html)?.group(1);

    if (token == null || key == null || left == null) {
      final String snippet =
          html.length > 160 ? html.substring(0, 160) : html;
      throw PurchaseException(
        '未获取到订单页令牌（页面长度 ${html.length}）：$snippet',
      );
    }

    final Map<String, String> seatTypes = <String, String>{};
    final String? block =
        RegExp(r'init_seatTypes=\[(.*?)\];').firstMatch(html)?.group(1);
    if (block != null) {
      for (final String part in block.split('},{')) {
        final String? id =
            RegExp(r"""['"]id['"]\s*:\s*['"]([^'"]+)['"]""").firstMatch(part)?.group(1);
        final String? value = RegExp(
          r"""['"]value['"]\s*:\s*['"]([^'"]+)['"]""",
        ).firstMatch(part)?.group(1);
        if (id != null && value != null) {
          seatTypes[_decodeUnicode(value)] = id;
        }
      }
    }

    return _InitDcData(
      repeatSubmitToken: token,
      keyCheckIsChange: key,
      leftTicketStr: left,
      seatTypes: seatTypes,
    );
  }

  static String _decodeUnicode(String input) {
    return input.replaceAllMapped(
      RegExp(r'\\u([0-9a-fA-F]{4})'),
      (Match match) => String.fromCharCode(
        int.parse(match.group(1)!, radix: 16),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 乘车人
  // ---------------------------------------------------------------------------

  static Future<List<Passenger>> _fetchPassengers(
    _Session session,
    String token,
  ) async {
    final Map<String, dynamic> json = await _postJson(
      session,
      'https://$_host/otn/confirmPassenger/getPassengerDTOs',
      'REPEAT_SUBMIT_TOKEN=${Uri.encodeQueryComponent(token)}&_json_att=',
      'https://$_host/otn/confirmPassenger/initDc',
    );
    _ensureOk(json, '获取乘车人失败');
    final dynamic data = json['data'];
    final dynamic list =
        data is Map<String, dynamic> ? data['normal_passengers'] : null;    if (list is! List) {
      return const <Passenger>[];
    }
    final List<Passenger> passengers = <Passenger>[];
    for (final dynamic item in list) {
      if (item is Map<String, dynamic>) {
        final Passenger passenger = Passenger.fromJson(item);
        if (passenger.name.isNotEmpty && passenger.idNo.isNotEmpty) {
          passengers.add(passenger);
        }
      }
    }
    return passengers;
  }

  // ---------------------------------------------------------------------------
  // 校验 / 排队 / 确认
  // ---------------------------------------------------------------------------

  static Future<void> _checkOrderInfo({
    required _Session session,
    required String token,
    required String passengerTicketStr,
    required String oldPassengerStr,
  }) async {
    final String body = 'cancel_flag=2'
        '&bed_level_order_num=000000000000000000000000000000'
        '&passengerTicketStr=${Uri.encodeQueryComponent(passengerTicketStr)}'
        '&oldPassengerStr=${Uri.encodeQueryComponent(oldPassengerStr)}'
        '&tour_flag=dc'
        '&randCode='
        '&whatsSelect=1'
        '&_json_att='
        '&REPEAT_SUBMIT_TOKEN=${Uri.encodeQueryComponent(token)}';

    final Map<String, dynamic> json = await _postJson(
      session,
      'https://$_host/otn/confirmPassenger/checkOrderInfo',
      body,
      'https://$_host/otn/confirmPassenger/initDc',
    );
    _ensureOk(json, '订单校验失败');
    final dynamic data = json['data'];
    if (data is Map<String, dynamic>) {
      if (data['isNeedCheckCode'] == true) {
        throw PurchaseException(
          '该订单需要验证码，暂不支持自动提交，请前往 12306 官方页面完成',
        );
      }
      if (data['submitStatus'] == false) {
        final dynamic message = data['errMsg'];
        throw PurchaseException(
          message == null || message.toString().isEmpty
              ? '订单校验失败：${data.toString()}'
              : message.toString(),
        );
      }
    }
  }

  static Future<void> _getQueueCount({
    required _Session session,
    required _InitDcData initDc,
    required Train train,
    required String seatCode,
  }) async {
    final String body =
        'train_date=${Uri.encodeQueryComponent(_dashDate(train.startDate))}'
        '&train_no=${Uri.encodeQueryComponent(train.trainNo)}'
        '&stationTrainCode=${Uri.encodeQueryComponent(train.trainCode)}'
        '&seatType=${Uri.encodeQueryComponent(seatCode)}'
        '&fromStationTelecode=${Uri.encodeQueryComponent(train.fromCode)}'
        '&toStationTelecode=${Uri.encodeQueryComponent(train.toCode)}'
        '&leftTicket=${initDc.leftTicketStr}'
        '&purpose_codes=00'
        '&train_location=${Uri.encodeQueryComponent(train.locationCode)}'
        '&_json_att='
        '&REPEAT_SUBMIT_TOKEN=${Uri.encodeQueryComponent(initDc.repeatSubmitToken)}';

    final Map<String, dynamic> json = await _postJson(
      session,
      'https://$_host/otn/confirmPassenger/getQueueCount',
      body,
      'https://$_host/otn/confirmPassenger/initDc',
    );
    _ensureOk(json, '排队查询失败');
  }

  static Future<void> _confirmSingleForQueue({
    required _Session session,
    required _InitDcData initDc,
    required Train train,
    required String passengerTicketStr,
    required String oldPassengerStr,
  }) async {
    final String body =
        'passengerTicketStr=${Uri.encodeQueryComponent(passengerTicketStr)}'
        '&oldPassengerStr=${Uri.encodeQueryComponent(oldPassengerStr)}'
        '&randCode='
        '&purpose_codes=00'
        '&key_check_isChange=${Uri.encodeQueryComponent(initDc.keyCheckIsChange)}'
        '&leftTicketStr=${initDc.leftTicketStr}'
        '&train_location=${Uri.encodeQueryComponent(train.locationCode)}'
        '&choose_seats='
        '&seatDetailType=000'
        '&whatsSelect=1'
        '&roomType=00'
        '&dwAll=N'
        '&_json_att='
        '&REPEAT_SUBMIT_TOKEN=${Uri.encodeQueryComponent(initDc.repeatSubmitToken)}';

    final Map<String, dynamic> json = await _postJson(
      session,
      'https://$_host/otn/confirmPassenger/confirmSingleForQueue',
      body,
      'https://$_host/otn/confirmPassenger/initDc',
    );
    _ensureOk(json, '确认订单失败');
    final dynamic data = json['data'];
    if (data is Map<String, dynamic> && data['submitStatus'] == false) {
      final dynamic message = data['errMsg'] ?? data['msg'];
      throw PurchaseException(
        message == null || message.toString().isEmpty
            ? '确认订单失败'
            : message.toString(),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 工具
  // ---------------------------------------------------------------------------

  static String _tryMessage(Map<String, dynamic> json) {
    final dynamic messages = json['messages'];
    return messages is List
        ? messages.join('；')
        : (messages?.toString() ?? '');
  }

  /// 提交前重新查询余票，刷新 secretStr / train_location / train_no。
  static Future<Train> _refreshTrain(_Session session, Train train) async {
    try {
      // 12306 会轮换余票查询路径，先从登录配置里取当前 queryUrl。
      String queryUrl = 'leftTicket/queryG';
      try {
        final String confText = await _getText(
          session,
          Uri.parse('https://$_host/otn/login/conf'),
          'https://$_host/otn/leftTicket/init',
        );
        final dynamic conf = jsonDecode(confText);
        final dynamic confData = conf is Map ? conf['data'] : null;
        final dynamic url =
            confData is Map ? confData['queryUrl'] : null;
        if (url is String && url.isNotEmpty) {
          queryUrl = url;
        }
      } catch (_) {
        // 取配置失败时使用默认 queryG。
      }

      final String date = _dashDate(train.startDate);
      final Uri uri = Uri.parse(
        'https://$_host/otn/$queryUrl'
        '?leftTicketDTO.train_date=$date'
        '&leftTicketDTO.from_station=${train.fromCode}'
        '&leftTicketDTO.to_station=${train.toCode}'
        '&purpose_codes=ADULT',
      );
      final String text =
          await _getText(session, uri, 'https://$_host/otn/leftTicket/init');
      if (!text.trimLeft().startsWith('{')) {
        return train;
      }
      final dynamic decoded = jsonDecode(text);
      final dynamic data = decoded is Map ? decoded['data'] : null;
      final dynamic result = data is Map ? data['result'] : null;
      if (result is! List) {
        return train;
      }
      for (final dynamic row in result) {
        final List<String> cells = row.toString().split('|');
        if (cells.length < 16 || cells[3] != train.trainCode) {
          continue;
        }
        return Train(
          trainCode: train.trainCode,
          trainNo: cells[2],
          secretStr: cells[0],
          locationCode: cells[15],
          fromStationNo: cells[16],
          toStationNo: cells[17],
          seatTypes: cells[35],
          fromCode: train.fromCode,
          toCode: train.toCode,
          fromName: train.fromName,
          toName: train.toName,
          startTime: train.startTime,
          arriveTime: train.arriveTime,
          duration: train.duration,
          startDate: train.startDate,
          dayOffset: train.dayOffset,
          seats: train.seats,
        );
      }
    } catch (_) {
      // 刷新失败时沿用原车次数据。
    }
    return train;
  }

  static Future<String> _getText(
    _Session session,
    Uri uri,
    String referer,
  ) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set('User-Agent', _ua);
      request.headers.set('Referer', referer);
      request.headers.set(
        'Accept',
        'application/json, text/javascript, */*; q=0.01',
      );
      request.headers.set('Accept-Language', 'zh-CN,zh;q=0.9');
      request.headers.set('X-Requested-With', 'XMLHttpRequest');
      request.headers.set('Cookie', session.cookie);
      final HttpClientResponse response = await request.close();
      session.absorb(response);
      return await response.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }

  static void _ensureOk(Map<String, dynamic> json, String fallback) {
    if (json['status'] == true) {
      return;
    }
    final String message = _tryMessage(json);
    throw PurchaseException(
      message.isEmpty ? '$fallback：${json.toString()}' : '$fallback：$message',
    );
  }

  static Future<Map<String, dynamic>> _postJson(
    _Session session,
    String url,
    String body,
    String referer,
  ) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest request = await client.postUrl(
        Uri.parse(url),
      );
      request.headers.set('User-Agent', _ua);
      request.headers.set('Referer', referer);
      request.headers.set(
        'Accept',
        'application/json, text/javascript, */*; q=0.01',
      );
      request.headers.set('Accept-Language', 'zh-CN,zh;q=0.9');
      request.headers.set('X-Requested-With', 'XMLHttpRequest');
      request.headers.set('Origin', 'https://$_host');
      request.headers.set(
        'Content-Type',
        'application/x-www-form-urlencoded; charset=UTF-8',
      );
      request.headers.set('Cookie', session.cookie);
      request.write(body);

      final HttpClientResponse response = await request.close();
      session.absorb(response);
      final String text = await response.transform(utf8.decoder).join();

      if (response.statusCode != HttpStatus.ok) {
        throw PurchaseException('请求失败（HTTP ${response.statusCode}）');
      }
      if (!text.trimLeft().startsWith('{')) {
        throw PurchaseException('登录状态可能已失效，请重新登录');
      }

      final dynamic decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        throw PurchaseException('返回数据格式异常');
      }
      return decoded;
    } on PurchaseException {
      rethrow;
    } on SocketException catch (error) {
      throw PurchaseException('网络连接失败：${error.message}');
    } on FormatException {
      throw PurchaseException('返回数据解析失败');
    } finally {
      client.close(force: true);
    }
  }

  static String _dashDate(String yyyymmdd) {
    if (yyyymmdd.length == 8) {
      return '${yyyymmdd.substring(0, 4)}-'
          '${yyyymmdd.substring(4, 6)}-'
          '${yyyymmdd.substring(6, 8)}';
    }
    return yyyymmdd;
  }

  static String _todayDashed() {
    final DateTime now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }
}

/// 一次下单流程内共享的 Cookie 会话。
class _Session {
  _Session(this.cookie);

  String cookie;

  void absorb(HttpClientResponse response) {
    final Map<String, String> map = <String, String>{};
    for (final String pair in cookie.split(';')) {
      final String trimmed = pair.trim();
      final int eq = trimmed.indexOf('=');
      if (eq > 0) {
        map[trimmed.substring(0, eq)] = trimmed.substring(eq + 1);
      }
    }
    response.headers.forEach((String name, List<String> values) {
      if (name.toLowerCase() != 'set-cookie') {
        return;
      }
      for (final String raw in values) {
        final String pair = raw.split(';').first.trim();
        final int eq = pair.indexOf('=');
        if (eq > 0) {
          map[pair.substring(0, eq)] = pair.substring(eq + 1);
        }
      }
    });
    cookie = map.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }
}

class _InitDcData {
  const _InitDcData({
    required this.repeatSubmitToken,
    required this.keyCheckIsChange,
    required this.leftTicketStr,
    required this.seatTypes,
  });

  final String repeatSubmitToken;
  final String keyCheckIsChange;
  final String leftTicketStr;
  final Map<String, String> seatTypes;
}

class Passenger {
  const Passenger({
    required this.name,
    required this.idType,
    required this.idNo,
    required this.type,
    required this.mobile,
  });

  final String name;
  final String idType;
  final String idNo;
  final String type;
  final String mobile;

  factory Passenger.fromJson(Map<String, dynamic> json) {
    return Passenger(
      name: (json['passenger_name'] ?? '').toString(),
      idType: (json['passenger_id_type_code'] ?? '1').toString(),
      idNo: (json['passenger_id_no'] ?? '').toString(),
      type: (json['passenger_type'] ?? '1').toString(),
      mobile: (json['mobile_no'] ?? '').toString(),
    );
  }
}

class PurchaseException implements Exception {
  PurchaseException(this.message, {this.openWebView = false});

  final String message;

  /// 是否应引导用户打开 12306 官方订单页完成后续步骤。
  final bool openWebView;

  @override
  String toString() => message;
}
