import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// 全局应用设置：主题色、帧率、12306 API 主机、图片主题目录。
class AppTheme extends ChangeNotifier {
  AppTheme._();

  static final AppTheme instance = AppTheme._();

  Color _themeColor = const Color(0xFF2E7CF6);
  int _frameRate = 60;
  String _apiHost = 'kyfw.12306.cn';
  Directory? _imageThemeDir;
  String? _imageThemeName;

  Color get themeColor => _themeColor;
  int get frameRate => _frameRate;
  String get apiHost => _apiHost;
  Directory? get imageThemeDir => _imageThemeDir;
  String? get imageThemeName => _imageThemeName;

  void setThemeColor(Color color) {
    _themeColor = color;
    notifyListeners();
  }

  void setFrameRate(int rate) {
    _frameRate = rate;
    notifyListeners();
  }

  void setApiHost(String host) {
    final String value = host.trim();
    if (value.isEmpty) {
      return;
    }
    _apiHost = value;
    notifyListeners();
  }

  void setImageTheme(Directory? dir, String? name) {
    _imageThemeDir = dir;
    _imageThemeName = name;
    notifyListeners();
  }
}
