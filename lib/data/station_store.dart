import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'station.dart';

/// 车站数据仓库：懒加载 assets/route_date/stations.json，并缓存解析结果。
class StationStore {
  StationStore._();

  static final StationStore instance = StationStore._();

  List<Station>? _stations;
  Future<List<Station>>? _loading;

  /// 加载全部车站（带缓存，重复调用不会重复读取资源）。
  Future<List<Station>> load() {
    final List<Station>? cached = _stations;
    if (cached != null) {
      return Future<List<Station>>.value(cached);
    }
    return _loading ??= _loadFromAsset();
  }

  Future<List<Station>> _loadFromAsset() async {
    final String raw =
        await rootBundle.loadString('assets/route_date/stations.json');
    final List<dynamic> data = jsonDecode(raw) as List<dynamic>;
    final List<Station> list = <Station>[];
    for (final dynamic item in data) {
      if (item is Map<String, dynamic>) {
        final Station station = Station.fromJson(item);
        if (station.name.isNotEmpty) {
          list.add(station);
        }
      }
    }
    _stations = list;
    return list;
  }

  /// 在已加载的车站中按输入做模糊匹配，按匹配度排序后返回最多 [limit] 条。
  ///
  /// 必须在 [load] 完成后调用，否则返回空列表。
  List<Station> search(String query, {int limit = 60}) {
    final String q = query.trim();
    final List<Station>? source = _stations;
    if (q.isEmpty || source == null || source.isEmpty) {
      return const <Station>[];
    }

    final List<_ScoredStation> scored = <_ScoredStation>[];
    for (final Station station in source) {
      final int score = station.matchScore(q);
      if (score >= 0) {
        scored.add(_ScoredStation(station, score));
      }
    }
    scored.sort((_ScoredStation a, _ScoredStation b) {
      final int byScore = b.score.compareTo(a.score);
      if (byScore != 0) {
        return byScore;
      }
      // 同分时名字越短越靠前，让更精确的结果优先。
      return a.station.name.length.compareTo(b.station.name.length);
    });

    return scored.take(limit).map((_ScoredStation e) => e.station).toList();
  }
}

class _ScoredStation {
  const _ScoredStation(this.station, this.score);

  final Station station;
  final int score;
}
