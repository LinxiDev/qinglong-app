import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:qinglong_app/base/base_viewmodel.dart';
import 'package:qinglong_app/base/http/http.dart';
import 'package:qinglong_app/base/single_account_page.dart';
import 'package:qinglong_app/base/sp_const.dart';
import 'package:qinglong_app/module/home/system_bean.dart';
import 'package:qinglong_app/module/home/version_history_bean.dart';
import 'package:qinglong_app/module/task/task_bean.dart';
import 'package:qinglong_app/utils/extension.dart';
import 'package:qinglong_app/utils/sp_utils.dart';

import '../../main.dart';

Map<int, int> sort = {0: 0, 5: 1, 3: 2, 1: 3, 4: 4};

class TaskViewModel extends BaseViewModel {
  static const String allStr = "全部";
  static const String runningStr = "运行中";
  static const String idleStr = "空闲中";
  static const String notScriptStr = "拉库";
  static const String disableStr = "已禁用";

  List<TaskBean> list = [];
  List<TaskBean> running = [];
  List<TaskBean> idle = [];
  List<TaskBean> notScripts = [];
  List<TaskBean> disabled = [];

  @override
  void retry(BuildContext context, {bool showLoading = true}) {
    _retryWithVersionRefresh(context, showLoading);
  }

  /// 重试前先刷新面板版本：启动时 /api/system 失败会把版本置为「未知」，
  /// 只重拉任务列表仍会走错接口，必须先把版本探测回来。
  Future<void> _retryWithVersionRefresh(
    BuildContext context,
    bool showLoading,
  ) async {
    await _refreshSystemVersion(context);
    if (!context.mounted) {
      return;
    }
    if (!_hasKnownVersion(context)) {
      failed("获取版本号失败，请重试", notify: true);
      return;
    }
    await loadData(context, showLoading);
  }

  bool _hasKnownVersion(BuildContext context) {
    final int accountIndex = SingleAccountPageState.of(context)?.index ?? 0;
    if (!getIt.isRegistered<SystemBean>(
      instanceName: accountIndex.toString(),
    )) {
      return false;
    }
    return getIt<SystemBean>(instanceName: accountIndex.toString())
            .versionCode >
        0;
  }

  Future<bool> _refreshSystemVersion(BuildContext context) async {
    try {
      final response = await SingleAccountPageState.ofApi(context).system();
      if (!context.mounted) {
        return false;
      }
      final String? version = response.bean?.version;
      if (!response.success || version == null || version.isEmpty) {
        return false;
      }
      SingleAccountPageState.of(context)?.registerSystemBean(version, true);
      // 同步历史，避免下次启动再次沿用错误版本
      final String? host = SingleAccountPageState.ofUserInfo(context).host;
      if (host != null && host.isNotEmpty) {
        final String raw = SpUtil.getString(
          spVersioCodeHistory,
          defValue: "[]",
        );
        final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
        list.removeWhere((e) => e is Map && e["host"] == host);
        list.add(VersionHistoryBean(host: host, version: version).toJson());
        SpUtil.putString(spVersioCodeHistory, jsonEncode(list));
      }
      return true;
    } catch (e) {
      logger.e(e);
      return false;
    }
  }

  bool runAllTasked = false;

  /// 分页与视图筛选（对齐官方 GET /crons?page&size&searchValue&filters）
  static const int pageSize = 20;
  int page = 1;
  int total = 0;
  bool hasMore = true;
  bool loadingMore = false;
  String lastSearch = "";

  /// 当前 Tab：0 全部 / 1 运行中 / 2 空闲中 / 3 已禁用
  int currentTab = 0;

  /// 服务端状态筛选（filters）从 v2.16.2 起才可靠生效
  bool _supportsServerFilters = true;

  /// Tab 切换时仅列表区显示 loading，保持搜索框与状态栏可交互
  bool tabLoading = false;

  /// 请求令牌：快速切换状态/搜索时丢弃过期响应
  int _requestSeq = 0;

  Map<String, dynamic>? _tabFilters() {
    if (currentTab == 1) {
      // 运行中（status 0）；面板会自动排除 isDisabled
      return {
        "status": [0],
      };
    }
    if (currentTab == 2) {
      // 空闲中（status 1）
      return {
        "status": [1],
      };
    }
    if (currentTab == 3) {
      // 已禁用（status 2，面板联动 isDisabled=1）
      return {
        "status": [2],
      };
    }
    return null;
  }

  List<TaskBean> get _currentList {
    switch (currentTab) {
      case 1:
        return running;
      case 2:
        return idle;
      case 3:
        return disabled;
      default:
        return list;
    }
  }

  /// 任务列表失败文案：服务端有明确提示时保留，空提示才兜底
  String _taskListMessage(String? message) {
    if (message == null || message.isEmpty) {
      return "获取任务列表失败，请重试";
    }
    return message;
  }

  Future<void> loadData(
    BuildContext context, [
    isLoading = true,
    String? search,
    int? tab,
  ]) async {
    if (search != null) {
      lastSearch = search;
    }
    if (tab != null) {
      currentTab = tab;
    }
    // 生命周期回调可能在注册表未就绪时到达（测试 teardown、登出瞬间等）
    final int accountIndex = SingleAccountPageState.of(context)?.index ?? 0;
    if (!getIt.isRegistered<SystemBean>(
      instanceName: accountIndex.toString(),
    )) {
      tabLoading = false;
      // 切 Tab 后注册表失效时也要结束局部 loading，避免一直转圈
      if (currentState == PageState.content) {
        success();
      }
      return;
    }
    SystemBean systemBean = getIt<SystemBean>(
      instanceName: accountIndex.toString(),
    );
    if (systemBean.versionCode == 0) {
      // 版本未知时自动重新探测一次，避免仅因 /api/system 抖动导致任务列表不可用
      await _refreshSystemVersion(context);
      if (!context.mounted) {
        return;
      }
      if (getIt.isRegistered<SystemBean>(
        instanceName: accountIndex.toString(),
      )) {
        systemBean = getIt<SystemBean>(instanceName: accountIndex.toString());
      }
    }
    if (systemBean.versionCode == 0) {
      // 仍未知时按新版分页接口尝试；接口不可用会走失败提示
      systemBean = SystemBean(version: "2.13.9", fromAutoGet: false);
    }
    _supportsServerFilters = systemBean.isUpperVersion2_16_2();
    if (isLoading && list.isEmpty) {
      loading(notify: true);
    }
    final int requestSeq = ++_requestSeq;

    if (systemBean.isUpperVersion2_13_9()) {
      // v2.13.9 ~ v2.16.1 的 filters 尚不可用，改为一次拉取后在本地分 Tab
      final bool localFilter = !_supportsServerFilters;
      var temp = await SingleAccountPageState.ofApi(context).crons2_13_09(
        page: 1,
        size: localFilter ? 1000 : pageSize,
        search: lastSearch,
        filters: localFilter ? null : _tabFilters(),
      );
      if (requestSeq != _requestSeq) {
        return;
      }
      if (temp.success && temp.bean != null) {
        final List<TaskBean> data = temp.bean?.data ?? [];
        list.clear();
        list.addAll(data);
        page = 1;
        final int? serverTotal = temp.bean?.total;
        total = localFilter ? data.length : (serverTotal ?? data.length);
        hasMore = localFilter
            ? false
            : (serverTotal != null
                  ? data.length < serverTotal
                  : data.length >= pageSize);
        if (localFilter) {
          // sortList 同时会把 running / idle / disabled 按状态重新填充
          if (context.mounted) {
            sortList(context);
          }
        } else if (currentTab == 1) {
          running.clear();
          running.addAll(data);
        } else if (currentTab == 2) {
          idle.clear();
          idle.addAll(data);
        } else if (currentTab == 3) {
          disabled.clear();
          disabled.addAll(data);
        } else if (context.mounted) {
          sortList(context);
        }
        tabLoading = false;
        // 列表为空也保持 content：状态栏常驻，空态由列表区展示
        success();
        if (MultiAccountPageState.actionRunAll ==
                MultiAccountPageState.useAction() &&
            !runAllTasked) {
          runAllTasked = true;
          if (context.mounted) {
            runAllTasks(context);
          }
        }
      } else {
        list.clear();
        tabLoading = false;
        final String message = _taskListMessage(temp.message);
        if (currentTab == 0) {
          failed(message, notify: true);
        } else {
          // 切 Tab 失败时保留状态栏，仅提示错误
          failToast(message, notify: true);
        }
      }
    } else {
      HttpResponse<List<TaskBean>> result = await SingleAccountPageState.ofApi(
        context,
      ).crons();
      if (requestSeq != _requestSeq) {
        return;
      }
      if (result.success && result.bean != null) {
        list.clear();
        list.addAll(result.bean!);
        hasMore = false;
        if (context.mounted) {
          sortList(context);
        }
        tabLoading = false;
        success();
        if (MultiAccountPageState.actionRunAll ==
                MultiAccountPageState.useAction() &&
            !runAllTasked) {
          runAllTasked = true;
          if (context.mounted) {
            runAllTasks(context);
          }
        }
      } else {
        list.clear();
        tabLoading = false;
        final String message = _taskListMessage(result.message);
        if (currentTab == 0) {
          failed(message, notify: true);
        } else {
          failToast(message, notify: true);
        }
      }
    }
  }

  /// 加载下一页（列表滚动到底部时触发）
  /// 切换 Tab：清空旧数据并立即进入 loading，避免弱网下继续展示上一个 Tab
  Future<void> switchTab(BuildContext context, int index, String search) async {
    if (currentTab == index) {
      return;
    }
    currentTab = index;
    list.clear();
    running.clear();
    idle.clear();
    disabled.clear();
    lastSearch = search;
    page = 1;
    hasMore = true;
    // 仅列表区 loading，避免整页（含状态栏）被替换导致无法继续切换
    tabLoading = true;
    success();
    await loadData(context, false, search, index);
  }

  Future<void> loadMore(BuildContext context) async {
    if (loadingMore || !hasMore || currentTab == 2) {
      return;
    }
    if (!_supportsServerFilters) {
      return;
    }
    loadingMore = true;
    final int tabAtRequest = currentTab;
    final int pageAtRequest = page;
    final temp = await SingleAccountPageState.ofApi(context).crons2_13_09(
      page: page + 1,
      size: pageSize,
      search: lastSearch,
      filters: _tabFilters(),
    );
    loadingMore = false;
    // Tab 已切换或列表已重载时丢弃过期分页结果，避免写错列表
    if (tabAtRequest != currentTab || pageAtRequest != page) {
      return;
    }
    if (temp.success && temp.bean != null) {
      final List<TaskBean> items = temp.bean?.data ?? [];
      final int? serverTotal = temp.bean?.total;
      if (serverTotal != null) {
        total = serverTotal;
      }
      if (items.isNotEmpty) {
        page++;
        _currentList.addAll(items);
        hasMore = serverTotal != null
            ? _currentList.length < serverTotal
            : items.length >= pageSize;
        if (!identical(_currentList, list)) {
          list.addAll(items);
        }
        if (currentTab == 0 && context.mounted) {
          sortList(context);
        }
      }
      success();
    } else {
      hasMore = false;
      failed(_taskListMessage(temp.message), notify: true);
    }
  }

  void sortList(BuildContext context) {
    //2.14.0之后就不需要排序
    if (!getIt<SystemBean>(
      instanceName: (SingleAccountPageState.of(context)?.index ?? 0).toString(),
    ).isUpperVersion2_14_0()) {
      List<TaskBean> p = [];
      List<TaskBean> r = [];
      List<TaskBean> d = [];
      for (int i = 0; i < list.length; i++) {
        if (list[i].isPinned == 1) {
          p.add(list.removeAt(i));
          i--;
          continue;
        }

        if (list[i].status == 0) {
          r.add(list.removeAt(i));
          i--;
          continue;
        }
        if (list[i].isDisabled == 1) {
          d.add(list.removeAt(i));
          i--;
          continue;
        }
      }

      p.sort((TaskBean a, TaskBean b) {
        bool c = DateTime.fromMillisecondsSinceEpoch(a.created ?? 0)
            .isBefore(DateTime.fromMillisecondsSinceEpoch(b.created ?? 0));
        if (c == true) {
          return 1;
        }
        return -1;
      });

      p.sort((a, b) {
        return (a.isDisabled ?? 0) - (b.isDisabled ?? 0);
      });

      p.sort((a, b) {
        if (a.status == 0 && b.status == 0) {
          bool c = DateTime.fromMillisecondsSinceEpoch(a.created ?? 0)
              .isBefore(DateTime.fromMillisecondsSinceEpoch(b.created ?? 0));
          if (c == true) {
            return 1;
          }
          return -1;
        } else {
          return (a.status ?? 0) - (b.status ?? 0);
        }
      });

      r.sort((a, b) {
        bool c = DateTime.fromMillisecondsSinceEpoch(a.created ?? 0)
            .isBefore(DateTime.fromMillisecondsSinceEpoch(b.created ?? 0));
        if (c == true) {
          return 1;
        }
        return -1;
      });

      d.sort((a, b) {
        bool c = DateTime.fromMillisecondsSinceEpoch(a.created ?? 0)
            .isBefore(DateTime.fromMillisecondsSinceEpoch(b.created ?? 0));
        if (c == true) {
          return 1;
        }
        return -1;
      });

      list.sort((a, b) {
        bool c = DateTime.fromMillisecondsSinceEpoch(a.created ?? 0)
            .isBefore(DateTime.fromMillisecondsSinceEpoch(b.created ?? 0));
        if (c == true) {
          return 1;
        }
        return -1;
      });

      list.insertAll(0, r);
      list.insertAll(0, p);
      list.addAll(d);
    }
    running.clear();
    running.addAll(list.where((element) => element.status == 0));
    idle.clear();
    idle.addAll(list.where((element) => element.status == 1));
    notScripts.clear();
    notScripts.addAll(
      list.where(
        (element) =>
            (element.command != null &&
            (element.command!.startsWith("ql repo") ||
                element.command!.startsWith("ql raw"))),
      ),
    );

    disabled.clear();
    disabled.addAll(list.where((element) => element.isDisabled == 1));
  }

  Future<void> runCrons(BuildContext context, List<String> crons) async {
    HttpResponse<NullResponse> result = await SingleAccountPageState.ofApi(
      context,
    ).startTasks(crons);
    if (result.success) {
      if (context.mounted) {
        loadData(context, false);
      }
    } else {
      failToast(result.message, notify: true);
    }
  }

  Future<void> stopCrons(BuildContext context, List<String> crons) async {
    HttpResponse<NullResponse> result = await SingleAccountPageState.ofApi(
      context,
    ).stopTasks(crons);
    if (result.success) {
      if (context.mounted) {
        loadData(context, false);
      }
    } else {
      failToast(result.message, notify: true);
    }
  }

  Future<void> delCron(BuildContext context, List<String> id) async {
    HttpResponse<NullResponse> result = await SingleAccountPageState.ofApi(
      context,
    ).delTask(id);
    if (result.success) {
      "删除成功".toast();
      if (context.mounted) {
        loadData(context, false);
      }
    } else {
      failToast(result.message, notify: true);
    }
  }

  void updateBean(BuildContext context, TaskBean result) {
    loadData(context, false);
  }

  Future<void> pinTask(
    BuildContext context,
    List<String> sId,
    int isPinned,
  ) async {
    if (isPinned == 1) {
      HttpResponse<NullResponse> response = await SingleAccountPageState.ofApi(
        context,
      ).unpinTask(sId);

      if (response.success) {
        "取消置顶成功".toast();
        if (context.mounted) {
          loadData(context, false);
        }
      } else {
        failToast(response.message, notify: true);
      }
    } else {
      HttpResponse<NullResponse> response = await SingleAccountPageState.ofApi(
        context,
      ).pinTask(sId);

      if (response.success) {
        "置顶成功".toast();
        if (context.mounted) {
          loadData(context, false);
        }
      } else {
        failToast(response.message, notify: true);
      }
    }
  }

  Future<void> enableTask(
    BuildContext context,
    List<String> sId,
    int isDisabled,
  ) async {
    if (isDisabled == 0) {
      HttpResponse<NullResponse> response = await SingleAccountPageState.ofApi(
        context,
      ).disableTask(sId);

      if (response.success) {
        "禁用成功".toast();
        if (context.mounted) {
          loadData(context, false);
        }
      } else {
        failToast(response.message, notify: true);
      }
    } else {
      HttpResponse<NullResponse> response = await SingleAccountPageState.ofApi(
        context,
      ).enableTask(sId);

      if (response.success) {
        "启用成功".toast();
        if (context.mounted) {
          loadData(context, false);
        }
      } else {
        failToast(response.message, notify: true);
      }
    }
  }

  void runAllTasks(BuildContext context) {
    // 与 loadData 同理：注册表未就绪时跳过（生命周期回调路径）
    final int accountIndex = SingleAccountPageState.of(context)?.index ?? 0;
    if (!getIt.isRegistered<SystemBean>(
      instanceName: accountIndex.toString(),
    )) {
      return;
    }
    runAllTasked = true;
    List<String> ids = list
        .where((element) => element.isDisabled != 1)
        .map((e) => e.sId ?? "")
        .toList();
    "已运行${ids.length}个任务".toast();
    runCrons(context, ids);
  }
}
