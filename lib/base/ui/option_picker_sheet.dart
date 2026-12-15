import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/base/theme.dart';

class OptionPickerItem {
  final String value;
  final String label;

  const OptionPickerItem(this.value, this.label);
}

/// 通用单选选择器底部弹层。
///
/// [searchable] 为 true 时显示搜索框，适合时区等大量选项；
/// 选项较少时可直接关闭搜索，用于语言等固定枚举。
Future<String?> showOptionPickerSheet(
  BuildContext context, {
  required String title,
  required List<OptionPickerItem> options,
  String? selectedValue,
  bool searchable = true,
  String searchHint = "搜索",
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return _OptionPickerSheet(
        title: title,
        options: options,
        selectedValue: selectedValue,
        searchable: searchable,
        searchHint: searchHint,
      );
    },
  );
}

class _OptionPickerSheet extends ConsumerStatefulWidget {
  final String title;
  final List<OptionPickerItem> options;
  final String? selectedValue;
  final bool searchable;
  final String searchHint;

  const _OptionPickerSheet({
    required this.title,
    required this.options,
    required this.selectedValue,
    required this.searchable,
    required this.searchHint,
  });

  @override
  ConsumerState<_OptionPickerSheet> createState() => _OptionPickerSheetState();
}

class _OptionPickerSheetState extends ConsumerState<_OptionPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _keyword = "";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<OptionPickerItem> get _filteredOptions {
    final String keyword = _keyword.trim().toLowerCase();
    if (keyword.isEmpty) return widget.options;
    return widget.options
        .where(
          (OptionPickerItem item) =>
              item.label.toLowerCase().contains(keyword) ||
              item.value.toLowerCase().contains(keyword),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeColors themeColor = ref.watch(themeProvider).themeColor;
    final bool dark = ref.watch(themeProvider).themeMode == modeDark;
    final double keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final double sheetHeight =
        MediaQuery.sizeOf(context).height * (widget.searchable ? 0.76 : 0.52);

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: Container(
        height: sheetHeight,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 8, 8, 4),
                child: Row(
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
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(32, 32),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Icon(
                        CupertinoIcons.xmark,
                        size: 18,
                        color: themeColor.descColor(),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.searchable)
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 4, 15, 8),
                  child: TextField(
                    controller: _searchController,
                    autofocus: false,
                    textInputAction: TextInputAction.search,
                    onChanged: (String value) {
                      setState(() => _keyword = value);
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: widget.searchHint,
                      prefixIcon: const Icon(CupertinoIcons.search, size: 16),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : GestureDetector(
                              onTap: () {
                                _searchController.clear();
                                setState(() => _keyword = "");
                              },
                              child: const Icon(
                                CupertinoIcons.xmark_circle_fill,
                                size: 16,
                              ),
                            ),
                      filled: true,
                      fillColor: themeColor.settingBgColor(),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      color: themeColor.titleColor(),
                    ),
                  ),
                ),
              Divider(
                height: 0.5,
                thickness: 0.5,
                color: dark ? const Color(0xFF2E2E31) : const Color(0xFFECEEF1),
              ),
              Expanded(child: _buildList(themeColor)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(ThemeColors themeColor) {
    final List<OptionPickerItem> items = _filteredOptions;
    if (items.isEmpty) {
      return Center(
        child: Text(
          "无匹配选项",
          style: TextStyle(fontSize: 14, color: themeColor.descColor()),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: items.length,
      separatorBuilder: (BuildContext context, int index) => Divider(
        height: 0.5,
        thickness: 0.5,
        indent: 15,
        endIndent: 15,
        color: themeColor.descColor().withValues(alpha: 0.12),
      ),
      itemBuilder: (BuildContext context, int index) {
        final OptionPickerItem item = items[index];
        final bool selected = item.value == widget.selectedValue;
        return InkWell(
          onTap: () => Navigator.of(context).pop(item.value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 14,
                      color: themeColor.titleColor(),
                      fontWeight: selected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    CupertinoIcons.check_mark,
                    size: 16,
                    color: ref.watch(themeProvider).primaryColor,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
