import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:qinglong_app/base/base_viewmodel.dart';
import 'package:qinglong_app/base/http/http.dart';
import 'package:qinglong_app/base/single_account_page.dart';
import 'package:qinglong_app/utils/extension.dart';

class AppKeyViewModel extends BaseViewModel {
  List<Map<String, dynamic>> list = [];

  @override
  void retry(BuildContext context, {bool showLoading = true}) {
    loadData(context, showLoading);
  }

  Future<void> loadData(BuildContext context, [isLoading = true]) async {
    if (isLoading && list.isEmpty) {
      loading(notify: true);
    }

    HttpResponse<String> result = await SingleAccountPageState.ofApi(context)
        .appKeys();

    if (result.success && result.bean != null) {
      list.clear();

      List<dynamic>? tempList = jsonDecode(result.bean ?? "[]");

      if (tempList != null && tempList.isNotEmpty) {
        for (int i = 0; i < tempList.length; i++) {
          list.add(tempList[i] as Map<String, dynamic>);
        }
        success();
      } else {
        empty(notify: true);
      }
    } else {
      list.clear();
      if (result.code == 404) {
        failed(result.message, notify: true);
      } else {
        failed(result.message, notify: true);
      }
    }
  }

  Future<void> delAppKey(BuildContext context, dynamic id) async {
    HttpResponse<NullResponse> result = await SingleAccountPageState.ofApi(
      context,
    ).deleteAppKey([id]);
    if (result.success) {
      "删除成功".toast();
      if (context.mounted) {
        loadData(context, false);
      }
    } else {
      failToast(result.message, notify: true);
    }
  }

  Future<void> resetAppKey(BuildContext context, dynamic id) async {
    HttpResponse<NullResponse> result = await SingleAccountPageState.ofApi(
      context,
    ).resetAppKey(id);
    if (result.success) {
      "重置成功".toast();
      if (context.mounted) {
        loadData(context, false);
      }
    } else {
      failToast(result.message, notify: true);
    }
  }

  /// 应用密钥权限范围，与青龙官方前端 config.ts 的 scopes 保持一致。
  static const Map<String, String> scopeLabels = <String, String>{
    "crons": "定时任务",
    "crons:read": "定时任务（只读）",
    "envs": "环境变量",
    "envs:read": "环境变量（只读）",
    "subscriptions": "订阅管理",
    "subscriptions:read": "订阅管理（只读）",
    "configs": "配置文件",
    "configs:read": "配置文件（只读）",
    "scripts": "脚本管理",
    "scripts:read": "脚本（只读）",
    "logs": "日志管理",
    "logs:read": "日志管理（只读）",
    "dependencies": "依赖管理",
    "dependencies:read": "依赖管理（只读）",
    "system": "系统信息",
    "dashboard": "仪表盘",
    "dashboard:read": "仪表盘（只读）",
  };

  static const Map<String, String> _scopeKeysByLabel = <String, String>{
    "定时任务": "crons",
    "定时任务（只读）": "crons:read",
    "环境变量": "envs",
    "环境变量（只读）": "envs:read",
    "订阅管理": "subscriptions",
    "订阅管理（只读）": "subscriptions:read",
    "配置文件": "configs",
    "配置文件（只读）": "configs:read",
    "脚本管理": "scripts",
    "脚本（只读）": "scripts:read",
    "日志管理": "logs",
    "日志管理（只读）": "logs:read",
    "依赖管理": "dependencies",
    "依赖管理（只读）": "dependencies:read",
    "系统信息": "system",
    "仪表盘": "dashboard",
    "仪表盘（只读）": "dashboard:read",
  };

  static List<String> getScopeNames(List<dynamic>? scopeKeys) {
    if (scopeKeys == null) return [];
    return scopeKeys
        .map((dynamic e) {
          final String key = e.toString();
          return scopeLabels[key] ?? key;
        })
        .where((String e) => e.isNotEmpty)
        .toList();
  }

  static List<String> getScopeKeys(List<String> scopeNames) {
    // 未知名称按原始 scope key 保留，兼容面板新增但 App 尚未内置中文名的权限
    return scopeNames
        .map((String e) => _scopeKeysByLabel[e] ?? e)
        .where((String e) => e.isNotEmpty)
        .toList();
  }
}
