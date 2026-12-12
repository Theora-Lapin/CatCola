import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app_theme.dart';

/// 解析图片：若已导入图片主题且目录中存在同名文件，则优先使用主题图片，
/// 否则回退到内置 assets。
ImageProvider appImage(String assetPath) {
  final Directory? dir = AppTheme.instance.imageThemeDir;
  if (dir != null) {
    final File file = File('${dir.path}/${assetPath.split('/').last}');
    if (file.existsSync()) {
      return FileImage(file);
    }
  }
  return AssetImage(assetPath);
}

/// 导入图片主题 ZIP（直接读取字节，兼容 Android 的 content:// 文件选择结果）。
Future<String> importImageThemeZipBytes(Uint8List bytes, String zipName) async {
  if (bytes.isEmpty) {
    throw Exception('ZIP 文件为空');
  }
  final Directory support = await getApplicationSupportDirectory();
  final Directory themesDir = Directory('${support.path}/themes');
  await themesDir.create(recursive: true);

  // 每次导入使用唯一目录：FileImage 的缓存键包含路径，路径变化后界面才会
  // 真正重新加载新图片。
  final List<FileSystemEntity> entries = await themesDir.list().toList();
  for (final FileSystemEntity entity in entries) {
    if (entity is Directory && entity.path.contains('active')) {
      try {
        await entity.delete(recursive: true);
      } catch (_) {
        // 忽略旧目录清理失败。
      }
    }
  }
  final Directory target = Directory(
    '${themesDir.path}/active_${DateTime.now().millisecondsSinceEpoch}',
  );
  await target.create(recursive: true);

  final Archive archive = ZipDecoder().decodeBytes(bytes, verify: true);
  int count = 0;
  for (final ArchiveFile file in archive) {
    if (!file.isFile) {
      continue;
    }
    final String name = file.name.split('/').last;
    if (name.isEmpty || name.startsWith('.')) {
      continue;
    }
    final File out = File('${target.path}/$name');
    await out.writeAsBytes(file.content as List<int>);
    count++;
  }
  if (count == 0) {
    throw Exception('ZIP 中没有可用的图片文件');
  }

  // 清空图片缓存，避免同名文件仍显示旧图片。
  PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();

  final String themeName = zipName.trim().isEmpty ? '自定义主题' : zipName;
  AppTheme.instance.setImageTheme(target, themeName);
  return themeName;
}
