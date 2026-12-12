import 'dart:convert';
import 'dart:io';

/// 车站动态查询（车站车次、车站大屏、车次经停站、正晚点）的模型与接口。
///
/// 数据来自 12306 官方信息类接口（微信小程序同一套）：
/// - 车站车次/大屏：`/wxxcx/wechat/bigScreen/queryTrainByStation`
/// - 车次经停站/正晚点：`/wxxcx/wechat/main/travelServiceQrcodeTrainInfo`
class StationDynamicApi {
  StationDynamicApi._();

  static const String _mobileHost = 'mobile.12306.cn';
  static const String _ua =
      'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36 '
      'MicroMessenger/8.0.40';

  /// 查询某车站某天（及以后）的所有车次。
  static Future<List<StationTrain>> queryStationTrains({
    required String stationCode,
    required DateTime date,
  }) async {
    final Map<String, dynamic> json = await _post(
      'https://$_mobileHost/wxxcx/wechat/bigScreen/queryTrainByStation',
      'train_start_date=${_yyyymmdd(date)}&train_station_code=$stationCode',
    );
    final dynamic data = json['data'];
    if (data is! List) {
      final dynamic message = json['errorMsg'];
      if (message is String && message.isNotEmpty) {
        throw StationDynamicException(message);
      }
      return const <StationTrain>[];
    }
    final List<StationTrain> list = <StationTrain>[];
    for (final dynamic item in data) {
      if (item is Map<String, dynamic>) {
        final StationTrain train = StationTrain.fromJson(item);
        if (train.trainCode.isNotEmpty) {
          list.add(train);
        }
      }
    }
    return list;
  }

  /// 查询某车次某天的所有经停站。
  static Future<TrainStopsResult> queryTrainStops({
    required String trainCode,
    required DateTime date,
  }) async {
    final Map<String, dynamic> json = await _post(
      'https://$_mobileHost/wxxcx/wechat/main/travelServiceQrcodeTrainInfo',
      'trainCode=$trainCode&startDay=${_yyyymmdd(date)}'
      '&startTime=&endDay=&endTime=',
    );
    final dynamic data = json['data'];
    if (data is! Map<String, dynamic>) {
      return TrainStopsResult.empty(trainCode);
    }
    final dynamic detail = data['trainDetail'];
    if (detail is! Map<String, dynamic>) {
      return TrainStopsResult.empty(trainCode);
    }
    final dynamic rawStops = detail['stopTime'];
    if (rawStops is! List) {
      return TrainStopsResult.empty(trainCode);
    }
    final List<TrainStop> stops = <TrainStop>[];
    for (final dynamic item in rawStops) {
      if (item is Map<String, dynamic>) {
        final TrainStop stop = TrainStop.fromJson(item);
        if (stop.stationName.isNotEmpty) {
          stops.add(stop);
        }
      }
    }
    return TrainStopsResult(
      trainCode: _s(data['startTrainCode']).isEmpty
          ? trainCode
          : _s(data['startTrainCode']),
      trainNo: _s(data['trainNo']),
      stops: stops,
    );
  }

  static Future<Map<String, dynamic>> _post(String url, String body) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest request = await client.postUrl(Uri.parse(url));
      request.headers.set('User-Agent', _ua);
      request.headers.set('Referer', 'https://servicewechat.com/');
      request.headers.set(
        'Content-Type',
        'application/x-www-form-urlencoded',
      );
      request.write(body);
      final HttpClientResponse response = await request.close();
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StationDynamicException('查询失败（HTTP ${response.statusCode}）');
      }
      if (!text.trimLeft().startsWith('{')) {
        throw StationDynamicException('12306 接口返回异常，请稍后重试');
      }
      final dynamic decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        throw StationDynamicException('返回数据格式异常');
      }
      return decoded;
    } on StationDynamicException {
      rethrow;
    } on SocketException catch (error) {
      throw StationDynamicException('网络连接失败：${error.message}');
    } on FormatException {
      throw StationDynamicException('返回数据解析失败');
    } finally {
      client.close(force: true);
    }
  }

  static String _yyyymmdd(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
  }
}

/// 车站某一时刻途经的一趟车次。
class StationTrain {
  const StationTrain({
    required this.trainCode,
    required this.startStation,
    required this.endStation,
    required this.arriveTime,
    required this.startTime,
    required this.stationDate,
    required this.startTrainDate,
    required this.trainNo,
    required this.arriveDayDiff,
    required this.trainClass,
  });

  final String trainCode;
  final String startStation;
  final String endStation;

  /// 到达本站时间，格式 HH:mm。
  final String arriveTime;

  /// 从本站出发时间，格式 HH:mm。
  final String startTime;

  /// 本站日期 yyyyMMdd。
  final String stationDate;

  /// 该车次始发日期 yyyyMMdd。
  final String startTrainDate;

  final String trainNo;
  final int arriveDayDiff;
  final String trainClass;

  factory StationTrain.fromJson(Map<String, dynamic> json) {
    return StationTrain(
      trainCode: _s(json['station_train_code']),
      startStation: _s(json['start_station_name']),
      endStation: _s(json['end_station_name']),
      arriveTime: _s(json['arrive_time']),
      startTime: _s(json['start_time']),
      stationDate: _s(json['station_train_date']),
      startTrainDate: _s(json['start_train_date']),
      trainNo: _s(json['train_no']),
      arriveDayDiff: int.tryParse(_s(json['arrive_day_diff'])) ?? 0,
      trainClass: _s(json['train_class_name']),
    );
  }

  /// 到达时间显示，跨日追加 +N。
  String get arriveTimeDisplay {
    if (arriveDayDiff <= 0) {
      return arriveTime;
    }
    return '$arriveTime +$arriveDayDiff';
  }
}

/// 车次的一个经停站。
class TrainStop {
  const TrainStop({
    required this.stationName,
    required this.arriveTime,
    required this.startTime,
    required this.stopover,
    required this.dayDiff,
    required this.delayMinutes,
    required this.delayFlag,
  });

  final String stationName;
  final String arriveTime;
  final String startTime;
  final String stopover;
  final int dayDiff;
  final int delayMinutes;
  final String delayFlag;

  factory TrainStop.fromJson(Map<String, dynamic> json) {
    return TrainStop(
      stationName: _s(json['stationName']),
      arriveTime: _s(json['arriveTime']),
      startTime: _s(json['startTime']),
      stopover: _s(json['stopover_time']),
      dayDiff: int.tryParse(_s(json['dayDifference'])) ?? 0,
      delayMinutes: int.tryParse(_s(json['ticketDelay'])) ?? 0,
      delayFlag: _s(json['ticketDelayDataFlag']),
    );
  }

  String get arriveTimeDisplay => _formatHHmm(arriveTime);
  String get startTimeDisplay => _formatHHmm(startTime);

  String get stopoverDisplay {
    final int? minutes = int.tryParse(stopover);
    if (minutes == null) {
      return '--';
    }
    return '$minutes 分';
  }

  String get delayDisplay {
    if (delayMinutes > 0) {
      return '晚点 $delayMinutes 分';
    }
    return '正点';
  }
}

class TrainStopsResult {
  const TrainStopsResult({
    required this.trainCode,
    required this.trainNo,
    required this.stops,
  });

  factory TrainStopsResult.empty(String trainCode) {
    return TrainStopsResult(
      trainCode: trainCode,
      trainNo: '',
      stops: const <TrainStop>[],
    );
  }

  final String trainCode;
  final String trainNo;
  final List<TrainStop> stops;
}

class StationDynamicException implements Exception {
  StationDynamicException(this.message);

  final String message;

  @override
  String toString() => message;
}

String _s(dynamic value) {
  if (value == null) {
    return '';
  }
  return value.toString().trim();
}

String _formatHHmm(String raw) {
  final String text = raw.trim();
  if (text.length == 4 && int.tryParse(text) != null) {
    return '${text.substring(0, 2)}:${text.substring(2)}';
  }
  if (text.isEmpty || text == '----') {
    return '--';
  }
  return text;
}
