import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/main.dart' as app;

import 'test_support.dart';

/// 新增定时任务：验证 名称/命令/定时规则 能提交成功并回读到列表。
///
/// 创建 `qa_ui_task_add_<runId>`，tearDown 中通过接口删除。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  qaInstallErrorHandler();

  testWidgets('新增定时任务', (WidgetTester tester) async {
    String? token;
    final String name = '${qaPrefix}task_add_${qaRunId()}';

    // 无论断言是否失败都按统一前缀清理测试任务
    addTearDown(() async {
      final String? tk = token ?? await qaLogin();
      if (tk == null) return;
      final Map<String, dynamic> created = await qaApi(
        "GET",
        "/api/crons?page=1&size=100&searchValue=$name",
        token: tk,
      );
      final List<int> cleanupIds =
          (((created["data"] as Map?)?["data"] as List?) ?? [])
              .whereType<Map>()
              .where((e) => e["name"] == name)
              .map((e) => e["id"])
              .whereType<int>()
              .toList();
      if (cleanupIds.isNotEmpty) {
        await qaApi("DELETE", "/api/crons", body: cleanupIds, token: tk);
      }
    });

    token = await qaLogin();

    app.main();
    await qaSettle(tester, 10);

    if (find.text('账号登录').evaluate().isNotEmpty) {
      // ignore: avoid_print
      print('TASK_ADD: 未登录，跳过');
      return;
    }

    await qaTapTab(tester, '定时任务');
    expect(
      find.byIcon(CupertinoIcons.add),
      findsWidgets,
      reason: '定时任务页应有新增按钮',
    );

    await tester.tap(
      find.byIcon(CupertinoIcons.add).first,
      warnIfMissed: false,
    );
    await qaSettle(tester, 4);
    expect(find.text('新增任务'), findsOneWidget, reason: '应进入新增任务页');

    final List<TextField> fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields.length, greaterThanOrEqualTo(3), reason: '应有名称/命令/定时三个输入框');

    await tester.enterText(find.byType(TextField).at(0), name);
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(1), 'echo ui_test');
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(2), '0 3 * * *');
    await tester.pump();

    await tester.tap(find.text('提交').last, warnIfMissed: false);
    await qaSettle(tester, 8);

    expect(find.text('新增任务'), findsNothing, reason: '提交成功后应返回列表');
    expect(find.text(name), findsWidgets, reason: '列表应出现新任务');
    // ignore: avoid_print
    print('TASK_ADD PASS: $name 新增成功且已返回列表');
  });
}
