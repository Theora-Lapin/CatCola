import 'package:catcola/theme/image_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../data/station.dart';
import '../data/station_store.dart';

/// 搜索面板右下角的装饰背景图片。
///
/// 与 [SearchBlock] 中的处理完全一致：同一张图片、同样的透明度、同样的
/// 右下角位置，用于在整个软件里保持统一的视觉风格。
class SearchBlockBG extends StatelessWidget {
  const SearchBlockBG({super.key, this.size = 140, this.opacity = 0.25});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: Image(
          image: appImage('assets/icon1.png'),
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

/// 以底部面板形式打开“车站输入 + 联想选择”界面。
///
/// 返回用户选中的 [Station]；用户取消时返回 null。
Future<Station?> showStationInput(
  BuildContext context, {
  required String title,
}) {
  return showModalBottomSheet<Station>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: StationInputPanel(title: title),
      );
    },
  );
}

/// 车站输入面板：输入车站名、全拼或简拼时实时联想，并可直接点选。
class StationInputPanel extends StatefulWidget {
  const StationInputPanel({super.key, required this.title});

  final String title;

  @override
  State<StationInputPanel> createState() => _StationInputPanelState();
}

class _StationInputPanelState extends State<StationInputPanel> {
  final TextEditingController _controller = TextEditingController();
  List<Station> _results = const <Station>[];
  bool _loading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await StationStore.instance.load();
    } catch (_) {
      _loadFailed = true;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      // 若用户已先输入，加载完成后再补一次匹配，避免出现"无结果"的假象。
      final String text = _controller.text;
      if (text.trim().isNotEmpty) {
        _results = StationStore.instance.search(text);
      }
    });
  }

  void _onChanged(String value) {
    setState(() {
      _results = StationStore.instance.search(value);
    });
  }

  void _clear() {
    _controller.clear();
    setState(() => _results = const <Station>[]);
  }

  void _select(Station station) {
    Navigator.pop(context, station);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  OutlineInputBorder _inputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double maxHeight = MediaQuery.of(context).size.height * 0.72;
    return Container(
      margin: const EdgeInsets.all(16),
      constraints: BoxConstraints(minHeight: 240, maxHeight: maxHeight),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          // 与 SearchBlock 相同的右下角背景图片
          const Positioned(right: -8, bottom: -8, child: SearchBlockBG()),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildTitleBar(context),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  onChanged: _onChanged,
                  decoration: InputDecoration(
                    hintText: '输入车站名 / 全拼 / 简拼',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _controller.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: _clear,
                            icon: const Icon(Icons.cancel, size: 18),
                            color: const Color(0xFF9CA3AF),
                            tooltip: '清空',
                          ),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0x0D000000),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: _inputBorder(const Color(0xFFE0E0E0)),
                    enabledBorder: _inputBorder(const Color(0xFFE0E0E0)),
                    focusedBorder: _inputBorder(const Color(0xFF2E7CF6)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(child: _buildResultArea()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTitleBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1F2937),
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 20),
            color: const Color(0xFF9CA3AF),
            tooltip: '关闭',
          ),
        ],
      ),
    );
  }

  Widget _buildResultArea() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (_loadFailed) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Text(
          '车站数据加载失败，请检查 assets/route_date/stations.json',
          style: TextStyle(color: Color(0xFFE53935)),
        ),
      );
    }
    if (_controller.text.trim().isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Text(
          '输入车站名、全拼或简拼，例如：\n北京 / beijing / bj',
          style: TextStyle(color: Color(0xFF9CA3AF), height: 1.6),
        ),
      );
    }
    if (_results.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Text(
          '没有找到匹配的车站',
          style: TextStyle(color: Color(0xFF9CA3AF)),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 320),
      child: ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: _results.length,
        separatorBuilder: (BuildContext context, int index) =>
            const Divider(height: 1, indent: 56),
        itemBuilder: (BuildContext context, int index) {
          final Station station = _results[index];
          return ListTile(
            dense: true,
            leading: const Icon(Icons.train, color: Color(0xFF2E7CF6)),
            title: Text(station.name),
            subtitle: Text(
              '${station.city} · ${station.pinyin}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Text(
              station.code,
              style: const TextStyle(
                color: Color(0xFF9CA3AF),
                fontSize: 12,
              ),
            ),
            onTap: () => _select(station),
          );
        },
      ),
    );
  }
}
