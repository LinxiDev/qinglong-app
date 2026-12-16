import 'dart:convert';

import 'package:qinglong_app/utils/extension.dart';
import 'package:qinglong_app/utils/sp_utils.dart';

import 'sp_const.dart';
import 'userinfo_viewmodel.dart';

class MultiAccountUserInfoViewModel {
  static int maxAccount = 1; //1代表普通用户, 5代表付费用户

  List<TokenBean> tokenBeans = [];
  List<UserInfoBean> historyAccounts = [];

  static void payedVIP(int type) {
    if (SpUtil.getInt(spVIP, defValue: typeNormal) == typeSVIP) return;

    SpUtil.putInt(spVIP, type);

    int count = 1;
    if (type == typeNormal) {
      count = 1;
    } else if (type == typeVIP) {
      count = 3;
    } else if (type == typeSVIP) {
      count = 5;
    }
    SpUtil.putInt(spAccountCount, count);
  }

  static void updateMaxAccount(int count) {
    SpUtil.putInt(spAccountCount, count);
  }

  MultiAccountUserInfoViewModel() {
    try {
      List<dynamic>? tempTokenList = jsonDecode(
        SpUtil.getString(spTokenBeanList, defValue: '[]'),
      );

      bool normalized = false;
      if (tempTokenList != null && tempTokenList.isNotEmpty) {
        for (Map<String, dynamic> value in tempTokenList) {
          final TokenBean bean = TokenBean.fromJson(value);
          // 只保留真正有效的已登录槽位；退出登录/删除遗留的空槽位直接压缩掉
          if (bean.host == null ||
              bean.host!.isEmpty ||
              bean.token == null ||
              bean.token!.isEmpty) {
            normalized = true;
            continue;
          }
          tokenBeans.add(bean);
        }
      }
      if (normalized) {
        SpUtil.putString(spTokenBeanList, jsonEncode(tokenBeans));
      }

      List<dynamic>? tempList = jsonDecode(
        SpUtil.getString(spLoginHistory, defValue: '[]'),
      );

      if (tempList != null && tempList.isNotEmpty) {
        for (Map<String, dynamic> value in tempList) {
          historyAccounts.add(UserInfoBean.fromJson(value));
        }
      }
    } catch (e) {
      e.toString().toast2();
    }
  }

  void initVipState() {
    int vipType = SpUtil.getInt(spVIP, defValue: typeNormal);

    if (vipType == typeNormal) {
      maxAccount = 1;
    } else if (vipType == typeVIP) {
      maxAccount = 3;
    } else {
      maxAccount = SpUtil.getInt(spAccountCount, defValue: 5);
    }
  }

  /// 当前最多可用的账号槽位数（单实例模式固定为 1）
  int get slotCapacity =>
      SpUtil.getBool(spSingleInstance, defValue: false) ? 1 : maxAccount;

  bool isSlotActive(int index) {
    if (index < 0 || index >= tokenBeans.length) return false;
    final TokenBean bean = tokenBeans[index];
    return bean.host != null &&
        bean.host!.isNotEmpty &&
        bean.token != null &&
        bean.token!.isNotEmpty;
  }

  /// 当前已登录的账号槽位（忽略退出/删除后留下的空槽位）
  List<int> get activeSlotIndices {
    final List<int> result = <int>[];
    final int capacity = slotCapacity;
    for (int i = 0; i < capacity; i++) {
      if (isSlotActive(i)) {
        result.add(i);
      }
    }
    return result;
  }

  int get activeSlotCount => activeSlotIndices.length;

  int? get firstActiveSlot {
    final List<int> slots = activeSlotIndices;
    return slots.isEmpty ? null : slots.first;
  }

  bool hasOtherActiveSlot(int index) =>
      activeSlotIndices.any((int slot) => slot != index);

  /// 找到第一个空闲槽位（供“添加账号”使用）
  int? firstFreeSlot() {
    final int capacity = slotCapacity;
    for (int i = 0; i < capacity; i++) {
      if (!isSlotActive(i)) {
        return i;
      }
    }
    return null;
  }

  String _historyKey(String? host, String? userName) =>
      '${host ?? ''}\u0000${userName ?? ''}';

  void save2HistoryAccount(UserInfoBean userInfoBean) {
    final String key = _historyKey(userInfoBean.host, userInfoBean.userName);
    historyAccounts.removeWhere(
      (UserInfoBean element) =>
          _historyKey(element.host, element.userName) == key,
    );
    historyAccounts.insert(0, userInfoBean);
    SpUtil.putString(spLoginHistory, jsonEncode(historyAccounts));
  }

  /// 删除历史账号；传入 [userName] 时只删除同一面板下对应用户的记录
  void removeHistoryAccount(String? host, {String? userName}) {
    if (host == null || host.isEmpty) return;

    historyAccounts.removeWhere(
      (UserInfoBean element) =>
          element.host == host &&
          (userName == null || (element.userName ?? '') == userName),
    );
    SpUtil.putString(spLoginHistory, jsonEncode(historyAccounts));
  }

  void updateToken(
    int index,
    String? host,
    String? token,
    bool useSecretLogined,
    String? alias, {
    String? userName,
  }) {
    if (host == null) return;

    while (tokenBeans.length <= index) {
      tokenBeans.add(TokenBean());
    }
    final String? previousUserName = tokenBeans[index].userName;
    tokenBeans[index] = TokenBean(
      token: token,
      host: host,
      useSecretLogined: useSecretLogined,
      alias: alias,
      userName: userName ?? previousUserName,
    );
    SpUtil.putString(spTokenBeanList, jsonEncode(tokenBeans));
  }

  void removeTokenBean(int index) {
    if (index < 0 || index >= tokenBeans.length) return;
    // 清空槽位但不移动索引，保证运行期 SingleAccountPage/Provider 的 index 对应关系不变
    tokenBeans[index] = TokenBean();
    SpUtil.putString(spTokenBeanList, jsonEncode(tokenBeans));
  }

  void resetTokenBeans(List<TokenBean> bean) {
    // 仅保存新顺序，运行期槽位与 SingleAccountPage 的 index 对应关系在重启后重建
    SpUtil.putString(spTokenBeanList, jsonEncode(bean));
  }
}
