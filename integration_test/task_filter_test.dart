import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/main.dart' as app;

import 'test_support.dart';

/// 任务列表分页 + 状态 Tab 服务端筛选回归（需已登录的真实面板）。
///
/// 直接用 HTTP 预置 21 条 `qa_ui_task_<runId>_*` 任务（3 条禁用），测试结束全部删除。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  qaInstallErrorHandler();

  Future<void> dragUp(WidgetTester tester, {int times = 8}) async {
    final Size size = tester.getSize(find.byType(MaterialApp).first);
    for (int i = 0; i < times; i++) {
      await tester.dragFrom(
        Offset(size.width / 2, size.height * 0.72),
        const Offset(0, -600),
      );
      await qaSettle(tester, 1);
    }
  }

  testWidgets('任务分页与状态 Tab', (WidgetTester tester) async {
    List<int> ids = [];
    String? token;

    // 统一标识：qa_ui_task_<runId>_，本次运行的统计、UI 搜索与清理都限定在该前缀内
    final String runId = qaRunId();
    final String runPrefix = '${qaPrefix}task_${runId}_';
    final String firstName = '${runPrefix}20';
    final String lastName = '${runPrefix}0';

    // 断言失败时 finally 可能还没拿到 ids，tearDown 再按本次运行前缀兜底清理
    addTearDown(() async {
      final String? tk = token ?? await qaLogin();
      if (tk == null) return;
      final Map<String, dynamic> result = await qaApi(
        "GET",
        "/api/crons?page=1&size=100&searchValue=$runPrefix",
        token: tk,
      );
      final List<int> cleanupIds =
          (((result["data"] as Map?)?["data"] as List?) ?? [])
              .whereType<Map>()
              .where((e) => (e["name"]?.toString() ?? "").startsWith(runPrefix))
              .map((e) => e["id"])
              .whereType<int>()
              .toList();
      if (cleanupIds.isNotEmpty) {
        await qaApi("DELETE", "/api/crons", body: cleanupIds, token: tk);
      }
    });

    try {
      token = await qaLogin();
      if (token == null || token.isEmpty) {
        // ignore: avoid_print
        print('TASK_FILTER: 面板登录失败，跳过');
        return;
      }

      /// 预置数据（App 启动前完成，避免依赖页面刷新）
      for (int i = 0; i < 21; i++) {
        await qaApi(
          "POST",
          "/api/crons",
          body: {
            "name": '$runPrefix$i',
            "command": "echo $runPrefix$i",
            "schedule": "0 0 1 1 *",
          },
          token: token,
        );
      }
      final Map<String, dynamic> list = await qaApi(
        "GET",
        "/api/crons?page=1&size=100&searchValue=$runPrefix",
        token: token,
      );
      final List<dynamic> items =
          ((list["data"] as Map?)?["data"] as List?) ?? [];
      ids = items.map((e) => e["id"]).whereType<int>().toList();
      final List<int> disabled = items
          .where(
            (e) =>
                e is Map &&
                [
                  '${runPrefix}0',
                  '${runPrefix}1',
                  '${runPrefix}2',
                ].contains(e["name"]),
          )
          .map((e) => e["id"])
          .whereType<int>()
          .toList();
      expect(ids.length, greaterThanOrEqualTo(21), reason: '测试任务应创建成功');
      expect(disabled.length, 3, reason: '应找到 3 条待禁用任务');
      await qaApi("PUT", "/api/crons/disable", body: disabled, token: token);

      /// API 层断言：分页与状态筛选（不依赖 App 登录态）
      final Map<String, dynamic> page1 = await qaApi(
        "GET",
        "/api/crons?page=1&size=20&searchValue=$runPrefix",
        token: token,
      );
      final Map<String, dynamic> page1Data = Map<String, dynamic>.from(
        (page1["data"] as Map?) ?? <String, dynamic>{},
      );
      expect((page1Data["data"] as List).length, 20, reason: '每页应返回 20 条');
      expect(
        ((page1Data["total"] as num?) ?? 0).toInt(),
        greaterThanOrEqualTo(21),
        reason: 'total 应包含全部测试任务',
      );

      final Map<String, dynamic> page2 = await qaApi(
        "GET",
        "/api/crons?page=2&size=20&searchValue=$runPrefix",
        token: token,
      );
      expect(
        ((page2["data"] as Map?)?["data"] as List).isNotEmpty,
        isTrue,
        reason: '第二页应有剩余任务',
      );

      final Map<String, dynamic> idle = await qaApi(
        "GET",
        "/api/crons?page=1&size=100&searchValue=$runPrefix&filters="
            "${Uri.encodeQueryComponent(jsonEncode({
              "status": [1],
            }))}",
        token: token,
      );
      expect(
        (((idle["data"] as Map?)?["total"] as num?) ?? 0).toInt(),
        18,
        reason: '空闲中应有 18 条（21 条中禁用 3 条）',
      );

      final Map<String, dynamic> disabledFilter = await qaApi(
        "GET",
        "/api/crons?page=1&size=100&searchValue=$runPrefix&filters="
            "${Uri.encodeQueryComponent(jsonEncode({
              "status": [2],
            }))}",
        token: token,
      );
      expect(
        (((disabledFilter["data"] as Map?)?["total"] as num?) ?? 0).toInt(),
        3,
        reason: '已禁用应有 3 条',
      );

      app.main();
      await qaSettle(tester, 12);

      if (find.text('账号登录').evaluate().isNotEmpty) {
        // ignore: avoid_print
        print('TASK_FILTER: 应用未登录，跳过 UI 断言');
        return;
      }

      await qaTapTab(tester, '定时任务');
      await qaSettle(tester, 4);
      // 把列表限定到本次运行的数据，避免面板自带任务或其他运行影响分页与状态 Tab
      await qaEnterSearch(tester, runPrefix);

      /// 默认排序按创建时间倒序：首屏最后一条，第二页才出现第一条
      expect(
        find.textContaining(firstName).evaluate().isNotEmpty,
        isTrue,
        reason: '第一页应包含 $firstName',
      );
      expect(
        find.textContaining(lastName).evaluate().isEmpty,
        isTrue,
        reason: '第二页任务不应在首屏全部渲染',
      );

      await dragUp(tester);
      expect(
        find.textContaining(lastName).evaluate().isNotEmpty,
        isTrue,
        reason: '滚动到底应自动加载第二页任务',
      );

      /// 已禁用 Tab 走服务端 filters
      await qaTapTab(tester, '已禁用');
      await qaSettle(tester, 4);
      expect(
        find.textContaining(lastName).evaluate().isNotEmpty,
        isTrue,
        reason: '已禁用 Tab 应包含被禁用的 $lastName',
      );

      // ignore: avoid_print
      print('TASK_FILTER PASS: 分页与状态筛选正常');
    } finally {
      if (ids.isNotEmpty && token != null) {
        await qaApi("DELETE", "/api/crons", body: ids, token: token);
      }
    }
  });
}
