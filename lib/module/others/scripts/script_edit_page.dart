import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qinglong_app/base/http/http.dart';
import 'package:qinglong_app/base/ql_app_bar.dart';
import 'package:qinglong_app/base/single_account_page.dart';
import 'package:qinglong_app/base/theme.dart';
import 'package:qinglong_app/utils/extension.dart';

import '../../code_editor/codemirror/io.dart';
import '../../code_editor/editor.dart';
import '../../config/config_detail_page.dart';
import 'script_language.dart';

class ScriptEditPage extends ConsumerStatefulWidget {
  final String content;
  final String title;
  final String path;

  const ScriptEditPage(this.title, this.path, this.content, {super.key});

  @override
  ScriptEditPageState createState() => ScriptEditPageState();
}

class ScriptEditPageState extends ConsumerState<ScriptEditPage> {
  late String result;
  late String preResult;
  late String language;
  late CodeMirrorOptions options;
  EditorController? controller;

  @override
  void dispose() {
    EasyLoading.dismiss();
    super.dispose();
  }

  @override
  void initState() {
    language = getLanguageType(widget.title);
    options = CodeMirrorOptions().copyWith(readOnly: false, mode: language);
    result = widget.content;
    preResult = widget.content;
    super.initState();
  }

  String getLanguageType(String title) {
    return languageModeForFileName(title);
  }

  Future<void> _pickLanguage() async {
    final String? selected = await showScriptLanguagePicker(context, language);
    if (selected == null || !mounted || selected == language) {
      return;
    }
    final CodeMirrorOptions updated = options.copyWith(mode: selected);
    setState(() {
      language = selected;
      options = updated;
    });
    controller?.setOptions(updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ref.watch(themeProvider).themeColor.codeBgColor(),
      appBar: QlAppBar(
        canBack: true,
        backCall: () {
          FocusManager.instance.primaryFocus?.unfocus();

          if (preResult == result) {
            Navigator.of(context).pop();
          } else {
            showCupertinoDialog(
              context: context,
              useRootNavigator: false,
              builder: (childContext) => CupertinoAlertDialog(
                title: const Text("温馨提示"),
                content: const Text("你编辑的内容还没用提交,确定退出吗?"),
                actions: [
                  CupertinoDialogAction(
                    child: const Text(
                      "取消",
                      style: TextStyle(color: Color(0xff999999)),
                    ),
                    onPressed: () {
                      Navigator.of(childContext).pop();
                    },
                  ),
                  CupertinoDialogAction(
                    child: Text(
                      "确定",
                      style: TextStyle(
                        color: ref.watch(themeProvider).primaryColor,
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(childContext).pop();
                      Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            );
          }
        },
        title: '编辑${widget.title}',
        actions: [
          CupertinoButton(
            color: Colors.transparent,
            padding: EdgeInsets.zero,
            onPressed: _pickLanguage,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      language,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).appBarTheme.iconTheme?.color,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      CupertinoIcons.chevron_down,
                      size: 12,
                      color: Theme.of(context).appBarTheme.iconTheme?.color,
                    ),
                  ],
                ),
              ),
            ),
          ),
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
              try {
                await hideKeyboardFocus();
                await EasyLoading.show(status: " 提交中");
                if (!context.mounted) {
                  return;
                }
                HttpResponse<NullResponse> response =
                    await SingleAccountPageState.ofApi(context)
                        .updateScript(widget.title, widget.path, result);
                await EasyLoading.dismiss();
                if (response.success) {
                  "提交成功".toast();
                  if (context.mounted) {
                    Navigator.of(context).pop(result);
                  }
                } else {
                  (response.message ?? "").toast();
                }
              } catch (e) {
                EasyLoading.dismiss();
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Center(
                child: Text(
                  "提交",
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).appBarTheme.iconTheme?.color,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Editor(
          codeMirrorKey: codeKey,
          options: options,
          onCreate: (val) {
            controller = val;
            controller?.setOptions(options);
            controller?.setValue(result);
          },
          onValue: (val) {
            result = val;
          },
        ),
      ),
    );
  }

  GlobalKey<CodeMirrorViewState> codeKey = GlobalKey();
}
