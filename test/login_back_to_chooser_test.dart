import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/base/multi_account_userinfo_viewmodel.dart';
import 'package:qinglong_app/base/theme.dart';
import 'package:qinglong_app/main.dart';
import 'package:qinglong_app/module/login/login_page.dart';
import 'package:qinglong_app/utils/sp_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('添加账号进入登录页后支持返回切换身份页', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SpUtil.getInstance();

    if (getIt.isRegistered<MultiAccountUserInfoViewModel>()) {
      getIt.unregister<MultiAccountUserInfoViewModel>();
    }
    getIt.registerSingleton<MultiAccountUserInfoViewModel>(
      MultiAccountUserInfoViewModel(),
    );
    addTearDown(() {
      if (getIt.isRegistered<MultiAccountUserInfoViewModel>()) {
        getIt.unregister<MultiAccountUserInfoViewModel>();
      }
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [themeProvider],
        child: const MaterialApp(
          home: LoginPage(
            fromAddNewAccount: true,
            returnToAccountChooser: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(CupertinoIcons.chevron_back), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.chevron_back));
    await tester.pumpAndSettle();

    expect(find.text('轻触账号以切换身份使用'), findsOneWidget);
    expect(find.text('添加账号'), findsOneWidget);
  });
}
