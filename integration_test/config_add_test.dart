import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/main.dart' as app;

import 'test_support.dart';

/// 配置文件新增页回归（需已登录的真实面板）。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  qaInstallErrorHandler();

  testWidgets('配置文件新增页', (WidgetTester tester) async {
    app.main();
    await qaSettle(tester, 10);

    if (find.text('账号登录').evaluate().isNotEmpty) {
      // ignore: avoid_print
      print('CFG_ADD: 未登录，跳过');
      return;
    }

    await qaTapTab(tester, '配置文件');
    expect(
      find.byIcon(CupertinoIcons.add),
      findsWidgets,
      reason: '配置文件页应存在右上角新增按钮',
    );

    await tester.tap(
      find.byIcon(CupertinoIcons.add).first,
      warnIfMissed: false,
    );
    await qaSettle(tester, 4);

    expect(find.text('新增配置文件'), findsOneWidget, reason: '应进入新增配置文件页');
    expect(find.byType(TextField), findsWidgets, reason: '新增页应有名称输入框');
    expect(find.text('提交'), findsWidgets, reason: '新增页应有提交按钮');

    // ignore: avoid_print
    print('CFG_ADD PASS: 新增配置文件页渲染正常（名称输入框 + 提交）');
  });
}
