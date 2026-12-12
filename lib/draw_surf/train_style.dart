import 'package:material_ui/material_ui.dart';

/// 车次前缀对应的卡片样式（背景色 + 右下角图片）。
class TrainStyle {
  const TrainStyle(this.background, this.imageAsset);

  final Color background;
  final String? imageAsset;

  static TrainStyle of(String trainCode) {
    final String prefix = trainCode.isEmpty
        ? ''
        : trainCode.substring(0, 1).toUpperCase();
    if (prefix == 'X' || prefix == 'G' || prefix == 'T' || prefix == 'K') {
      return const TrainStyle(
        Color.fromRGBO(173, 216, 230, 0.4),
        'assets/Picon1.png',
      );
    } else if (prefix == 'D' || prefix == 'C' || prefix == 'S') {
      return const TrainStyle(
        Color.fromRGBO(152, 223, 138, 0.4),
        'assets/Picon4.png',
      );
    } else if (prefix == 'N' || prefix == 'V' || prefix == 'Y') {
      return const TrainStyle(
        Color.fromRGBO(255, 160, 160, 0.4),
        'assets/Picon2.png',
      );
    } else if (prefix == 'Z') {
      return const TrainStyle(
        Color.fromRGBO(255, 160, 160, 0.4),
        'assets/Picon3.png',
      );
    }
    return const TrainStyle(
      Color.fromRGBO(200, 200, 200, 0.4),
      null,
    );
  }
}

/// 车次前缀对应的车型文字（小字显示在车次号旁）。
String? trainTypeLabel(String trainCode) {
  final String prefix = trainCode.isEmpty
      ? ''
      : trainCode.substring(0, 1).toUpperCase();
  switch (prefix) {
    case 'X':
    case 'G':
      return '复兴号';
    case 'T':
    case 'K':
      return '高速动车组';
    case 'D':
      return '动力集中动车组';
    case 'C':
    case 'S':
      return '城际、市郊';
    case 'Z':
      return '新空调直快';
    case 'N':
      return '新空调特快';
    case 'V':
      return '新空调普(快)客';
    default:
      return null;
  }
}
