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

  static void _showLoginInSlot(int index) {
    getIt<GlobalKey<NavigatorState>>(instanceName: index.toString())
        .currentState
        ?.pushNamedAndRemoveUntil(
          Routes.routeLogin,
          (Route<dynamic> route) => false,
          arguments: true,
        );
  }

  static void _showChooserInSlot(int index) {
    getIt<GlobalKey<NavigatorState>>(instanceName: index.toString())
        .currentState
        ?.pushAndRemoveUntil(
          changeAccountRootRoute(),
          (Route<dynamic> route) => false,
        );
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

    if (store.hasOtherActiveSlot(index)) {
      _showChooserInSlot(index);
    } else {
      _showLoginInSlot(index);
    }
  }

  /// 401 等会话失效后的统一处理（保留历史凭据，不调用 logout 接口）。
  static void handleSessionExpired(int index) {
    final MultiAccountUserInfoViewModel store =
        getIt<MultiAccountUserInfoViewModel>();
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

    if (store.hasOtherActiveSlot(index)) {
      _showChooserInSlot(index);
    } else {
      _showLoginInSlot(index);
    }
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
  static void openAddAccount(BuildContext context) {
    final MultiAccountUserInfoViewModel store =
        getIt<MultiAccountUserInfoViewModel>();
    final int? slot = store.firstFreeSlot();
    if (slot == null) {
      "账号数量已达上限".toast();
      return;
    }

    final MultiAccountPageState? multiPage = context
        .findAncestorStateOfType<MultiAccountPageState>();
    final UserInfoViewModel info = getIt<UserInfoViewModel>(
      instanceName: slot.toString(),
    );
    info.clearCurrentInfo(slot);
    _resetSlotRuntime(slot);
    _showLoginInSlot(slot);
    multiPage?.updateIndex(slot);
  }
}
