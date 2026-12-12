import 'dart:typed_data';

import 'package:catcola/data/station_dynamic_api.dart';
import 'package:catcola/data/ticket_store.dart';
import 'package:catcola/draw_surf/back_round.dart';
import 'package:catcola/draw_surf/login_page.dart';
import 'package:catcola/draw_surf/query_common.dart';
import 'package:catcola/draw_surf/ticket_wallet_page.dart';
import 'package:catcola/theme/app_theme.dart';
import 'package:catcola/theme/image_theme.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

/// 设置页：应用主题、API 与账户、关于。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _checkingApi = false;
  String? _apiResult;

  Future<void> _importTheme() async {
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: <String>['zip'],
      );
      if (file == null) {
        return;
      }
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) {
          _showMessage('读取 ZIP 失败：文件为空');
        }
        return;
      }
      final String name = await importImageThemeZipBytes(bytes, file.name);
      if (!mounted) {
        return;
      }
      _showMessage('图片主题已应用：$name');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showMessage('导入失败：$error');
    }
  }

  void _selectThemeColor() {
    const List<Color> colors = <Color>[
      Color(0xFF2E7CF6),
      Color(0xFF16A34A),
      Color(0xFF9333EA),
      Color(0xFFF59E0B),
      Color(0xFFEF4444),
      Color(0xFF0D9488),
      Color(0xFFDB2777),
    ];
    showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('选择主题色'),
          content: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: colors.map((Color color) {
              final bool selected =
                  AppTheme.instance.themeColor.toARGB32() ==
                      color.toARGB32();
              return GestureDetector(
                onTap: () {
                  AppTheme.instance.setThemeColor(color);
                  Navigator.pop(context);
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? Colors.black : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  void _selectFrameRate() {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          title: const Text('应用帧率'),
          children: <int>[60, 90, 120].map((int rate) {
            return SimpleDialogOption(
              onPressed: () {
                AppTheme.instance.setFrameRate(rate);
                Navigator.pop(context);
              },
              child: Text('$rate FPS'),
            );
          }).toList(),
        );
      },
    );
  }

  void _editApiHost() {
    final TextEditingController controller =
        TextEditingController(text: AppTheme.instance.apiHost);
    showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('更改 12306 API'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                '不建议修改，错误的地址会导致查询失败。',
                style: TextStyle(fontSize: 12, color: Color(0xFFEF4444)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                decoration: queryInputDecoration('例如 kyfw.12306.cn'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () {
                AppTheme.instance.setApiHost(controller.text);
                Navigator.pop(context);
              },
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _checkApi() async {
    setState(() {
      _checkingApi = true;
      _apiResult = null;
    });
    try {
      final List<StationTrain> trains =
          await StationDynamicApi.queryStationTrains(
        stationCode: 'SHH',
        date: DateTime.now(),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _apiResult = '可用（上海站返回 ${trains.length} 条车次数据）';
        _checkingApi = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _apiResult = '不可用：$error';
        _checkingApi = false;
      });
    }
  }

  void _manageAccount() {
    final bool loggedIn = TicketStore.instance.isLoggedIn;
    if (loggedIn) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const TicketWalletPage()),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      );
    }
  }

  void _showMessage(String message) {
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
            child: AnimatedBuilder(
              animation: AppTheme.instance,
              builder: (BuildContext context, Widget? child) {
                return Column(
                  children: <Widget>[
                    const QueryPageHeader(title: '设置'),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: <Widget>[
                          _section('应用主题', <Widget>[
                            _tile(
                              icon: Icons.image,
                              title: '引入图片主题 ZIP 文件',
                              subtitle: AppTheme.instance.imageThemeName ??
                                  '当前使用内置图片',
                              onTap: _importTheme,
                            ),
                            _tile(
                              icon: Icons.palette,
                              title: '选择主题色',
                              trailing: _colorDot(AppTheme.instance.themeColor),
                              onTap: _selectThemeColor,
                            ),
                            _tile(
                              icon: Icons.speed,
                              title: '应用帧率',
                              subtitle: '${AppTheme.instance.frameRate} FPS',
                              onTap: _selectFrameRate,
                            ),
                          ]),
                          const SizedBox(height: 12),
                          _section('API 与账户设置', <Widget>[
                            _tile(
                              icon: Icons.dns,
                              title: '更改 12306 API（不建议）',
                              subtitle: AppTheme.instance.apiHost,
                              onTap: _editApiHost,
                            ),
                            _tile(
                              icon: Icons.account_circle,
                              title: '管理 12306 账户',
                              subtitle: TicketStore.instance.isLoggedIn
                                  ? (TicketStore.instance.sessionExpired
                                      ? '登录已过期，请重新登录'
                                      : '已登录')
                                  : '未登录',
                              onTap: _manageAccount,
                            ),
                            if (TicketStore.instance.isLoggedIn)
                              _tile(
                                icon: Icons.logout,
                                title: '退出登录',
                                onTap: () {
                                  TicketStore.instance.logout();
                                  setState(() {});
                                },
                              ),
                            _tile(
                              icon: Icons.network_check,
                              title: '检验 API 可用性',
                              subtitle: _checkingApi
                                  ? '正在检验…'
                                  : (_apiResult ?? '点击检验'),
                              onTap: _checkingApi ? null : _checkApi,
                            ),
                          ]),
                          const SizedBox(height: 12),
                          _aboutSection(context),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF374151),
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _tile({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    void Function()? onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.instance.themeColor),
      title: Text(title, style: const TextStyle(fontSize: 14)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
            ),
      trailing: trailing ??
          const Icon(Icons.chevron_right, color: Color(0xFF9CA3AF)),
      onTap: onTap,
    );
  }

  Widget _colorDot(Color color) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _aboutSection(BuildContext context) {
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
            '关于',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF374151),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 26,
                backgroundImage: appImage('assets/head.png'),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'CatCola - 个性化中国铁道客户端',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '版本 1.4.72_BLTS(KafuuVII)',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.instance.themeColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            '项目仓库',
            style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
          ),
          const SizedBox(height: 4),
          const SelectableText(
            'https://github.com/Theora-Lapin/CatCola',
            style: TextStyle(fontSize: 13, color: Color(0xFF2E7CF6)),
          ),
          const SizedBox(height: 14),
          const Text(
            '开发者/许可证声明',
            style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
          ),
          const SizedBox(height: 4),
          const Text(
            '  开发者：Theora Lapin\n\n  许可证：使用MIT license。本软件准许并欢迎 Clone 或 Fork。\n\n  免责声明：本软件仅供学习和研究使用，禁止用于任何商业用途。使用本软件所产生的任何后果与开发者无关。\n\n  本软件与中国铁路总公司无关，亦非其官方客户端。\n\n  提交创意、issue请访问GitHub仓库，或联系QQ：3573396483。',
            style: TextStyle(fontSize: 13, color: Color(0xFF4B5563)),
          ),
        ],
      ),
    );
  }
}
