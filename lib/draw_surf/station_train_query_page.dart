import 'package:catcola/data/station.dart';
import 'package:catcola/data/station_dynamic_api.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/station_input.dart';
import 'package:catcola/draw_surf/train_stops_page.dart';
import 'package:catcola/draw_surf/train_style.dart';
import 'package:catcola/theme/app_theme.dart';
import 'package:catcola/theme/image_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 车站车次查询：输入日期与车站，进入该车站的车次列表。
class StationTrainQueryPage extends StatefulWidget {
  const StationTrainQueryPage({super.key});

  @override
  State<StationTrainQueryPage> createState() => _StationTrainQueryPageState();
}

class _StationTrainQueryPageState extends State<StationTrainQueryPage> {
  DateTime? _date;
  Station? _station;

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _pickStation() async {
    final Station? station =
        await showStationInput(context, title: '选择查询车站');
    if (station != null) {
      setState(() => _station = station);
    }
  }

  void _submit() {
    final DateTime date = _date ?? DateTime.now();
    final Station? station = _station;
    if (station == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先选择查询车站')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StationTrainListPage(station: station, date: date),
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
                _PageHeader(title: '车站车次查询'),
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
            '查询日期',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 6),
          _field(
            text: _date == null ? '选择日期' : _formatDate(_date!),
            icon: Icons.calendar_today,
            onTap: _pickDate,
          ),
          const SizedBox(height: 16),
          const Text(
            '查询车站',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 6),
          _field(
            text: _station?.name ?? '选择车站',
            icon: Icons.train,
            onTap: _pickStation,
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
              child: const Text('查询'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field({
    required String text,
    required IconData icon,
    required void Function() onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0x0D000000),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE0E0E0)),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: const Color(0xFF999999)),
            const SizedBox(width: 8),
            Text(text),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}

/// 某车站某天的车次列表。
class StationTrainListPage extends StatefulWidget {
  const StationTrainListPage({
    super.key,
    required this.station,
    required this.date,
  });

  final Station station;
  final DateTime date;

  @override
  State<StationTrainListPage> createState() => _StationTrainListPageState();
}

class _StationTrainListPageState extends State<StationTrainListPage> {
  bool _loading = true;
  String? _error;
  List<StationTrain> _trains = const <StationTrain>[];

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
      final List<StationTrain> all = await StationDynamicApi.queryStationTrains(
        stationCode: widget.station.code,
        date: widget.date,
      );
      final String dateKey = _yyyymmdd(widget.date);
      final List<StationTrain> filtered = all
          .where((StationTrain train) => train.stationDate == dateKey)
          .toList();
      if (!mounted) {
        return;
      }
      setState(() {
        _trains = filtered;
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
                _PageHeader(
                  title: '${widget.station.name} 车次',
                  subtitle: _loading
                      ? _formatDate(widget.date)
                      : '${_formatDate(widget.date)} · 共 ${_trains.length} 趟',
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
            Text('正在查询车次…', style: TextStyle(color: Color(0xFF6B7280))),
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
    if (_trains.isEmpty) {
      return const Center(
        child: Text(
          '该车站当天暂无车次',
          style: TextStyle(color: Color(0xFF6B7280)),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: _trains.length,
      itemBuilder: (BuildContext context, int index) {
        return _StationTrainCard(train: _trains[index], date: widget.date);
      },
    );
  }
}

class _StationTrainCard extends StatelessWidget {
  const _StationTrainCard({required this.train, required this.date});

  final StationTrain train;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final TrainStyle style = TrainStyle.of(train.trainCode);
    final String? typeLabel = trainTypeLabel(train.trainCode);
    return GestureDetector(
      onTap: () {
        final DateTime startDate = _parseYmd(train.startTrainDate) ?? date;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                TrainStopsPage(trainCode: train.trainCode, date: startDate),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: style.background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: <Widget>[
            if (style.imageAsset != null)
              Positioned(
                right: -6,
                bottom: -6,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.5,
                    child: Image(
                      image: appImage(style.imageAsset!),
                      width: 84,
                      height: 84,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Text(
                              train.trainCode,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                            if (typeLabel != null) ...<Widget>[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0x99FFFFFF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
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
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _timeColumn('到达', train.arriveTimeDisplay),
                      const SizedBox(width: 12),
                      _timeColumn('出发', train.startTime),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${train.startStation} → ${train.endStation}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      ),
                      if (train.trainClass.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 8),
                        Text(
                          train.trainClass,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF9CA3AF),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timeColumn(String label, String value) {
    return SizedBox(
      width: 78,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
        ],
      ),
    );
  }
}

/// 简易页面标题栏（返回 + 标题 + 可选副标题）。
class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 4),
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
            color: const Color(0xFF1F2937),
            tooltip: '返回',
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2937),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF6B7280),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _yyyymmdd(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';
}

DateTime? _parseYmd(String value) {
  if (value.length != 8) {
    return null;
  }
  final int? year = int.tryParse(value.substring(0, 4));
  final int? month = int.tryParse(value.substring(4, 6));
  final int? day = int.tryParse(value.substring(6, 8));
  if (year == null || month == null || day == null) {
    return null;
  }
  return DateTime(year, month, day);
}

String _formatDate(DateTime date) {
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
