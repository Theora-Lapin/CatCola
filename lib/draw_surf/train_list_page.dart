import 'package:catcola/data/station.dart';
import 'package:catcola/data/train.dart';
import 'package:catcola/data/train_api.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/ticket_purchase_page.dart';
import 'package:catcola/draw_surf/train_style.dart';
import 'package:catcola/theme/image_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 余票查询结果页：底部展示出发站 / 到达站 / 出发日期，中间自上而下排列车次卡片。
class TrainListPage extends StatefulWidget {
  const TrainListPage({
    super.key,
    required this.from,
    required this.to,
    required this.date,
  });

  final Station from;
  final Station to;
  final DateTime date;

  @override
  State<TrainListPage> createState() => _TrainListPageState();
}

class _TrainListPageState extends State<TrainListPage> {
  bool _loading = true;
  String? _error;
  List<Train> _trains = const <Train>[];
  final Map<String, Map<String, String>> _prices =
      <String, Map<String, String>>{};

  @override
  void initState() {
    super.initState();
    _query();
  }

  Future<void> _query() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final TrainQueryResult result = await TrainApi.query(
        fromCode: widget.from.code,
        toCode: widget.to.code,
        date: widget.date,
      );
      if (!mounted) {
        return;
      }
      await _loadPrices(result.trains);
      if (!mounted) {
        return;
      }
      setState(() {
        _trains = result.trains;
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

  /// 在展示列表前并发查询票价（限制并发数），保证列表建立时已带价格，
  /// 避免滚动时因价格陆续到达导致控件高度变化。
  Future<void> _loadPrices(List<Train> trains) async {
    if (trains.isEmpty) {
      return;
    }
    const int concurrency = 6;
    int index = 0;
    Future<void> worker() async {
      while (true) {
        final int current = index++;
        if (current >= trains.length) {
          return;
        }
        final Train train = trains[current];
        try {
          final Map<String, String> prices =
              await TrainApi.queryTicketPrice(train);
          _prices[train.trainNo] = prices;
        } catch (_) {
          // 忽略单个车次票价失败。
        }
      }
    }

    final int workers =
        trains.length < concurrency ? trains.length : concurrency;
    await Future.wait(List<Future<void>>.generate(workers, (_) => worker()));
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
                _buildHeader(),
                Expanded(child: _buildContent()),
                _buildBottomBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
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
          const Text(
            '查询结果',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1F2937),
            ),
          ),
          const Spacer(),
          if (_loading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text(
              '正在查询车次…',
              style: TextStyle(color: Color(0xFF6B7280)),
            ),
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
              const Icon(Icons.cloud_off, size: 40, color: Color(0xFF9CA3AF)),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: _query, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    if (_trains.isEmpty) {
      return const Center(
        child: Text(
          '未查询到符合条件的车次',
          style: TextStyle(color: Color(0xFF6B7280)),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: _trains.length,
      itemBuilder: (BuildContext context, int index) {
        final Train train = _trains[index];
        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TicketPurchasePage(train: train),
            ),
          ),
          child: _TrainCard(
            train: train,
            prices: _prices[train.trainNo] ?? const <String, String>{},
          ),
        );
      },
    );
  }

  Widget _buildBottomBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  widget.from.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2937),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: Color(0xFF9CA3AF),
                ),
              ),
              Expanded(
                child: Text(
                  widget.to.name,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2937),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              const Text(
                '出发日期',
                style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
              ),
              const SizedBox(width: 8),
              Text(
                _formatDate(widget.date),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final String year = date.year.toString().padLeft(4, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

/// 单个车次卡片。
class _TrainCard extends StatelessWidget {
  const _TrainCard({
    required this.train,
    this.prices = const <String, String>{},
  });

  final Train train;
  final Map<String, String> prices;

  @override
  Widget build(BuildContext context) {
    final TrainStyle style = TrainStyle.of(train.trainCode);
    final String? typeLabel = trainTypeLabel(train.trainCode);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: <Widget>[
          // 右下角背景图片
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
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // 车次 + 车型标签 …… 出发时间 → 到达时间（右上角标注 +1/+2）
                Row(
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
                    Text(
                      train.startTime,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    _buildArriveTime(),
                  ],
                ),
                const SizedBox(height: 6),
                // 出发站 → 到达站 …… 历时
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        train.fromName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        Icons.arrow_forward,
                        size: 12,
                        color: Color(0xFF9CA3AF),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        train.toName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '历时 ${train.duration}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildSeats(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 到达时间；若跨日，在右上角用小号字标注 +1 / +2。
  Widget _buildArriveTime() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          train.arriveTime,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
        ),
        if (train.dayOffset > 0)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text(
              '+${train.dayOffset}',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFFEF4444),
              ),
            ),
          ),
      ],
    );
  }

  String _priceSuffix(String label) {
    final String? price = seatPrice(prices, label);
    return price == null ? '' : ' $price';
  }

  Widget _buildSeats() {
    if (train.seats.isEmpty) {
      return const Text(
        '暂无余票信息',
        style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: train.seats.entries.map((MapEntry<String, String> entry) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xB3FFFFFF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${entry.key} ${entry.value}${_priceSuffix(entry.key)}',
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF374151),
            ),
          ),
        );
      }).toList(),
    );
  }
}


