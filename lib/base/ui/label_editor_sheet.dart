import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/base/theme.dart';
import 'package:qinglong_app/base/ui/label_tag.dart';

/// 标签编辑弹层：芯片展示已添加标签，「+ 新建」就地展开输入框，
/// 交互对齐官方 EditableTagGroup。返回 null 表示取消。
Future<List<String>?> showLabelEditorSheet(
  BuildContext context, {
  required String title,
  required List<String> initialLabels,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: _LabelEditorSheet(title: title, initialLabels: initialLabels),
      );
    },
  );
}

class _LabelEditorSheet extends ConsumerStatefulWidget {
  final String title;
  final List<String> initialLabels;

  const _LabelEditorSheet({required this.title, required this.initialLabels});

  @override
  ConsumerState<_LabelEditorSheet> createState() => _LabelEditorSheetState();
}

class _LabelEditorSheetState extends ConsumerState<_LabelEditorSheet> {
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();

  late List<String> _labels;
  bool _addingLabel = false;

  @override
  void initState() {
    super.initState();
    _labels = <String>[];
    for (final String label in widget.initialLabels) {
      final String trimmed = label.trim();
      if (trimmed.isNotEmpty && !_labels.contains(trimmed)) {
        _labels.add(trimmed);
      }
    }
    _inputFocusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _inputFocusNode.removeListener(_onFocusChanged);
    _inputFocusNode.dispose();
    _inputController.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!_inputFocusNode.hasFocus && _addingLabel) {
      _commitLabel();
    }
  }

  List<String> _splitInput(String raw) {
    return raw
        .split(RegExp(r'[,，]'))
        .map((String e) => e.trim())
        .where((String e) => e.isNotEmpty)
        .toList();
  }

  void _startAddLabel() {
    if (_addingLabel) {
      _inputFocusNode.requestFocus();
      return;
    }
    setState(() => _addingLabel = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _addingLabel) {
        _inputFocusNode.requestFocus();
      }
    });
  }

  void _commitLabel() {
    if (!_addingLabel) return;
    final String raw = _inputController.text.trim();
    _inputController.clear();
    final List<String> additions = _splitInput(raw);
    if (!mounted) return;
    setState(() {
      _addingLabel = false;
      for (final String label in additions) {
        if (!_labels.contains(label)) {
          _labels.add(label);
        }
      }
    });
  }

  void _save() {
    final List<String> result = List<String>.from(_labels);
    for (final String label in _splitInput(_inputController.text)) {
      if (!result.contains(label)) {
        result.add(label);
      }
    }
    _inputController.clear();
    _addingLabel = false;
    Navigator.of(context).pop(result);
  }

  void _cancel() {
    _addingLabel = false;
    Navigator.of(context).pop();
  }

  OutlineInputBorder _inputBorder(bool dark) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(
        color: (dark ? const Color(0xff69B1FF) : const Color(0xff1677FF))
            .withValues(alpha: 0.65),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = ref.watch(themeProvider).themeMode == modeDark;
    final ThemeColors themeColor = ref.watch(themeProvider).themeColor;

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 8, 15, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: themeColor.titleColor(),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _cancel,
                    child: Text(
                      "取消",
                      style: TextStyle(color: themeColor.descColor()),
                    ),
                  ),
                  TextButton(
                    onPressed: _save,
                    child: Text(
                      "保存",
                      style: TextStyle(
                        color: ref.watch(themeProvider).primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (int i = 0; i < _labels.length; i++)
                        LabelTag(
                          _labels[i],
                          onRemove: () {
                            setState(() => _labels.removeAt(i));
                          },
                        ),
                      if (_addingLabel)
                        SizedBox(
                          width: 108,
                          child: TextField(
                            controller: _inputController,
                            focusNode: _inputFocusNode,
                            autofocus: true,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.2,
                              color: dark
                                  ? Colors.white
                                  : const Color(0xff1c1c1e),
                            ),
                            textAlignVertical: TextAlignVertical.center,
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: dark
                                  ? const Color(0xff1677FF)
                                        .withValues(alpha: 0.10)
                                  : Colors.white,
                              hintText: "新标签",
                              hintStyle: TextStyle(
                                fontSize: 12,
                                color: themeColor.descColor().withValues(
                                  alpha: 0.5,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              border: _inputBorder(dark),
                              enabledBorder: _inputBorder(dark),
                              focusedBorder: _inputBorder(dark),
                              disabledBorder: _inputBorder(dark),
                              errorBorder: _inputBorder(dark),
                            ),
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _commitLabel(),
                            onTapOutside: (_) => _commitLabel(),
                          ),
                        ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _startAddLabel,
                        child: Container(
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: dark
                                  ? const Color(0xff3A3A3C)
                                  : const Color(0xffD9D9D9),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add,
                                size: 12,
                                color: themeColor.descColor(),
                              ),
                              const SizedBox(width: 2),
                              Text(
                                "新建",
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.0,
                                  color: themeColor.descColor(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "点击「新建」添加标签，回车确认；多个标签可用逗号分隔，点击标签上的 × 移除",
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: themeColor.descColor(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
