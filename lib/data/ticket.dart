/// 票种。
enum TicketType { child, student, adult, other }

extension TicketTypeLabel on TicketType {
  String get label {
    switch (this) {
      case TicketType.child:
        return '儿童票';
      case TicketType.student:
        return '学生票';
      case TicketType.adult:
        return '成人票';
      case TicketType.other:
        return '其他';
    }
  }
}

/// 一张已购买的 12306 车票。
class Ticket {
  const Ticket({
    required this.trainCode,
    required this.fromName,
    required this.toName,
    required this.departure,
    required this.arrival,
    required this.seatInfo,
    required this.ticketType,
    required this.orderNo,
  });

  /// 车次，例如 G1234。
  final String trainCode;

  /// 出发站。
  final String fromName;

  /// 到达站。
  final String toName;

  /// 出发日期时间。
  final DateTime departure;

  /// 到达日期时间。
  final DateTime arrival;

  /// 坐席信息，例如“二等座 08车12F”。
  final String seatInfo;

  /// 票种。
  final TicketType ticketType;

  /// 订单号。
  final String orderNo;

  /// 到达日相对出发日的天数差（0/1/2…）。
  int get dayOffset {
    final DateTime arriveDate =
        DateTime(arrival.year, arrival.month, arrival.day);
    final DateTime departDate =
        DateTime(departure.year, departure.month, departure.day);
    return arriveDate.difference(departDate).inDays;
  }

  /// 历时，格式 HH:mm。
  String get durationLabel {
    final Duration diff = arrival.difference(departure);
    final String hour = diff.inHours.toString().padLeft(2, '0');
    final String minute = (diff.inMinutes % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// 出发时间，格式 HH:mm。
  String get departureTimeLabel => _hhmm(departure);

  /// 到达时间，格式 HH:mm。
  String get arrivalTimeLabel => _hhmm(arrival);

  /// 出发日期，格式 yyyy-MM-dd。
  String get departureDateLabel => _yyyyMMdd(departure);

  /// 出发日期，格式 MM-dd。
  String get departureMonthDayLabel => _mmdd(departure);

  static String _hhmm(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  static String _mmdd(DateTime time) {
    return '${time.month.toString().padLeft(2, '0')}-'
        '${time.day.toString().padLeft(2, '0')}';
  }

  static String _yyyyMMdd(DateTime time) {
    return '${time.year.toString().padLeft(4, '0')}-'
        '${time.month.toString().padLeft(2, '0')}-'
        '${time.day.toString().padLeft(2, '0')}';
  }
}
