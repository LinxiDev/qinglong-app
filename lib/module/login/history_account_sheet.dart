import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qinglong_app/base/multi_account_userinfo_viewmodel.dart';
import 'package:qinglong_app/base/theme.dart';
import 'package:qinglong_app/base/userinfo_viewmodel.dart';
import 'package:qinglong_app/main.dart';

/// 打开与登录页视觉统一的历史账号选择弹层。
Future<UserInfoBean?> showHistoryAccountSheet(BuildContext context) {
  return showModalBottomSheet<UserInfoBean>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: const _HistoryAccountSheet(),
      );
    },
  );
}

class _HistoryAccountSheet extends ConsumerStatefulWidget {
  const _HistoryAccountSheet();

  @override
  ConsumerState<_HistoryAccountSheet> createState() =>
      _HistoryAccountSheetState();
}

class _HistoryAccountSheetState extends ConsumerState<_HistoryAccountSheet> {
  String _hostText(String host) =>
      host.replaceAll('http://', '').replaceAll('https://', '');

  String _aliasOf(UserInfoBean account) {
    final String alias = (account.alias ?? '').trim();
    if (alias.isNotEmpty) return alias;
    final String userName = (account.userName ?? '').trim();
    if (userName.isNotEmpty) return userName;
    final String host = (account.host ?? '').trim();
    return host.isEmpty ? '未命名面板' : _hostText(host);
  }

  Future<void> _removeHistory(UserInfoBean account) async {
    final String alias = _aliasOf(account);
    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (BuildContext dialogContext) => CupertinoAlertDialog(
        title: const Text("移除历史账号"),
        content: Text("确定移除「$alias」保存的本地登录信息吗？"),
        actions: [
          CupertinoDialogAction(
            child: const Text("取消", style: TextStyle(color: Color(0xff999999))),
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text("移除"),
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    getIt<MultiAccountUserInfoViewModel>().removeHistoryAccount(
      account.host,
      userName: account.userName,
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = ref.watch(themeProvider).themeMode == modeDark;
    final ThemeColors themeColor = ref.watch(themeProvider).themeColor;
    final Color primary = ref.watch(themeProvider).primaryColor;
    final List<UserInfoBean> accounts =
        getIt<MultiAccountUserInfoViewModel>().historyAccounts;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.66;

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: themeColor.descColor().withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: dark ? 0.22 : 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        CupertinoIcons.clock,
                        size: 18,
                        color: primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "历史账号",
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: themeColor.titleColor(),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "点击账号可快速填充登录信息",
                            style: TextStyle(
                              fontSize: 11.5,
                              color: themeColor.descColor(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(34, 34),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Icon(
                        CupertinoIcons.xmark_circle_fill,
                        size: 22,
                        color: themeColor.descColor().withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              if (accounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 30, 20, 46),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.tray,
                        size: 36,
                        color: themeColor.descColor().withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "暂无历史账号",
                        style: TextStyle(
                          fontSize: 13,
                          color: themeColor.descColor(),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(15, 4, 15, 18),
                    shrinkWrap: true,
                    itemCount: accounts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext context, int index) {
                      final UserInfoBean account = accounts[index];
                      final String alias = _aliasOf(account);
                      final String host =
                          account.host == null || account.host!.isEmpty
                          ? '-'
                          : _hostText(account.host!);
                      final String userName = (account.userName ?? '').trim();
                      return Container(
                        decoration: BoxDecoration(
                          color: themeColor.settingBgColor(),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: dark
                                ? const Color(0xFF2E2E31)
                                : const Color(0xFFE6E8EC),
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.of(context).pop(account),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: primary.withValues(
                                        alpha: dark ? 0.22 : 0.10,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      alias.characters.first.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                alias,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: themeColor
                                                      .titleColor(),
                                                ),
                                              ),
                                            ),
                                            if (account.useSecretLogined) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 5,
                                                      vertical: 1,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: primary.withValues(
                                                    alpha: dark ? 0.22 : 0.10,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                ),
                                                child: Text(
                                                  "ClientID",
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    color: primary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          userName.isEmpty
                                              ? host
                                              : '$host · $userName',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: themeColor.descColor(),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _removeHistory(account),
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Icon(
                                        CupertinoIcons.delete,
                                        size: 17,
                                        color: themeColor
                                            .descColor()
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
