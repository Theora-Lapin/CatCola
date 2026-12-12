import 'package:catcola/data/station_dynamic_api.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/query_common.dart';
import 'package:catcola/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 正晚点查询：输入车次，显示该车次今日各站的正晚点情况。
class PunctualityPage extends StatefulWidget {
  const PunctualityPage({super.key});

  @override
  State<PunctualityPage> createState() => _PunctualityPageState();
}

class _PunctualityPageState extends State<PunctualityPage> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String trainCode = _controller.text.trim().toUpperCase();
    if (trainCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入查询车次，例如 G1')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PunctualityResultPage(trainCode: trainCode),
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
                const QueryPageHeader(title: '正晚点查询'),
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
            '查询车次',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _controller,
            decoration: queryInputDecoration('请输入车次，例如 G1'),
          ),
          const SizedBox(height: 10),
          const Text(
            '正晚点信息来自 12306 实时数据，仅供参考，准确信息以车站公告为准。',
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
              child: const Text('查询'),
            ),
          ),
        ],
      ),
    );
  }
}

class PunctualityResultPage extends StatefulWidget {
  const PunctualityResultPage({super.key, required this.trainCode});

  final String trainCode;

  @override
  State<PunctualityResultPage> createState() => _PunctualityResultPageState();
}

class _PunctualityResultPageState extends State<PunctualityResultPage> {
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
      final TrainStopsResult result = await StationDynamicApi.queryTrainStops(
        trainCode: widget.trainCode,
        date: DateTime.now(),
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
                  title: '${widget.trainCode} 正晚点',
                  subtitle: '仅供参考，以车站公告为准',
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
            Text('正在查询正晚点…', style: TextStyle(color: Color(0xFF6B7280))),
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
          '未查询到该车次今日运行信息',
          style: TextStyle(color: Color(0xFF6B7280)),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: result.stops.length,
      itemBuilder: (BuildContext context, int index) {
        return _buildRow(result.stops[index]);
      },
    );
  }

  Widget _buildRow(TrainStop stop) {
    final bool delayed = stop.delayMinutes > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  stop.stationName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2937),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '到达 ${stop.arriveTimeDisplay}    出发 ${stop.startTimeDisplay}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: delayed
                  ? const Color(0x1AEF4444)
                  : const Color(0x1A22C55E),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              stop.delayDisplay,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: delayed
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF16A34A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
