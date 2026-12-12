import 'package:catcola/data/station.dart';
import 'package:catcola/data/station_dynamic_api.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/query_common.dart';
import 'package:catcola/draw_surf/station_input.dart';
import 'package:catcola/draw_surf/train_style.dart';
import 'package:catcola/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 车站大屏：输入车站，显示当前检票状态。
class StationBoardPage extends StatefulWidget {
  const StationBoardPage({super.key});

  @override
  State<StationBoardPage> createState() => _StationBoardPageState();
}

class _StationBoardPageState extends State<StationBoardPage> {
  Station? _station;

  Future<void> _pickStation() async {
    final Station? station = await showStationInput(context, title: '选择车站');
    if (station != null) {
      setState(() => _station = station);
    }
  }

  void _submit() {
    final Station? station = _station;
    if (station == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先选择车站')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StationBoardResultPage(station: station),
      ),
    );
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
                const QueryPageHeader(title: '车站大屏'),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: _buildForm(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            '查询车站',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 6),
          QueryField(
            text: _station?.name ?? '选择车站',
            icon: Icons.train,
            onTap: _pickStation,
          ),
          const SizedBox(height: 10),
          const Text(
            '将显示当前车站正在检票、未检票、停止检票和已发车的车次。',
            style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 46,
            child: ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.instance.themeColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('查看大屏'),
            ),
          ),
        ],
      ),
    );
  }
}

enum _BoardStatus { checking, waiting, stopped, departed }

class StationBoardResultPage extends StatefulWidget {
  const StationBoardResultPage({super.key, required this.station});

  final Station station;

  @override
  State<StationBoardResultPage> createState() => _StationBoardResultPageState();
}

class _StationBoardResultPageState extends State<StationBoardResultPage> {
  bool _loading = true;
  String? _error;
  Map<_BoardStatus, List<StationTrain>> _groups = <_BoardStatus, List<StationTrain>>{};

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
      final DateTime now = DateTime.now();
      final List<StationTrain> all = await StationDynamicApi.queryStationTrains(
        stationCode: widget.station.code,
        date: now,
      );
      final String today = yyyymmdd(now);
      final Map<_BoardStatus, List<StationTrain>> groups =
          <_BoardStatus, List<StationTrain>>{
        _BoardStatus.checking: <StationTrain>[],
        _BoardStatus.waiting: <StationTrain>[],
        _BoardStatus.stopped: <StationTrain>[],
        _BoardStatus.departed: <StationTrain>[],
      };
      for (final StationTrain train in all) {
        if (train.stationDate != today) {
          continue;
        }
        groups[_statusOf(train, now)]!.add(train);
      }
      for (final List<StationTrain> list in groups.values) {
        list.sort((StationTrain a, StationTrain b) =>
            a.startTime.compareTo(b.startTime));
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _groups = groups;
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

  _BoardStatus _statusOf(StationTrain train, DateTime now) {
    final DateTime? departure = _departureTime(train);
    if (departure == null || departure.isBefore(now)) {
      return _BoardStatus.departed;
    }
    final int minutes = departure.difference(now).inMinutes;
    if (minutes <= 5) {
      return _BoardStatus.stopped;
    }
    if (minutes <= 30) {
      return _BoardStatus.checking;
    }
    return _BoardStatus.waiting;
  }

  DateTime? _departureTime(StationTrain train) {
    final DateTime? day = parseYmd(train.stationDate);
    if (day == null) {
      return null;
    }
    final String hm = train.startTime.isNotEmpty ? train.startTime : train.arriveTime;
    final List<String> parts = hm.split(':');
    if (parts.length != 2) {
      return null;
    }
    final int? hour = int.tryParse(parts[0]);
    final int? minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return null;
    }
    return DateTime(day.year, day.month, day.day, hour, minute);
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
                  title: '${widget.station.name} 大屏',
                  subtitle: formatQueryDate(DateTime.now()),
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
            Text('正在获取车站大屏…', style: TextStyle(color: Color(0xFF6B7280))),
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

    final bool empty = _groups.values.every((List<StationTrain> list) => list.isEmpty);
    if (empty) {
      return const Center(
        child: Text(
          '当前车站暂无今日车次信息',
          style: TextStyle(color: Color(0xFF6B7280)),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        _section('正在检票', _BoardStatus.checking),
        _section('未检票', _BoardStatus.waiting),
        _section('停止检票', _BoardStatus.stopped),
        _section('已发车', _BoardStatus.departed),
      ],
    );
  }

  Widget _section(String title, _BoardStatus status) {
    final List<StationTrain> list = _groups[status] ?? const <StationTrain>[];
    if (list.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
          child: Text(
            '$title（${list.length}）',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF374151),
            ),
          ),
        ),
        ...list.map(_buildRow),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _buildRow(StationTrain train) {
    final TrainStyle style = TrainStyle.of(train.trainCode);
    final String? typeLabel = trainTypeLabel(train.trainCode);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Text(
            train.trainCode,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          if (typeLabel != null) ...<Widget>[
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                typeLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF4B5563),
                ),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${train.startStation} → ${train.endStation}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF6B7280),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            train.startTime,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1F2937),
            ),
          ),
        ],
      ),
    );
  }
}
