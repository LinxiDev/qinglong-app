import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/base/multi_account_userinfo_viewmodel.dart';
import 'package:qinglong_app/base/sp_const.dart';
import 'package:qinglong_app/base/theme.dart';
import 'package:qinglong_app/base/userinfo_viewmodel.dart';
import 'package:qinglong_app/main.dart';
import 'package:qinglong_app/module/others/change_account_page.dart';
import 'package:qinglong_app/utils/sp_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('切换身份页只展示有效账号并保留添加账号入口', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SpUtil.getInstance();
    await SpUtil.putInt(spVIP, typeSVIP);
    await SpUtil.putInt(spAccountCount, 5);
    await SpUtil.putBool(spSingleInstance, false);
    MultiAccountUserInfoViewModel.maxAccount = 5;

    if (getIt.isRegistered<MultiAccountUserInfoViewModel>()) {
      getIt.unregister<MultiAccountUserInfoViewModel>();
    }
    final MultiAccountUserInfoViewModel store = MultiAccountUserInfoViewModel();
    store.updateToken(
      0,
      'https://a.example',
      'token-a',
      false,
      'Alice',
      userName: 'alice',
    );
    store.updateToken(
      2,
      'https://b.example',
      'token-b',
      false,
      'Bob',
      userName: 'bob',
    );
    getIt.registerSingleton<MultiAccountUserInfoViewModel>(store);

    for (final int i in <int>[0, 1, 2]) {
      final String name = i.toString();
      if (getIt.isRegistered<UserInfoViewModel>(instanceName: name)) {
        getIt.unregister<UserInfoViewModel>(instanceName: name);
      }
    }
    getIt.registerSingleton<UserInfoViewModel>(
      UserInfoViewModel(
        token: 'token-a',
        host: 'https://a.example',
        alias: 'Alice',
        name: 'alice',
      ),
      instanceName: '0',
    );
    getIt.registerSingleton<UserInfoViewModel>(
      UserInfoViewModel(),
      instanceName: '1',
    );
    getIt.registerSingleton<UserInfoViewModel>(
      UserInfoViewModel(
        token: 'token-b',
        host: 'https://b.example',
        alias: 'Bob',
        name: 'bob',
      ),
      instanceName: '2',
    );
    addTearDown(() {
      if (getIt.isRegistered<MultiAccountUserInfoViewModel>()) {
        getIt.unregister<MultiAccountUserInfoViewModel>();
      }
      for (final int i in <int>[0, 1, 2]) {
        final String name = i.toString();
        if (getIt.isRegistered<UserInfoViewModel>(instanceName: name)) {
          getIt.unregister<UserInfoViewModel>(instanceName: name);
        }
      }
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [themeProvider],
        child: const MaterialApp(home: ChangeAccountPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('未命名面板'), findsNothing);
    expect(find.text('添加账号'), findsOneWidget);
    expect(find.text('左滑可移除账号'), findsOneWidget);
  });
}
