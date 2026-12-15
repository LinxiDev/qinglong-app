import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:qinglong_app/main.dart' as app;
import 'package:qinglong_app/module/code_editor/codemirror/io.dart';

import 'test_support.dart';

/// 配置文件编辑页：Android/iOS/桌面统一使用 re_editor 原生编辑器，
/// 页面可打开、内容进入编辑器、可正常返回，而不是抛异常或展示空白。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  qaInstallErrorHandler();

  testWidgets('配置文件编辑页（原生编辑器）', (WidgetTester tester) async {
    app.main();
    await qaSettle(tester, 10);

    if (find.text('账号登录').evaluate().isNotEmpty) {
      // ignore: avoid_print
      print('CFG_EDIT: 未登录，跳过');
      return;
    }

    await qaTapTab(tester, '配置文件');
    final Finder configSh = find.text('config.sh');
    expect(configSh, findsWidgets, reason: '配置文件列表应有 config.sh');

    // 双击进入编辑器（内容可能仍在加载，未打开则重试）
    for (int i = 0; i < 4; i++) {
      await tester.tap(configSh.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(configSh.first, warnIfMissed: false);
      await qaSettle(tester, 4);
      if (find.text('编辑config.sh').evaluate().isNotEmpty) break;
    }

    expect(find.text('编辑config.sh'), findsOneWidget, reason: '应进入配置编辑页');

    // 原生编辑器为自绘组件，无 TextField；内容经 onCreate → setValue 进入控制器
    final CodeMirrorViewState state = tester.state<CodeMirrorViewState>(
      find.byType(CodeMirrorView),
    );
    expect(
      state.debugText.contains('#!/') || state.debugText.contains('export'),
      isTrue,
      reason: '编辑器应持有配置文件内容',
    );
    // ignore: avoid_print
    print('CFG_EDIT PASS: 编辑器内容长度=${state.debugText.length}');

    // 返回列表
    await tester.tap(
      find.byIcon(CupertinoIcons.left_chevron).first,
      warnIfMissed: false,
    );
    await qaSettle(tester, 3);
    expect(find.text('编辑config.sh'), findsNothing, reason: '应返回配置文件列表');
  });
}
