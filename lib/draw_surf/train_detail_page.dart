import 'package:catcola/data/station_dynamic_api.dart';
import 'package:catcola/data/train.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/query_common.dart';
import 'package:material_ui/material_ui.dart';

/// 车次详情：始发、终到、运行时间及全部停靠站。
class TrainDetailPage extends StatefulWidget {
  const TrainDetailPage({super.key, required this.train});

  final Train train;

  @override
  State<TrainDetailPage> createState() => _TrainDetailPageState();
}

class _TrainDetailPageState extends State<TrainDetailPage> {
  bool _loading = true;
  String? _error;
  TrainStopsResult? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final DateTime date =
          parseYmd(widget.train.startDate) ?? DateTime.now();
      final TrainStopsResult result = await StationDynamicApi.queryTrainStops(
        trainCode: widget.train.trainCode,
        date: date,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned.fill(child: Background()),
          SafeArea(
            child: Column(
              children: <Widget>[
                QueryPageHeader(
                  title: '${widget.train.trainCode} 详情',
                  subtitle: widget.train.duration.isEmpty
                      ? null
                      : '运行 ${widget.train.duration}',
                ),
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('正在查询车次信息…', style: TextStyle(color: Color(0xFF6B7280))),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: _load, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    final TrainStopsResult? result = _result;
    if (result == null || result.stops.isEmpty) {
      return const Center(
        child: Text(
          '未查询到该车次的停靠信息',
          style: TextStyle(color: Color(0xFF6B7280)),
        ),
      );
    }
    final List<TrainStop> stops = result.stops;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        _buildSummary(stops),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text(
            '停靠站（${stops.length}）',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF374151),
            ),
          ),
        ),
        ...List<Widget>.generate(stops.length, (int index) {
          return _buildStop(stops[index], index, stops.length);
        }),
      ],
    );
  }

  Widget _buildSummary(List<TrainStop> stops) {
    final String duration = widget.train.duration.isNotEmpty
        ? widget.train.duration
        : '--';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                widget.train.trainCode,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0x99FFFFFF),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _detailTypeLabel(widget.train.trainCode) ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(child: _summaryItem('始发', stops.first.stationName)),
              const Icon(
                Icons.arrow_forward,
                size: 16,
                color: Color(0xFF9CA3AF),
              ),
              Expanded(
                child: _summaryItem(
                  '终到',
                  stops.last.stationName,
                  alignEnd: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(child: _summaryItem('运行时间', duration)),
              Expanded(
                child: _summaryItem(
                  '开行日期',
                  widget.train.startDate,
                  alignEnd: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryItem(String label, String value, {bool alignEnd = false}) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: alignEnd ? TextAlign.right : TextAlign.left,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
        ),
      ],
    );
  }

  Widget _buildStop(TrainStop stop, int index, int total) {
    final bool isFirst = index == 0;
    final bool isLast = index == total - 1;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 30,
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2E7CF6),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        stop.stationName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                    ),
                    if (stop.dayDiff > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 3),
                        child: Text(
                          '+${stop.dayDiff}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                      ),
                    if (isFirst || isLast)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          isFirst ? '始发' : '终到',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF9CA3AF),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: <Widget>[
                    _stopTime('到达', stop.arriveTimeDisplay),
                    const SizedBox(width: 16),
                    _stopTime('出发', stop.startTimeDisplay),
                  ],
                ),
              ],
            ),
          ),
          Text(
            '停留 ${stop.stopoverDisplay}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
          ),
        ],
      ),
    );
  }

  Widget _stopTime(String label, String value) {
    return SizedBox(
      width: 92,
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B7280),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 车次详情页使用的车型文字（按本轮要求，D 为“既有线动车组”）。
  String? _detailTypeLabel(String trainCode) {
    final String prefix =
        trainCode.isEmpty ? '' : trainCode.substring(0, 1).toUpperCase();
    switch (prefix) {
      case 'X':
      case 'G':
        return '复兴号';
      case 'T':
      case 'K':
        return '高速动车组';
      case 'D':
        return '既有线动车组';
      case 'C':
      case 'S':
        return '城际、市郊';
      case 'Z':
        return '新空调直快';
      case 'N':
        return '新空调特快';
      case 'V':
        return '新空调普(快)客';
      default:
        return null;
    }
  }
}
