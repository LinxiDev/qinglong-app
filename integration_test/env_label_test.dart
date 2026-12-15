import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:qinglong_app/main.dart' as app;

import 'test_support.dart';

/// 环境变量标签回归（需可登录的真实面板）。
///
/// 直接用 HTTP 创建变量并设置 #qa 标签，UI 断言尽力而为，
/// 测试结束删除临时变量。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  qaInstallErrorHandler();

  testWidgets('环境变量标签', (WidgetTester tester) async {
    List<int> ids = [];
    String? token;
    final String envName = '${qaPrefix}env_label_${qaRunId()}';

    // 不论断言是否通过，都按名称清理本次新增的环境变量
    addTearDown(() async {
      final String? tk = token ?? await qaLogin();
      if (tk == null) return;
      final Map<String, dynamic> result = await qaApi(
        "GET",
        "/api/envs?searchValue=$envName",
        token: tk,
      );
      final List<int> cleanupIds = ((result["data"] as List?) ?? [])
          .whereType<Map>()
          .where((e) => e["name"] == envName)
          .map((e) => e["id"])
          .whereType<int>()
          .toList();
      if (cleanupIds.isNotEmpty) {
        await qaApi("DELETE", "/api/envs", body: cleanupIds, token: tk);
      }
    });

    try {
      token = await qaLogin();
      if (token == null || token.isEmpty) {
        // ignore: avoid_print
        print('ENV_LABEL: 面板登录失败，跳过');
        return;
      }

      await qaApi(
        "POST",
        "/api/envs",
        body: [
          {"name": envName, "value": "1", "remarks": "qa automation"},
        ],
        token: token,
      );
      final Map<String, dynamic> envList = await qaApi(
        "GET",
        "/api/envs?searchValue=$envName",
        token: token,
      );
      final List<dynamic> envs = (envList["data"] as List?) ?? [];
      ids = envs
          .whereType<Map>()
          .where((e) => e["name"] == envName)
          .map((e) => e["id"])
          .whereType<int>()
          .toList();
      expect(ids.isNotEmpty, isTrue, reason: '测试变量应创建成功');

      /// 设置标签并验证接口返回
      await qaApi(
        "POST",
        "/api/envs/labels",
        body: {
          "ids": ids,
          "labels": ["qa"],
        },
        token: token,
      );
      final Map<String, dynamic> labeled = await qaApi(
        "GET",
        "/api/envs?searchValue=$envName",
        token: token,
      );
      final List<dynamic> labeledEnvs = (labeled["data"] as List?) ?? [];
      final Map? bean = labeledEnvs
          .whereType<Map>()
          .where((e) => e["name"] == envName)
          .firstOrNull;
      expect(bean, isNotNull, reason: '应能查询到测试变量');
      expect(
        (bean!["labels"] as List?)?.contains("qa"),
        isTrue,
        reason: '变量 labels 应包含 qa',
      );

      app.main();
      await qaSettle(tester, 12);

      if (find.text('账号登录').evaluate().isNotEmpty) {
        // ignore: avoid_print
        print('ENV_LABEL: 应用未登录，跳过 UI 断言');
        return;
      }

      await qaTapTab(tester, '环境变量');
      await qaSettle(tester, 5);
      expect(
        find.textContaining(envName, findRichText: true).evaluate().isNotEmpty,
        isTrue,
        reason: '环境变量列表应展示测试变量',
      );
      expect(
        find.textContaining('#qa', findRichText: true).evaluate().isNotEmpty,
        isTrue,
        reason: '变量行应展示 #qa 标签',
      );

      // ignore: avoid_print
      print('ENV_LABEL PASS: 变量与标签正常');
    } finally {
      if (ids.isNotEmpty && token != null) {
        await qaApi("DELETE", "/api/envs", body: ids, token: token);
      }
    }
  });
}
