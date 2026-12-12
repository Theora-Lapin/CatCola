import 'package:catcola/data/station.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/query_grid.dart';
import 'package:catcola/draw_surf/settings_page.dart';
import 'package:catcola/draw_surf/station_input.dart';
import 'package:catcola/draw_surf/ticket_module.dart';
import 'package:catcola/draw_surf/train_list_page.dart';
import 'package:catcola/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
//________________________________________________________________________
//搜索Block
class SearchBlock extends StatefulWidget {
  const SearchBlock({super.key});

  @override
  State<SearchBlock> createState() => _SearchBlockState();
}
// 右下角背景图片统一由 station_input.dart 中的 SearchBlockBG 提供。

class _SearchBlockState extends State<SearchBlock> {
  Station? _departure;
  Station? _arrival;
  DateTime? _selectedDate;

  // 打开车站输入联想界面，选择出发地 / 到达地
  Future<void> _pickStation({required bool isDeparture}) async {
    final Station? result = await showStationInput(
      context,
      title: isDeparture ? '选择出发地' : '选择到达地',
    );
    if (result != null && mounted) {
      setState(() {
        if (isDeparture) {
          _departure = result;
        } else {
          _arrival = result;
        }
      });
    }
  }

  // 选择日期
  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  // 发送余票查询并打开结果页
  void _onQuery() {
    final Station? from = _departure;
    final Station? to = _arrival;
    final DateTime? date = _selectedDate;
    if (from == null || to == null || date == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先选择出发地、到达地和出发日期')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            TrainListPage(from: from, to: to, date: date),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          padding: const EdgeInsets.all(20),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            children: [
              // 右下角背景图片
              Positioned(
                right: -8,
                bottom: -8,
                child: SearchBlockBG(),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 标题行：站To站查询（左对齐，与其余各行对齐）
                  const Text(
                    '站To站查询',
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 第一行：出发地 / 到达地
                  Row(
                    children: [
                      Expanded(child: _placeButton(isDeparture: true)),
                      const SizedBox(width: 12),
                      Expanded(child: _placeButton(isDeparture: false)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 第二行：日期选择器
                  _dateField(),
                  const SizedBox(height: 16),
                  // 第三行：确认按钮
                  _confirmButton(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 出发地 / 到达地按钮（圆角、透明背景）
  Widget _placeButton({required bool isDeparture}) {
    final String label = isDeparture
        ? (_departure?.name ?? '出发地')
        : (_arrival?.name ?? '到达地');
    final bool selected = isDeparture ? _departure != null : _arrival != null;
    return OutlinedButton(
      onPressed: () => _pickStation(isDeparture: isDeparture),
      style: OutlinedButton.styleFrom(
        foregroundColor:
            selected ? const Color(0xFF2E7CF6) : const Color(0xFF333333),
        side: BorderSide(
          color: selected ? const Color(0xFF2E7CF6) : const Color(0xFFE0E0E0),
        ),
        backgroundColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  // 日期选择器（圆角、透明背景）
  Widget _dateField() {
    final String dateText = _selectedDate == null
        ? '选择日期'
        : '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}';
    return InkWell(
      onTap: _pickDate,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0x0D000000),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE0E0E0)),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, size: 18, color: Color(0xFF999999)),
            const SizedBox(width: 8),
            Text(
              dateText,
              style: TextStyle(
                color: _selectedDate == null
                    ? const Color(0xFF999999)
                    : const Color(0xFF333333),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 查询按钮（圆角）
  Widget _confirmButton() {
    return ElevatedButton(
      onPressed: _onQuery,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.instance.themeColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: const Text('查询'),
    );
  }
}

//________________________________________________________________________
//主页面
class App_main extends StatefulWidget {
  const App_main({super.key});

  @override
  State<App_main> createState() => _App_mainState();
}

class _App_mainState extends State<App_main> {
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: Background()),
        // 全面屏下避开状态栏，并将内容略微下移，便于操作。
        SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 设置入口
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: '设置',
                      icon: Icon(
                        Icons.settings,
                        color: AppTheme.instance.themeColor,
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsPage(),
                        ),
                      ),
                    ),
                  ),
                ),
                SearchBlock(),
                // 票夹标题行
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '我的票夹',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // 查询组件下方：票夹模块
                TicketModule(),
                const SizedBox(height: 16),
                // 四宫格查询入口
                QueryGrid(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}