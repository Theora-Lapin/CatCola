import 'package:catcola/data/ticket_store.dart';
import 'package:catcola/data/train.dart';
import 'package:catcola/data/train_api.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/login_page.dart';
import 'package:catcola/draw_surf/purchase_web_view_page.dart';
import 'package:catcola/draw_surf/query_common.dart';
import 'package:catcola/draw_surf/train_detail_page.dart';
import 'package:catcola/draw_surf/train_style.dart';
import 'package:catcola/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 购票页：选择席别、提交订单，并跳转 12306 官方页面完成后续步骤。
class TicketPurchasePage extends StatefulWidget {
  const TicketPurchasePage({super.key, required this.train});

  final Train train;

  @override
  State<TicketPurchasePage> createState() => _TicketPurchasePageState();
}

class _TicketPurchasePageState extends State<TicketPurchasePage> {
  String? _selectedSeat;
  Map<String, String> _prices = const <String, String>{};

  Train get train => widget.train;

  @override
  void initState() {
    super.initState();
    if (train.seats.isNotEmpty) {
      _selectedSeat = train.seats.keys.first;
    }
    _loadPrices();
  }

  Future<void> _loadPrices() async {
    try {
      final Map<String, String> prices =
          await TrainApi.queryTicketPrice(train);
      if (mounted) {
        setState(() => _prices = prices);
      }
    } catch (_) {
      // 票价加载失败不影响购票流程。
    }
  }

  String _priceSuffix(String label) {
    final String? price = seatPrice(_prices, label);
    return price == null ? '' : ' $price';
  }

  Future<void> _submit() async {
    if (train.secretStr.isEmpty) {
      _showMessage('该车次暂不可购票');
      return;
    }
    if (_selectedSeat == null) {
      _showMessage('请选择席别');
      return;
    }
    if (!TicketStore.instance.isLoggedIn) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      );
      return;
    }
    // 查询、提交订单、确认都在 WebView 的同一 12306 会话内完成，
    // 避免原生请求与 WebView 会话不一致导致官方页显示“系统忙”。
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PurchaseWebViewPage(train: train),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
                const QueryPageHeader(title: '购票'),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildTrainCard(context),
                        const SizedBox(height: 12),
                        _buildSeatCard(),
                        const SizedBox(height: 12),
                        _buildNotice(),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.instance.themeColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              _selectedSeat == null
                                  ? '请选择席别'
                                  : '提交订单（$_selectedSeat${_priceSuffix(_selectedSeat!)}）',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrainCard(BuildContext context) {
    final TrainStyle style = TrainStyle.of(train.trainCode);
    final String? typeLabel = trainTypeLabel(train.trainCode);
    final DateTime? date = parseYmd(train.startDate);
    final String dateText =
        date == null ? train.startDate : formatQueryDate(date);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              // 点击车次号进入车次详情页
              GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TrainDetailPage(train: train),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Text(
                      train.trainCode,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1F2937),
                        decoration: TextDecoration.underline,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: Color(0xFF6B7280),
                    ),
                  ],
                ),
              ),
              if (typeLabel != null) ...<Widget>[
                const SizedBox(width: 6),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
              const Spacer(),
              Text(
                dateText,
                style:
                    const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _station(
                  label: '出发',
                  name: train.fromName,
                  time: train.startTime,
                ),
              ),
              const Icon(
                Icons.arrow_forward,
                size: 16,
                color: Color(0xFF9CA3AF),
              ),
              Expanded(
                child: _station(
                  label: '到达',
                  name: train.toName,
                  time: train.arriveTimeDisplay,
                  alignEnd: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '历时 ${train.duration}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
          ),
        ],
      ),
    );
  }

  Widget _station({
    required String label,
    required String name,
    required String time,
    bool alignEnd = false,
  }) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
        ),
        const SizedBox(height: 2),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: alignEnd ? TextAlign.right : TextAlign.left,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          time,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
        ),
      ],
    );
  }

  Widget _buildSeatCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '选择席别',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF374151),
            ),
          ),
          const SizedBox(height: 10),
          if (train.seats.isEmpty)
            const Text(
              '暂无余票信息',
              style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: train.seats.entries
                  .map((MapEntry<String, String> entry) {
                final bool selected = _selectedSeat == entry.key;
                return GestureDetector(
                  onTap: () => setState(() => _selectedSeat = entry.key),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppTheme.instance.themeColor.withAlpha(38)
                          : const Color(0x0D000000),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected
                            ? AppTheme.instance.themeColor
                            : Colors.transparent,
                      ),
                    ),
                    child: Text(
                      '${entry.key} ${entry.value}${_priceSuffix(entry.key)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? AppTheme.instance.themeColor
                            : const Color(0xFF374151),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0x0D000000),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        '点击“提交订单”后，应用会调用 12306 提交当前车次、日期与区间的购票请求，'
        '并跳转至 12306 官方订单确认页完成乘车人、具体坐席与支付。'
        '本应用不对购票结果负责。',
        style: TextStyle(fontSize: 12, color: Color(0xFF6B7280), height: 1.5),
      ),
    );
  }
}
