import 'dart:convert';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qinglong_app/base/ql_app_bar.dart';
import 'package:qinglong_app/utils/extension.dart';

import '../../base/theme.dart';
import 'scripts/script_code_detail_page.dart';

class FileDirectoryPage extends ConsumerStatefulWidget {
  final String path;

  const FileDirectoryPage({super.key, required this.path});

  @override
  ConsumerState<FileDirectoryPage> createState() => _FileDirectoryPageState();
}

class _FileDirectoryPageState extends ConsumerState<FileDirectoryPage> {
  List<String> paths = [];

  @override
  void initState() {
    super.initState();
    readFiles();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: QlAppBar(title: "查看文件"),
      body: ListView.separated(
        itemBuilder: (context, index) {
          bool isDirectly = Directory(paths[index]).existsSync();

          return ListTile(
            onTap: () async {
              if (!mounted) {
                return;
              }
              if (isDirectly) {
                Navigator.of(context).push(
                  CupertinoPageRoute(
                    builder: (context) => FileDirectoryPage(path: paths[index]),
                  ),
                );
              } else {
                await _openTextFile(paths[index]);
              }
            },
            contentPadding: const EdgeInsets.symmetric(
              vertical: 0,
              horizontal: 15,
            ),
            trailing: !isDirectly
                ? const SizedBox.shrink()
                : Icon(
                    CupertinoIcons.right_chevron,
                    size: 16,
                    color: ref.watch(themeProvider).themeColor.descColor(),
                  ),
            title: Text(
              paths[index].replaceAll(widget.path, "").replaceAll("/", ""),
            ),
          );
        },
        itemCount: paths.length,
        separatorBuilder: (context, index) {
          return const Divider(indent: 15, height: 1);
        },
      ),
    );
  }

  /// 只预览文本文件：二进制/超大/不可读文件给出可理解提示，避免抛原始异常
  Future<void> _openTextFile(String path) async {
    try {
      final File file = File(path);
      final int length = await file.length();
      if (length > 5 * 1024 * 1024) {
        "文件过大，暂不支持预览".toast();
        return;
      }
      final List<int> bytes = await file.readAsBytes();
      String content;
      try {
        content = utf8.decode(bytes);
      } on FormatException {
        "该文件不支持预览".toast();
        return;
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).push(
        CupertinoPageRoute(
          builder: (context) => ScriptCodeDetailPage(
            title: path.replaceAll(widget.path, "").replaceAll("/", ""),
            content: content,
            absPath: path,
            canRestore: true,
          ),
        ),
      );
    } on FileSystemException {
      "文件读取失败，请检查文件是否可访问".toast();
    } catch (e) {
      debugPrint("文件读取失败: $e");
      "文件读取失败".toast();
    }
  }

  void readFiles() async {
    Stream<FileSystemEntity> fileList = Directory(widget.path).list();
    paths.clear();
    await for (FileSystemEntity fileSystemEntity in fileList) {
      paths.add(fileSystemEntity.path);
    }
    setState(() {});
  }
}
