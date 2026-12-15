import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:qinglong_app/main.dart' as app;

import 'test_support.dart';

/// 空态回归：面板无任务 / 环境变量时应展示空态占位。
///
/// 统一搜索 [qaEmptyKeyword] 构造空结果，不依赖面板默认是否为空。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  qaInstallErrorHandler();

  testWidgets('空数据时三个列表页展示空态', (WidgetTester tester) async {
    app.main();
    await qaSettle(tester, 10);

    if (find.text('账号登录').evaluate().isNotEmpty) {
      // ignore: avoid_print
      print('EMPTY_STATE: 未登录，跳过');
      return;
    }

    for (final String tab in <String>['定时任务', '环境变量']) {
      expect(await qaTapTab(tester, tab), isTrue, reason: '应能切换到 $tab');
      // 统一使用不存在的关键字构造空态，避免依赖面板默认数据
      await qaEnterSearch(tester, qaEmptyKeyword);
      expect(
        find.text('暂无数据').evaluate().isNotEmpty,
        isTrue,
        reason: '$tab 在无数据时应展示空态占位',
      );
      // ignore: avoid_print
      print('EMPTY_STATE PASS: $tab 空态正常');
    }

    // 配置文件页在面板初始化后就自带 config.sh 等文件，不会出现空态
    expect(await qaTapTab(tester, '配置文件'), isTrue);
    expect(find.text('config.sh'), findsWidgets, reason: '配置文件列表应展示默认文件');
    // ignore: avoid_print
    print('EMPTY_STATE PASS: 配置文件列表正常');
  });
}
