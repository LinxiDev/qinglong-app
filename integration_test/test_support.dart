import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglong_app/main.dart' as app;

/// 集成测试统一约定：
/// 1. 所有新增数据必须以 [qaPrefix] 开头，便于识别、统计与清理；
/// 2. 名称拼接 [qaRunId]，避免与历史残留或并发任务混淆；
/// 3. 空态断言统一搜索 [qaEmptyKeyword]，不依赖面板默认是否为空；
/// 4. 新增数据一律在 addTearDown/finally 中清理，成功失败都执行。
const String qaPrefix = 'qa_ui_';
const String qaEmptyKeyword = 'qa_ui_empty_probe';
const String qaDefaultHost = 'http://demo.qinglong.online:4433';

/// 本次运行标识（同一次测试内保持一致）
String qaRunId() => '${DateTime.now().millisecondsSinceEpoch % 1000000}';

String qaHost() => Platform.environment['QL_HOST'] ?? qaDefaultHost;

Future<Map<String, dynamic>> qaApi(
  String method,
  String path, {
  Object? body,
  String? token,
}) async {
  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest request = await client.openUrl(
      method,
      Uri.parse(qaHost() + path),
    );
    request.headers.contentType = ContentType.json;
    if (token != null) {
      request.headers.set("Authorization", "Bearer $token");
    }
    if (body != null) {
      request.write(jsonEncode(body));
    }
    final HttpClientResponse response = await request.close();
    final String text = await utf8.decoder.bind(response).join();
    final dynamic decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  } catch (_) {
    return <String, dynamic>{};
  } finally {
    client.close();
  }
}

Future<String?> qaLogin() async {
  final String preset = (Platform.environment["QL_TOKEN"] ?? "").trim();
  if (preset.isNotEmpty) return preset;
  final Map<String, dynamic> login = await qaApi(
    "POST",
    "/api/user/login",
    body: {
      "username": Platform.environment["QL_USER"] ?? "admin",
      "password": Platform.environment["QL_PASS"] ?? "123",
    },
  );
  final String? token = (login["data"] as Map?)?["token"]?.toString();
  return (token == null || token.isEmpty) ? null : token;
}

/// 桌面端缺少部分插件实现，忽略这类平台异常。
bool qaIgnorable(Object? e) {
  if (e == null) return true;
  if (e is MissingPluginException) return true;
  final String t = e.toString();
  return t.contains('MissingPlatformDirectoryException') ||
      t.contains('Unable to get application documents directory') ||
      t.contains('quick_actions') ||
      t.contains('local_auth') ||
      t.contains('webview_flutter') ||
      t.contains('fluttertoast') ||
      t.contains('showToast');
}

void qaInstallErrorHandler() {
  FlutterError.onError = (FlutterErrorDetails d) {
    if (qaIgnorable(d.exception)) return;
    FlutterError.presentError(d);
  };
}

Future<void> qaSettle(WidgetTester tester, [int seconds = 3]) async {
  for (int i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// 在当前页搜索框输入关键字（搜索框是 CupertinoTextField，用 EditableText 兼容）
Future<void> qaEnterSearch(WidgetTester tester, String keyword) async {
  final Finder fields = find.byType(EditableText).hitTestable();
  if (fields.evaluate().isEmpty) return;
  await tester.enterText(fields.first, keyword);
  await qaSettle(tester, 5);
}

Future<bool> qaTapTab(WidgetTester tester, String label) async {
  final List<Element> elements = find.text(label).evaluate().toList();
  if (elements.isEmpty) return false;
  Element? best;
  double bestDy = -1;
  for (final Element e in elements) {
    final RenderObject? ro = e.renderObject;
    if (ro is! RenderBox || !ro.hasSize) continue;
    final double dy = ro.localToGlobal(Offset.zero).dy;
    if (dy > bestDy) {
      bestDy = dy;
      best = e;
    }
  }
  if (best == null) return false;
  await tester.tap(
    find.byElementPredicate((Element e) => identical(e, best)),
    warnIfMissed: false,
  );
  await qaSettle(tester, 4);
  return true;
}

/// 启动应用并自动保护 [ErrorWidget.builder]。
///
/// lib/main.dart 的 main() 会全局覆盖 ErrorWidget.builder 以展示自定义错误页，
/// 集成测试 binding 会在 postTest 校验该静态值未被测试改动，否则报：
/// "The value of ErrorWidget.builder was changed by the test."
///
/// 通过 addTearDown 恢复，保证断言失败、提前 return 等所有退出路径都会还原；
/// testWidgets 中测试体内注册的 tearDown 会先于 binding.postTest 执行。
void qaLaunchApp() {
  final ErrorWidgetBuilder originalBuilder = ErrorWidget.builder;
  addTearDown(() {
    ErrorWidget.builder = originalBuilder;
  });
  app.main();
}
