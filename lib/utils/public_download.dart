import 'dart:io';

import 'package:flutter/services.dart';

/// Android 公共下载目录写入（MediaStore）。
///
/// Android 10+ 无需存储权限，文件会出现在「下载/qinglong/」；
/// 低版本或通道不可用时返回 null，由调用方回退旧路径。
class PublicDownload {
  static const MethodChannel _channel = MethodChannel('qinglong_app/storage');

  static Future<String?> save(
    String fileName,
    String content, {
    String subDir = 'qinglong',
  }) async {
    if (!Platform.isAndroid) {
      return null;
    }
    try {
      return await _channel.invokeMethod<String>('saveToDownloads', {
        'fileName': fileName,
        'content': content,
        'subDir': subDir,
      });
    } on MissingPluginException {
      return null;
    }
  }
}
