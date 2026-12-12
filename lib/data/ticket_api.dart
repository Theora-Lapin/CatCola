import 'dart:convert';
import 'dart:io';

import 'package:catcola/theme/app_theme.dart';

import 'ticket.dart';

/// 通过 12306 订单接口拉取当前登录用户的已购车票。
///
/// 请求参数对齐 12306「未出行订单」页面的真实请求：
/// `https://kyfw.12306.cn/otn/queryOrder/queryMyOrder`
/// `?come_from_flag=my_order&pageIndex=0&pageSize=8&query_where=G`
/// `&queryStartDate=...&queryEndDate=...&queryType=1&sequeue_train_name=`
class TicketApi {
  TicketApi._();

  static String get _host => AppTheme.instance.apiHost;
  static const int _pageSize = 8;
  static const int _maxPages = 5;
  static const String _userAgent =
      'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  /// 拉取已购车票（按订票日期查询最近 30 天，自动翻页）。
  static Future<List<Ticket>> fetchMyOrders(String cookie) async {
    final List<Ticket> all = <Ticket>[];
    for (int page = 0; page < _maxPages; page++) {
      final _OrderPage result = await _queryPage(cookie, page);
      all.addAll(result.tickets);
      if (result.orderCount < _pageSize) {
        break;
      }
    }

    final Map<String, Ticket> merged = <String, Ticket>{};
    for (final Ticket ticket in all) {
      merged.putIfAbsent(_key(ticket), () => ticket);
    }
    return merged.values.toList(growable: false);
  }

  static String _key(Ticket ticket) {
    return '${ticket.orderNo}|${ticket.trainCode}|'
        '${ticket.departure.toIso8601String()}|${ticket.seatInfo}';
  }

  static Future<_OrderPage> _queryPage(String cookie, int pageIndex) async {
    final DateTime now = DateTime.now();
    final DateTime start = now.subtract(const Duration(days: 30));
    final DateTime end = now;

    final Uri uri = Uri.parse(
      'https://$_host/otn/queryOrder/queryMyOrder'
      '?come_from_flag=my_order'
      '&pageIndex=$pageIndex'
      '&pageSize=$_pageSize'
      '&query_where=G'
      '&queryStartDate=${_dateText(start)}'
      '&queryEndDate=${_dateText(end)}'
      '&queryType=1'
      '&sequeue_train_name=',
    );

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set('User-Agent', _userAgent);
      request.headers.set(
        'Referer',
        'https://$_host/otn/queryOrder/queryMyOrder',
      );
      request.headers.set(
        'Accept',
        'application/json, text/javascript, */*; q=0.01',
      );
      request.headers.set('Accept-Language', 'zh-CN,zh;q=0.9');
      request.headers.set('X-Requested-With', 'XMLHttpRequest');
      request.headers.set('Cookie', cookie);

      final HttpClientResponse response = await request.close();
      final String body = await response.transform(utf8.decoder).join();

      if (response.statusCode != HttpStatus.ok) {
        throw TicketApiException('订单查询失败（HTTP ${response.statusCode}）');
      }
      if (!body.trimLeft().startsWith('{')) {
        throw TicketApiException(
          '12306 订单接口返回异常，请重新登录后重试',
          authFailure: true,
        );
      }

      // 部分情况下 12306 会返回 status:false 的 JSON，并提示未登录。
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> && decoded['status'] == false) {
        final dynamic messages = decoded['messages'];
        final String messageText = messages is List
            ? messages.join(' ')
            : (messages?.toString() ?? '');
        if (messageText.contains('登录') || messageText.contains('登陆')) {
          throw TicketApiException(
            '12306 登录状态已失效，请重新登录',
            authFailure: true,
          );
        }
      }
      return _parseOrderPage(body);
    } on TicketApiException {
      rethrow;
    } on SocketException catch (error) {
      throw TicketApiException('网络连接失败：${error.message}');
    } on FormatException {
      throw TicketApiException('订单数据解析失败');
    } finally {
      client.close(force: true);
    }
  }

  /// 解析订单接口返回的 JSON 文本（便于测试/复用）。
  static List<Ticket> parseOrders(String body) => _parseOrderPage(body).tickets;

  static _OrderPage _parseOrderPage(String body) {
    final dynamic decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw TicketApiException('订单数据格式异常');
    }
    final dynamic data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      return const _OrderPage(<Ticket>[], 0);
    }
    final dynamic orders = data['OrderDTODataList'];
    if (orders is! List) {
      return const _OrderPage(<Ticket>[], 0);
    }

    final List<Ticket> tickets = <Ticket>[];
    for (final dynamic order in orders) {
      if (order is! Map<String, dynamic>) {
        continue;
      }
      final String orderNo = _str(order['sequence_no']) ?? '';
      final dynamic ticketList = order['tickets'];
      if (ticketList is! List) {
        continue;
      }
      for (final dynamic raw in ticketList) {
        if (raw is! Map<String, dynamic>) {
          continue;
        }
        final Ticket? ticket = _parseTicket(order, raw, orderNo);
        if (ticket != null) {
          tickets.add(ticket);
        }
      }
    }
    return _OrderPage(tickets, orders.length);
  }

  static Ticket? _parseTicket(
    Map<String, dynamic> order,
    Map<String, dynamic> raw,
    String orderNo,
  ) {
    final dynamic stationTrain = raw['stationTrainDTO'];
    if (stationTrain is! Map<String, dynamic>) {
      return null;
    }
    final dynamic trainDTO = stationTrain['trainDTO'];

    final String? trainCode = _str(stationTrain['station_train_code']) ??
        (trainDTO is Map<String, dynamic> ? _str(trainDTO['train_code']) : null);
    final String? fromName = _str(stationTrain['from_station_name']);
    final String? toName = _str(stationTrain['to_station_name']);

    // 乘车日期：ticket.train_date, 兜底取订单级 start_train_date_page。
    final DateTime? trainDate = _dateTime(raw['train_date']) ??
        _dateTime(order['start_train_date_page']);

    // 出发/到达只有时分秒，需与乘车日期、到达日期拼接。
    final DateTime? startTime = _dateTime(stationTrain['start_time']);
    final DateTime? arriveTime = _dateTime(stationTrain['arrive_time']);
    final DateTime? arriveDate = _dateTime(stationTrain['arrive_date_local']);

    if (trainCode == null ||
        fromName == null ||
        toName == null ||
        trainDate == null ||
        startTime == null) {
      return null;
    }

    final DateTime departure = DateTime(
      trainDate.year,
      trainDate.month,
      trainDate.day,
      startTime.hour,
      startTime.minute,
      startTime.second,
    );

    DateTime arrival;
    if (arriveTime != null && arriveDate != null) {
      arrival = DateTime(
        arriveDate.year,
        arriveDate.month,
        arriveDate.day,
        arriveTime.hour,
        arriveTime.minute,
        arriveTime.second,
      );
    } else if (arriveTime != null) {
      arrival = DateTime(trainDate.year, trainDate.month, trainDate.day)
          .add(Duration(
        hours: arriveTime.hour,
        minutes: arriveTime.minute,
        seconds: arriveTime.second,
      ));
    } else {
      arrival = departure;
    }
    if (arrival.isBefore(departure)) {
      arrival = arrival.add(const Duration(days: 1));
    }

    final String seatType = _str(raw['seat_type_name']) ?? '坐席';
    final String? coach = _str(raw['coach_name']) ?? _str(raw['coach_no']);
    final String? seatName = _str(raw['seat_name']);
    final String seatInfo = <String>[
      seatType,
      if (coach != null || seatName != null)
        '${coach ?? ''}车${seatName ?? ''}',
    ].join(' ');

    final String typeName = _str(raw['ticket_type_name']) ?? '其他';

    return Ticket(
      trainCode: trainCode,
      fromName: fromName,
      toName: toName,
      departure: departure,
      arrival: arrival,
      seatInfo: seatInfo,
      ticketType: _ticketType(typeName),
      orderNo: orderNo,
    );
  }

  static TicketType _ticketType(String name) {
    if (name.contains('儿童')) {
      return TicketType.child;
    }
    if (name.contains('学生')) {
      return TicketType.student;
    }
    if (name.contains('成人')) {
      return TicketType.adult;
    }
    return TicketType.other;
  }

  static String? _str(dynamic value) {
    if (value == null) {
      return null;
    }
    final String text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static DateTime? _dateTime(dynamic value) {
    final String? text = _str(value);
    if (text == null) {
      return null;
    }
    return DateTime.tryParse(text);
  }

  static String _dateText(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}

class _OrderPage {
  const _OrderPage(this.tickets, this.orderCount);

  final List<Ticket> tickets;
  final int orderCount;
}

class TicketApiException implements Exception {
  TicketApiException(this.message, {this.authFailure = false});

  final String message;

  /// 是否因登录态失效（Cookie 过期）导致的失败。
  final bool authFailure;

  @override
  String toString() => message;
}
