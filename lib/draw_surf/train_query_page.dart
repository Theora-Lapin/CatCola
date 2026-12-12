import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/query_common.dart';
import 'package:catcola/draw_surf/train_stops_page.dart';
import 'package:catcola/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// 车次查询：输入车次与日期，进入该车次的经停站页面。
class TrainQueryPage extends StatefulWidget {
  const TrainQueryPage({super.key});

  @override
  State<TrainQueryPage> createState() => _TrainQueryPageState();
}

class _TrainQueryPageState extends State<TrainQueryPage> {
  final TextEditingController _controller = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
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
        builder: (_) => TrainStopsPage(trainCode: trainCode, date: _date),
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
                const QueryPageHeader(title: '车次查询'),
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
          const SizedBox(height: 16),
          const Text(
            '查询日期',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 6),
          QueryField(
            text: formatQueryDate(_date),
            icon: Icons.calendar_today,
            onTap: _pickDate,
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
