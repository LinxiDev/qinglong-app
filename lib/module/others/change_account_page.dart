import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:qinglong_app/base/account_session.dart';
import 'package:qinglong_app/base/multi_account_userinfo_viewmodel.dart';
import 'package:qinglong_app/base/single_account_page.dart';
import 'package:qinglong_app/base/theme.dart';
import 'package:qinglong_app/base/userinfo_viewmodel.dart';
import 'package:qinglong_app/utils/extension.dart';

import '../../main.dart';

class ChangeAccountPage extends ConsumerStatefulWidget {
  /// 退出/移除当前账号后作为槽位根页面展示时为 true：
  /// 切换账号后不再 pop 当前页面，避免把空路由栈暴露出来。
  final bool rootChooser;

  const ChangeAccountPage({super.key, this.rootChooser = false});

  @override
  ChangeAccountPageState createState() => ChangeAccountPageState();
}

class ChangeAccountPageState extends ConsumerState<ChangeAccountPage> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final MultiAccountUserInfoViewModel store =
        getIt<MultiAccountUserInfoViewModel>();
    final List<int> slots = store.activeSlotIndices;
    final int? freeSlot = store.firstFreeSlot();
    final int currentIndex = SingleAccountPageState.of(context)?.index ?? 0;
    final int itemCount = slots.length + (freeSlot != null ? 1 : 0);

    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: ref.watch(themeProvider).themeMode == modeDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: SingleChildScrollView(
          child: SizedBox(
            width: MediaQuery.of(context).size.width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!widget.rootChooser)
                  Align(
                    alignment: Alignment.topLeft,
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context).pop();
                      },
                      behavior: HitTestBehavior.opaque,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 30,
                          vertical: kToolbarHeight,
                        ),
                        child: Icon(CupertinoIcons.clear_thick, size: 24),
                      ),
                    ),
                  )
                else
                  const SizedBox(height: kToolbarHeight),
                const SizedBox(height: 10),
                Text(
                  "轻触账号以切换身份使用",
                  style: TextStyle(
                    color: ref.watch(themeProvider).themeColor.titleColor(),
                    fontSize: 22,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "左滑可移除账号",
                  style: TextStyle(
                    color: ref.watch(themeProvider).themeColor.descColor(),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: itemCount == 0
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Text(
                            "暂无已登录账号",
                            style: TextStyle(
                              color: ref
                                  .watch(themeProvider)
                                  .themeColor
                                  .descColor(),
                              fontSize: 13,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.only(bottom: 30),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (BuildContext context, int index) {
                            if (index >= slots.length) {
                              return addAccount(context);
                            }
                            final int slot = slots[index];
                            final UserInfoViewModel userInfo =
                                getIt<UserInfoViewModel>(
                                  instanceName: slot.toString(),
                                );
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                context
                                    .findAncestorStateOfType<
                                      MultiAccountPageState
                                    >()
                                    ?.updateIndex(slot);
                                if (!widget.rootChooser) {
                                  Navigator.of(context).pop();
                                }
                              },
                              child: buildCell(userInfo, slot, currentIndex),
                            );
                          },
                          separatorBuilder: (_, _) => const SizedBox(height: 0),
                          itemCount: itemCount,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _aliasOf(UserInfoViewModel model) {
    final String raw = (model.alias ?? '').trim();
    if (raw.isNotEmpty) return raw;
    final String userName = (model.userName ?? '').trim();
    if (userName.isNotEmpty) return userName;
    final String host = (model.host ?? '').trim();
    return host.isEmpty ? '未命名面板' : host;
  }

  Widget buildCell(UserInfoViewModel model, int index, int currentIndex) {
    final bool dark = ref.watch(themeProvider).themeMode == modeDark;
    final ThemeColors themeColor = ref.watch(themeProvider).themeColor;
    final Color primary = ref.watch(themeProvider).primaryColor;
    final bool isCurrent = index == currentIndex;
    final bool logged = model.token != null && model.token!.isNotEmpty;

    final String alias = _aliasOf(model);
    final String host = model.host ?? '';

    final Widget child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: dark ? 0.22 : 0.10),
              borderRadius: BorderRadius.circular(21),
            ),
            child: Text(
              alias.characters.first.toUpperCase(),
              style: TextStyle(
                color: primary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                          color: themeColor.titleColor(),
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (isCurrent) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          "当前",
                          style: TextStyle(color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  host,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: themeColor.descColor(), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: logged
                  ? primary.withValues(alpha: dark ? 0.22 : 0.10)
                  : (dark ? const Color(0xFF3A2222) : const Color(0xFFFDEEEE)),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              logged ? "已登录" : "未登录",
              style: TextStyle(
                color: logged ? primary : const Color(0xFFEA4D3E),
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Slidable(
        key: ValueKey<String>('account_slot_$index'),
        endActionPane: ActionPane(
          motion: const StretchMotion(),
          extentRatio: 0.2,
          children: [
            SlidableAction(
              backgroundColor: const Color(0xffEA4D3E),
              onPressed: (_) {
                _confirmRemove(model, index, isCurrent);
              },
              foregroundColor: Colors.white,
              icon: CupertinoIcons.delete,
            ),
          ],
        ),
        child: Builder(
          builder: (BuildContext itemContext) {
            return ValueListenableBuilder<ActionPaneType>(
              valueListenable: Slidable.of(itemContext)!.actionPaneType,
              builder: (context, paneType, cardChild) {
                final bool sliding = paneType != ActionPaneType.none;
                return Container(
                  decoration: BoxDecoration(
                    color: themeColor.settingBgColor(),
                    borderRadius: BorderRadius.circular(sliding ? 0 : 14),
                    border: sliding
                        ? Border.all(
                            color: Colors.transparent,
                            width: isCurrent ? 1.5 : 1,
                          )
                        : Border.all(
                            color: isCurrent
                                ? primary
                                : (dark
                                      ? const Color(0xFF2E2E31)
                                      : const Color(0xFFE6E8EC)),
                            width: isCurrent ? 1.5 : 1,
                          ),
                  ),
                  child: cardChild,
                );
              },
              child: child,
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmRemove(
    UserInfoViewModel model,
    int index,
    bool isCurrent,
  ) async {
    final String alias = _aliasOf(model);
    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (BuildContext dialogContext) => CupertinoAlertDialog(
        title: Text(isCurrent ? "移除当前账号" : "移除账号"),
        content: Text(
          isCurrent
              ? "「$alias」当前正在使用，移除后将退出登录并删除该账号配置，确定继续吗？"
              : "确定移除「$alias」吗？该账号将退出登录并删除本地保存的信息。",
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text("取消", style: TextStyle(color: Color(0xff999999))),
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: Text(isCurrent ? "退出并移除" : "移除"),
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    AccountSession.removeAccountAt(index, isCurrent: isCurrent);
    if (!mounted) return;
    "账号已移除".toast();

    if (isCurrent) {
      Navigator.of(context).pushAndRemoveUntil(
        AccountSession.changeAccountRootRoute(),
        (Route<dynamic> route) => false,
      );
    } else {
      setState(() {});
    }
  }

  Widget addAccount(BuildContext context) {
    final bool dark = ref.watch(themeProvider).themeMode == modeDark;
    final ThemeColors themeColor = ref.watch(themeProvider).themeColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        AccountSession.openAddAccount(context, popCaller: !widget.rootChooser);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        decoration: BoxDecoration(
          color: themeColor.settingBgColor(),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: dark ? const Color(0xFF2E2E31) : const Color(0xFFE6E8EC),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: ref
                    .watch(themeProvider)
                    .primaryColor
                    .withValues(alpha: dark ? 0.22 : 0.10),
                borderRadius: BorderRadius.circular(21),
              ),
              child: Icon(
                CupertinoIcons.add,
                size: 20,
                color: ref.watch(themeProvider).primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              "添加账号",
              style: TextStyle(
                color: themeColor.titleColor(),
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
