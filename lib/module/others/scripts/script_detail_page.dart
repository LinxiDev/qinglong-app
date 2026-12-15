import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qinglong_app/base/cupertino_sheet.dart';
import 'package:qinglong_app/base/http/http.dart';
import 'package:qinglong_app/base/ql_app_bar.dart';
import 'package:qinglong_app/base/routes.dart';
import 'package:qinglong_app/base/single_account_page.dart';
import 'package:qinglong_app/base/theme.dart';
import 'package:qinglong_app/base/ui/lazy_load_state.dart';
import 'package:qinglong_app/base/ui/loading_widget.dart';
import 'package:qinglong_app/module/task/add_task_page.dart';
import 'package:qinglong_app/module/task/task_bean.dart';
import 'package:qinglong_app/utils/extension.dart';
import 'package:path/path.dart' as p;
import 'package:qinglong_app/utils/icloud_utils.dart';
import 'package:share_plus/share_plus.dart';

import '../../../main.dart';
import '../../code_editor/codemirror/io.dart';
import '../../code_editor/editor.dart';
import '../../config/config_detail_page.dart';
import '../../home/system_bean.dart';
import 'script_history_page.dart';
import 'script_upload_page.dart';

class ScriptDetailPage extends ConsumerStatefulWidget {
  final String title;
  final String? path;

  const ScriptDetailPage({super.key, required this.title, this.path});

  @override
  ScriptDetailPageState createState() => ScriptDetailPageState();
}

class ScriptDetailPageState extends ConsumerState<ScriptDetailPage>
    with LazyLoadState<ScriptDetailPage> {
  String? content;

  List<Widget> actions = [];

  late CodeMirrorOptions options;
  EditorController? controller;

  String getLanguageType(String title) {
    return languageModeForFileName(title);
  }

  SystemBean? get _systemBean {
    try {
      return getIt<SystemBean>(
        instanceName: (SingleAccountPageState.of(context)?.index ?? 0)
            .toString(),
      );
    } catch (_) {
      return null;
    }
  }

  /// 版本未知时允许尝试，避免版本号获取失败导致入口被误禁用
  bool _supportsVersion(int minCode) {
    final SystemBean? bean = _systemBean;
    return bean == null || bean.versionCode == 0 || bean.versionCode >= minCode;
  }

  @override
  void initState() {
    options = CodeMirrorOptions(
      readOnly: true,
      mode: getLanguageType(widget.title),
    );
    super.initState();
    actions.addAll([
      CupertinoSheer(
        title: "添加到任务",
        icon: CupertinoIcons.add_circled,
        onTap: () {
          if (content == null || content!.isEmpty) {
            "未获取到脚本内容,请稍候重试".toast();
            return;
          }
          String command =
              "task ${widget.path}${(widget.path != null && widget.path!.isNotEmpty) ? p.separator : ""}${widget.title} ";
          String? cron = ScriptUploadPageState.getCronString(
            content!,
            widget.title,
          );

          Navigator.of(context).push(
            CupertinoPageRoute(
              builder: (context) => AddTaskPage(
                taskBean: TaskBean(
                  name: widget.title,
                  command: command,
                  schedule: cron,
                ),
                hideUploadFile: true,
              ),
            ),
          );
        },
      ),
      addDivider(),
      CupertinoSheer(
        title: "运行脚本",
        icon: CupertinoIcons.play_arrow_solid,
        onTap: () async {
          EasyLoading.show(status: "运行中");
          final response = await SingleAccountPageState.ofApi(context)
              .runScript(widget.title, widget.path ?? "");
          EasyLoading.dismiss();
          if (response.success) {
            "已开始运行".toast();
            if (mounted) {
              Navigator.of(context).pop(true);
            }
          } else {
            (response.message ?? "运行失败").toast();
          }
        },
      ),
      addDivider(),
      CupertinoSheer(
        title: "停止脚本",
        icon: CupertinoIcons.stop_fill,
        onTap: () async {
          final response = await SingleAccountPageState.ofApi(context)
              .stopScript(widget.title, widget.path ?? "");
          if (response.success) {
            "已发送停止指令".toast();
          } else {
            (response.message ?? "停止失败").toast();
          }
        },
      ),
      addDivider(),
      CupertinoSheer(
        title: "历史版本",
        icon: CupertinoIcons.time,
        onTap: () {
          if (!_supportsVersion(22300)) {
            "历史版本功能需要面板 v2.23 及以上版本".toast();
            return;
          }
          Navigator.of(context)
              .push(
                CupertinoPageRoute(
                  builder: (context) => ScriptHistoryPage(
                    filename: widget.title,
                    path: widget.path ?? "",
                  ),
                ),
              )
              .then((value) {
                if (value == true) {
                  loadData();
                }
              });
        },
      ),
      addDivider(),
      CupertinoSheer(
        title: "编辑",
        icon: CupertinoIcons.pencil,
        onTap: () {
          if (content == null || content!.isEmpty) {
            "未获取到脚本内容,请稍候重试".toast();
            return;
          }
          Navigator.of(context)
              .pushNamed(
                Routes.routeScriptUpdate,
                arguments: {
                  "title": widget.title,
                  "path": widget.path,
                  "content": content,
                },
              )
              .then((value) {
                if (value != null) {
                  content = value.toString();
                  controller?.setValue(content ?? "");
                  setState(() {});
                }
              });
        },
      ),
      addDivider(),
      CupertinoSheer(
        title: "重命名",
        icon: CupertinoIcons.pencil_ellipsis_rectangle,
        onTap: () async {
          if (!_supportsVersion(21602)) {
            "重命名功能需要面板 v2.16.2 及以上版本".toast();
            return;
          }
          final TextEditingController nameController = TextEditingController(
            text: widget.title,
          );
          final String? newName = await showCupertinoDialog<String>(
            context: context,
            useRootNavigator: false,
            builder: (childContext) => CupertinoAlertDialog(
              title: const Text("重命名脚本"),
              content: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CupertinoTextField(
                  controller: nameController,
                  autofocus: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
              ),
              actions: [
                CupertinoDialogAction(
                  child: const Text("取消"),
                  onPressed: () => Navigator.of(childContext).pop(),
                ),
                CupertinoDialogAction(
                  isDefaultAction: true,
                  child: const Text("保存"),
                  onPressed: () =>
                      Navigator.of(childContext)
                          .pop(nameController.text.trim()),
                ),
              ],
            ),
          );
          if (newName == null ||
              newName.isEmpty ||
              newName == widget.title ||
              !mounted) {
            return;
          }
          final response = await SingleAccountPageState.ofApi(context)
              .renameScript(widget.title, widget.path ?? "", newName);
          if (!mounted) {
            return;
          }
          if (response.success) {
            "重命名成功".toast();
            Navigator.of(context).pop(true);
          } else {
            (response.message ?? "重命名失败").toast();
          }
        },
      ),
      addDivider(),
      CupertinoSheer(
        title: "分享",
        icon: CupertinoIcons.share,
        onTap: () {
          SharePlus.instance.share(ShareParams(text: content ?? ""));
        },
      ),
      addDivider(),
      CupertinoSheer(
        title: "下载",
        icon: CupertinoIcons.cloud_download,
        onTap: () async {
          try {
            String name = "${Random().nextInt(40000)}_${widget.title}";
            final String savedPath = await FileUtil(0)
                .writeDownloadFile(name, content ?? "");
            "已保存到 $savedPath,文件名$name".toast2();
          } catch (e) {
            e.toString().toast();
          }
        },
      ),
      addDivider(),
      CupertinoSheer(
        title: "删除",
        icon: CupertinoIcons.delete,
        destructive: true,
        onTap: () async {
          HapticFeedback.mediumImpact();
          showCupertinoDialog(
            useRootNavigator: false,
            context: context,
            builder: (context1) => CupertinoAlertDialog(
              title: const Text("确认删除"),
              content: const Text("确认删除该脚本吗"),
              actions: [
                CupertinoDialogAction(
                  child: const Text(
                    "取消",
                    style: TextStyle(color: Color(0xff999999)),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
                CupertinoDialogAction(
                  child: Text(
                    "确定",
                    style: TextStyle(
                      color: ref.watch(themeProvider).primaryColor,
                    ),
                  ),
                  onPressed: () async {
                    Navigator.of(context1).pop();
                    SystemBean? systemBean;

                    try {
                      systemBean = getIt<SystemBean>(
                        instanceName:
                            (SingleAccountPageState.of(context)?.index ?? 0)
                                .toString(),
                      );
                    } catch (e) {
                      systemBean = SystemBean(
                        version: "2.10.13",
                        fromAutoGet: false,
                      );
                    }
                    HttpResponse<NullResponse> result;
                    if (systemBean.isUpperVersion2_14_5()) {
                      result = await SingleAccountPageState.ofApi(context)
                          .delScriptNewVersion(widget.title, widget.path ?? "");
                    } else {
                      result = await SingleAccountPageState.ofApi(context)
                          .delScript(widget.title, widget.path ?? "");
                    }
                    if (result.success) {
                      "删除成功".toast();
                      if (mounted) {
                        Navigator.of(context).pop(true);
                      }
                    } else {
                      result.message?.toast();
                    }
                  },
                ),
              ],
            ),
          );
        },
      ),
    ]);
  }

  @override
  void dispose() {
    EasyLoading.dismiss();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ref.watch(themeProvider).themeColor.codeBgColor(),
      appBar: QlAppBar(
        canBack: true,
        backCall: () {
          Navigator.of(context).pop();
        },
        title: widget.title,
        actions: [
          CupertinoButton(
            color: Colors.transparent,
            padding: EdgeInsets.zero,
            onPressed: () async {
              codeKey.currentState?.showSearchBar();
            },
            child: Padding(
              padding: const EdgeInsets.only(left: 15),
              child: Center(
                child: Icon(
                  Icons.search,
                  color: Theme.of(context).appBarTheme.iconTheme?.color,
                  size: 22,
                ),
              ),
            ),
          ),
          CupertinoButton(
            color: Colors.transparent,
            padding: EdgeInsets.zero,
            onPressed: () async {
              if (!mounted) {
                return;
              }
              await hideKeyboardFocus();
              if (context.mounted) {
                showMoreOperate(context, actions);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Center(
                child: Icon(
                  Icons.more_horiz,
                  size: 26,
                  color: Theme.of(context).appBarTheme.iconTheme?.color,
                ),
              ),
            ),
          ),
        ],
      ),
      body: content == null
          ? const Center(child: LoadingWidget())
          : SafeArea(
              top: false,
              child: Editor(
                options: options,
                codeMirrorKey: codeKey,
                onCreate: (val) {
                  controller = val;
                  controller?.setOptions(options);
                  controller?.setValue(content ?? "");
                },
                onValue: (val) {},
              ),
            ),
    );
  }

  GlobalKey<CodeMirrorViewState> codeKey = GlobalKey();

  Future<void> loadData() async {
    HttpResponse<String> response = await SingleAccountPageState.ofApi(context)
        .scriptDetail(widget.title, widget.path);

    if (response.success) {
      content = response.bean;
      setState(() {});
    } else {
      response.message?.toast();
    }
  }

  @override
  void onLazyLoad() {
    loadData();
  }
}
