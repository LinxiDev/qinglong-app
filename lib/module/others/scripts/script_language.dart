import 'package:flutter/widgets.dart';
import 'package:qinglong_app/base/ui/option_picker_sheet.dart';

/// 官方脚本编辑器语言下拉支持的四种模式。
const List<String> kScriptEditorLanguages = <String>[
  'javascript',
  'typescript',
  'shell',
  'python',
];

/// 选择脚本编辑器的语法高亮语言（仅影响本地编辑器，不写回面板文件）。
Future<String?> showScriptLanguagePicker(BuildContext context, String current) {
  final List<OptionPickerItem> options = kScriptEditorLanguages
      .map((String language) => OptionPickerItem(language, language))
      .toList();
  if (current.isNotEmpty && !kScriptEditorLanguages.contains(current)) {
    options.insert(0, OptionPickerItem(current, '$current（当前值）'));
  }
  return showOptionPickerSheet(
    context,
    title: "选择语言",
    options: options,
    selectedValue: current,
    searchable: false,
  );
}
