import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qinglong_app/base/multi_account_userinfo_viewmodel.dart';
import 'package:qinglong_app/base/theme.dart';
import 'package:qinglong_app/base/userinfo_viewmodel.dart';
import 'package:qinglong_app/main.dart';
import 'package:qinglong_app/module/login/history_account_sheet.dart';
import 'package:qinglong_app/utils/sp_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('历史账号弹层展示同面板多用户并支持回填选择', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SpUtil.getInstance();

    if (getIt.isRegistered<MultiAccountUserInfoViewModel>()) {
      getIt.unregister<MultiAccountUserInfoViewModel>();
    }
    final MultiAccountUserInfoViewModel store = MultiAccountUserInfoViewModel();
    store.save2HistoryAccount(
      UserInfoBean(
        host: 'https://same.example',
        userName: 'alice',
        password: 'p1',
        alias: 'Alice',
      ),
    );
    store.save2HistoryAccount(
      UserInfoBean(
        host: 'https://same.example',
        userName: 'bob',
        password: 'p2',
        alias: 'Bob',
      ),
    );
    getIt.registerSingleton<MultiAccountUserInfoViewModel>(store);
    addTearDown(() {
      if (getIt.isRegistered<MultiAccountUserInfoViewModel>()) {
        getIt.unregister<MultiAccountUserInfoViewModel>();
      }
    });

    UserInfoBean? picked;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [themeProvider],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return Center(
                  child: TextButton(
                    onPressed: () async {
                      picked = await showHistoryAccountSheet(context);
                    },
                    child: const Text('打开历史账号'),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开历史账号'));
    await tester.pumpAndSettle();

    expect(find.text('历史账号'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('https://same.example · alice'), findsNothing);
    expect(find.textContaining('same.example · alice'), findsOneWidget);
    expect(find.textContaining('same.example · bob'), findsOneWidget);

    await tester.tap(find.text('Alice'));
    await tester.pumpAndSettle();
    expect(picked?.userName, 'alice');
    expect(store.historyAccounts.length, 2);
  });
}
