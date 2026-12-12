import 'package:catcola/data/ticket_store.dart';
import 'package:catcola/draw_surf/app_main.dart';
import 'package:catcola/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 恢复上次保存的 12306 登录 Cookie（若未失效则无需再次登录）。
  await TicketStore.instance.restoreSession();
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '可乐喵',
      // 强制使用简体中文，使日期选择器等 Material 组件显示中文。
      locale: const Locale('zh', 'CN'),
      supportedLocales: const <Locale>[
        Locale('zh', 'CN'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: AnimatedBuilder(
        animation: AppTheme.instance,
        builder: (BuildContext context, Widget? child) {
          return Scaffold(body: App_main());
        },
      ),
    );
  }
}
