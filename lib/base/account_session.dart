import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:qinglong_app/base/http/api.dart';
import 'package:qinglong_app/base/http/http.dart';
import 'package:qinglong_app/base/multi_account_userinfo_viewmodel.dart';
import 'package:qinglong_app/base/routes.dart';
import 'package:qinglong_app/base/single_account_page.dart';
import 'package:qinglong_app/base/userinfo_viewmodel.dart';
import 'package:qinglong_app/main.dart';
import 'package:qinglong_app/module/others/change_account_page.dart';
import 'package:qinglong_app/utils/extension.dart';

/// 多账号会话统一处理：退出登录、移除账号、会话过期与添加账号。
///
/// 关键约束：
/// 1. 手动退出/移除前先抑制 401 自动退出，避免“身份已过期”误提示；
/// 2. 退出接口使用退出前的 token 快照；
/// 3. 还有其他已登录账号时进入切换身份页，没有时才进入登录页；
/// 4. 退出/移除当前账号只清理当前槽位，不影响其他账号。
class AccountSession {
  static PageRouteBuilder<void> changeAccountRootRoute() {
    return PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => const ChangeAccountPage(rootChooser: true),
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  static Http? _httpOf(int index) {
    try {
      return getIt<Http>(instanceName: index.toString());
    } catch (_) {
      return null;
    }
  }

  static void _resetSlotRuntime(int index) {
    SingleAccountPageState.forIndex(index)?.resetAccountState();
  }

  static void _notifyServerLogout(int index, String? token) {
    if (token == null || token.isEmpty) return;
    final Api api = Api(index);
    unawaited(
      api.logout(token: token).then<void>((_) {}, onError: (Object _) {}),
    );
  }

  static void _showLoginInSlot(
    int index, {
    bool returnToAccountChooser = false,
  }) {
    final Object args = returnToAccountChooser
        ? <String, dynamic>{'fromAdd': true, 'returnToChooser': true}
        : true;
    getIt<GlobalKey<NavigatorState>>(instanceName: index.toString())
        .currentState
        ?.pushNamedAndRemoveUntil(
          Routes.routeLogin,
          (Route<dynamic> route) => false,
          arguments: args,
        );
  }

  /// 从“添加账号”进入的登录页返回切换身份页
  static void returnToAccountChooser(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      changeAccountRootRoute(),
      (Route<dynamic> route) => false,
    );
  }

  static MultiAccountPageState? _multiPageStateOfSlot(int index) {
    try {
      final BuildContext? navContext = getIt<GlobalKey<NavigatorState>>(
        instanceName: index.toString(),
      ).currentContext;
      return navContext?.findAncestorStateOfType<MultiAccountPageState>();
    } catch (_) {
      return null;
    }
  }

  /// 当前账号会话结束后：
  /// - 还有已登录账号时，默认直接切换到其中一个，避免停留在无法返回的切换页；
  /// - 没有其他账号时才进入当前槽位的登录页。
  static void _selectAfterSessionEnd(int index) {
    final MultiAccountUserInfoViewModel store =
        getIt<MultiAccountUserInfoViewModel>();
    final List<int> others = store.activeSlotIndices;
    if (others.isNotEmpty) {
      final int target = others.first;
      final MultiAccountPageState? multiPage =
          _multiPageStateOfSlot(index) ?? _multiPageStateOfSlot(target);
      if (multiPage != null) {
        multiPage.updateIndex(target);
        return;
      }
    }
    _showLoginInSlot(index);
  }

  /// 当前账号退出登录。
  ///
  /// [clearLocalData] 为 true 时仅清除当前账号保存的历史登录信息；
  /// [notifyServer] 为 false 用于改密/关闭两步验证后令牌已失效的场景。
  static void logoutCurrentSession(
    BuildContext context, {
    bool clearLocalData = false,
    bool notifyServer = true,
  }) {
    final int index = SingleAccountPageState.of(context)?.index ?? 0;
    final MultiAccountUserInfoViewModel store =
        getIt<MultiAccountUserInfoViewModel>();
    final UserInfoViewModel info = getIt<UserInfoViewModel>(
      instanceName: index.toString(),
    );
    final String? host = info.host;
    final String? userName = info.userName;
    final String? token = info.token;

    final Http? http = _httpOf(index);
    if (http != null) {
      http.suppressAuthExit = true;
    }
    if (notifyServer) {
      _notifyServerLogout(index, token);
    }
    if (clearLocalData) {
      store.removeHistoryAccount(host, userName: userName);
    }
    info.clearCurrentInfo(index);
    _resetSlotRuntime(index);

    _selectAfterSessionEnd(index);
  }

  /// 401 等会话失效后的统一处理（保留历史凭据，不调用 logout 接口）。
  static void handleSessionExpired(int index) {
    final UserInfoViewModel info = getIt<UserInfoViewModel>(
      instanceName: index.toString(),
    );
    final Http? http = _httpOf(index);
    if (http != null) {
      http.suppressAuthExit = true;
      http.pushedLoginPage = true;
    }
    info.clearCurrentInfo(index);
    _resetSlotRuntime(index);

    _selectAfterSessionEnd(index);
  }

  /// 从切换身份页移除账号。
  ///
  /// 非当前账号：清理槽位并重置该槽位到登录页，当前登录不受影响；
  /// 当前账号：退出并移除，由调用页继续停留在切换身份页。
  static void removeAccountAt(int index, {required bool isCurrent}) {
    final MultiAccountUserInfoViewModel store =
        getIt<MultiAccountUserInfoViewModel>();
    final UserInfoViewModel info = getIt<UserInfoViewModel>(
      instanceName: index.toString(),
    );
    final String? host = info.host;
    final String? userName = info.userName;
    final String? token = info.token;

    final Http? http = _httpOf(index);
    if (http != null) {
      http.suppressAuthExit = true;
    }
    _notifyServerLogout(index, token);
    store.removeHistoryAccount(host, userName: userName);
    info.clearCurrentInfo(index);
    _resetSlotRuntime(index);

    if (!isCurrent) {
      _showLoginInSlot(index);
    }
  }

  /// 打开一个空闲槽位的登录页，用于“添加账号”。
  ///
  /// 从切换身份页进入时需要 [popCaller] 为 true 移除此页面，
  /// 否则该页面会残留在旧账号的 Navigator 栈中；之后切回旧账号时会
  /// 露出添加账号前的旧快照，看起来像少了一个账号。
  static void openAddAccount(BuildContext context, {bool popCaller = false}) {
    final MultiAccountUserInfoViewModel store =
        getIt<MultiAccountUserInfoViewModel>();
    final int? slot = store.firstFreeSlot();
    if (slot == null) {
      "账号数量已达上限".toast();
      return;
    }

    final MultiAccountPageState? multiPage = context
        .findAncestorStateOfType<MultiAccountPageState>();
    final NavigatorState? callerNavigator = popCaller
        ? Navigator.maybeOf(context)
        : null;
    final UserInfoViewModel info = getIt<UserInfoViewModel>(
      instanceName: slot.toString(),
    );
    info.clearCurrentInfo(slot);
    _resetSlotRuntime(slot);
    _showLoginInSlot(slot, returnToAccountChooser: true);
    multiPage?.updateIndex(slot);
    if (callerNavigator != null && callerNavigator.canPop()) {
      callerNavigator.pop();
    }
  }
}
