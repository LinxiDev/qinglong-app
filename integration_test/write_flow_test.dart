import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/main.dart' as app;

import 'test_support.dart';

/// 环境变量新增回归（需已登录的真实面板）。
///
/// 断言提交成功后新增页自动关闭且列表出现新变量。
/// 变量名统一为 `qa_ui_env_add_<runId>`，tearDown 中通过接口删除。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  qaInstallErrorHandler();

  testWidgets('环境变量新增', (WidgetTester tester) async {
    app.main();
    await qaSettle(tester, 10);

    if (find.text('账号登录').evaluate().isNotEmpty) {
      // ignore: avoid_print
      print('ENV_ADD: 未登录，跳过');
      return;
    }

    await qaTapTab(tester, '环境变量');
    expect(
      find.byIcon(CupertinoIcons.add),
      findsWidgets,
      reason: '环境变量页应存在右上角新增按钮',
    );

    await tester.tap(
      find.byIcon(CupertinoIcons.add).first,
      warnIfMissed: false,
    );
    await qaSettle(tester, 3);
    expect(find.text('新增环境变量'), findsOneWidget, reason: '应进入新增环境变量页');
    expect(
      find.byType(TextField).evaluate().length,
      greaterThanOrEqualTo(2),
      reason: '表单应有名称与值两个输入框',
    );

    final String runId = qaRunId();
    final String envName = '${qaPrefix}env_add_$runId';
    final String envValue = '${qaPrefix}value_$runId';

    // 无论断言是否通过都删除本次新增的变量
    addTearDown(() async {
      final String? token = await qaLogin();
      if (token == null) return;
      final Map<String, dynamic> result = await qaApi(
        "GET",
        "/api/envs?searchValue=$envName",
        token: token,
      );
      final List<int> ids = ((result["data"] as List?) ?? [])
          .whereType<Map>()
          .where((e) => e["name"] == envName)
          .map((e) => e["id"])
          .whereType<int>()
          .toList();
      if (ids.isNotEmpty) {
        await qaApi("DELETE", "/api/envs", body: ids, token: token);
      }
    });

    await tester.enterText(find.byType(TextField).at(0), envName);
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(1), envValue);
    await tester.pump();
    await tester.tap(find.text('提交').last, warnIfMissed: false);
    await qaSettle(tester, 8);

    expect(find.text('新增环境变量'), findsNothing, reason: '提交成功后应自动返回列表页');
    // 列表里名称可能被高亮文本包裹，这里用唯一的值做断言
    expect(find.text(envValue), findsWidgets, reason: '列表应出现新增变量');
    // ignore: avoid_print
    print('ENV_ADD PASS: $envName 新增成功且已返回列表');

    // 长按打开操作菜单，确认菜单项渲染正常后关闭
    await tester.longPress(find.text(envValue).first);
    await qaSettle(tester, 2);
    expect(find.text('重命名变量名'), findsWidgets, reason: '长按应弹出操作菜单');
    final Finder barrier = find.byType(ModalBarrier);
    if (barrier.evaluate().isNotEmpty) {
      await tester.tap(barrier.last, warnIfMissed: false);
      await qaSettle(tester, 2);
    }
    expect(find.text('重命名变量名'), findsNothing, reason: '菜单应可关闭');
    // ignore: avoid_print
    print('ENV_MENU PASS: 长按菜单打开/关闭正常');
  });
}
