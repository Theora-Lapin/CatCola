/// 12306 余票查询结果中的一条车次记录。
class Train {
  const Train({
    required this.trainCode,
    required this.fromCode,
    required this.toCode,
    required this.fromName,
    required this.toName,
    required this.startTime,
    required this.arriveTime,
    required this.duration,
    required this.startDate,
    required this.dayOffset,
    required this.seats,
    required this.secretStr,
    required this.locationCode,
    required this.trainNo,
    required this.fromStationNo,
    required this.toStationNo,
    required this.seatTypes,
  });

  /// 车次，例如 G1010。
  final String trainCode;

  /// 12306 余票结果中的 train_no（提交订单时使用）。
  final String trainNo;

  /// 12306 余票结果中的 secretStr（用于提交订单）。
  final String secretStr;

  /// 12306 余票结果中的 train_location（提交订单时使用）。
  final String locationCode;

  /// 出发站序号（查询票价时使用）。
  final String fromStationNo;

  /// 到达站序号（查询票价时使用）。
  final String toStationNo;

  /// 席别编码串（查询票价时使用）。
  final String seatTypes;

  /// 出发站电报码。
  final String fromCode;

  /// 到达站电报码。
  final String toCode;

  /// 出发站名称。
  final String fromName;

  /// 到达站名称。
  final String toName;

  /// 出发时间（HH:mm）。
  final String startTime;

  /// 到达时间（HH:mm）。
  final String arriveTime;

  /// 历时（HH:mm 或 "N天HH:mm"）。
  final String duration;

  /// 出发日期（yyyyMMdd）。
  final String startDate;

  /// 到达日相对出发日的天数差（0/1/2…）。
  final int dayOffset;

  /// 剩余车票：座位类型 -> 票量文本（如 "12"、"有"、"无"）。
  final Map<String, String> seats;

  /// 12306 结果行中座位字段对应的下标，顺序即展示顺序。
  static const Map<String, int> seatFields = <String, int>{
    '商务座': 32,
    '一等座': 31,
    '二等座': 30,
    '特等座': 25,
    '高级软卧': 21,
    '软卧': 23,
    '硬卧': 28,
    '软座': 24,
    '硬座': 29,
    '无座': 26,
    '其他': 22,
  };

  factory Train.fromRow(List<String> cells, Map<String, String> stationMap) {
    String cell(int i) => (i >= 0 && i < cells.length) ? cells[i].trim() : '';

    final String code = cell(3);
    final String start = cell(8);
    final String arrive = cell(9);
    final String lishi = cell(10);

    final Map<String, String> seats = <String, String>{};
    for (final MapEntry<String, int> entry in seatFields.entries) {
      final String value = cell(entry.value);
      if (_isSeatValue(value)) {
        seats[entry.key] = value;
      }
    }

    return Train(
      trainCode: code,
      fromCode: cell(6),
      toCode: cell(7),
      fromName: stationMap[cell(6)] ?? cell(6),
      toName: stationMap[cell(7)] ?? cell(7),
      startTime: start,
      arriveTime: arrive,
      duration: lishi,
      startDate: cell(13),
      dayOffset: _dayOffset(start, lishi, arrive),
      seats: seats,
      secretStr: cell(0),
      locationCode: cell(15),
      trainNo: cell(2),
      fromStationNo: cell(16),
      toStationNo: cell(17),
      seatTypes: cell(35),
    );
  }

  /// 到达时间显示；跨日时追加 +1 / +2。
  String get arriveTimeDisplay {
    if (dayOffset <= 0) {
      return arriveTime;
    }
    return '$arriveTime +$dayOffset';
  }

  static bool _isSeatValue(String value) {
    return value.isNotEmpty && value != '--' && value != '-' && value != '*';
  }

  static int? _hmToMinutes(String hm) {
    final List<String> parts = hm.split(':');
    if (parts.length != 2) {
      return null;
    }
    final int? hour = int.tryParse(parts[0]);
    final int? minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return null;
    }
    return hour * 60 + minute;
  }

  static int? _durationToMinutes(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) {
      return null;
    }
    if (value.contains('天')) {
      final int index = value.indexOf('天');
      final int days = int.tryParse(value.substring(0, index).trim()) ?? 0;
      final int? rest = _hmToMinutes(value.substring(index + 1).trim());
      if (rest == null) {
        return null;
      }
      return days * 1440 + rest;
    }
    return _hmToMinutes(value);
  }

  static int _dayOffset(String start, String duration, String arrive) {
    final int? startMin = _hmToMinutes(start);
    final int? durationMin = _durationToMinutes(duration);
    if (startMin != null && durationMin != null) {
      return (startMin + durationMin) ~/ 1440;
    }
    final int? arriveMin = _hmToMinutes(arrive);
    if (startMin != null && arriveMin != null && arriveMin < startMin) {
      return 1;
    }
    return 0;
  }
}
