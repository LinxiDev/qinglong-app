import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:qinglong_app/base/multi_account_userinfo_viewmodel.dart';
import 'package:qinglong_app/base/sp_const.dart';
import 'package:qinglong_app/base/userinfo_viewmodel.dart';
import 'package:qinglong_app/utils/sp_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SpUtil.getInstance();
    await SpUtil.putInt(spVIP, typeSVIP);
    await SpUtil.putInt(spAccountCount, 5);
    await SpUtil.putBool(spSingleInstance, false);
    MultiAccountUserInfoViewModel.maxAccount = 5;
  });

  setUp(() async {
    await SpUtil.putString(spTokenBeanList, '[]');
    await SpUtil.putString(spLoginHistory, '[]');
    await SpUtil.putBool(spSingleInstance, false);
    await SpUtil.putInt(spVIP, typeSVIP);
    await SpUtil.putInt(spAccountCount, 5);
    MultiAccountUserInfoViewModel.maxAccount = 5;
  });

  test('启动时过滤退出遗留的空槽位并保留有效账号', () async {
    final List<Map<String, dynamic>> raw = <Map<String, dynamic>>[
      TokenBean(
        token: 'token-a',
        host: 'https://a.example',
        alias: 'A',
        userName: 'alice',
      ).toJson(),
      // 旧版本退出登录后会留下 host 非空、token 为空的占位项
      TokenBean(
        token: '',
        host: 'https://logged-out.example',
        alias: '旧账号',
      ).toJson(),
      TokenBean(token: null, host: null).toJson(),
      TokenBean(
        token: 'token-b',
        host: 'https://b.example',
        alias: 'B',
        userName: 'bob',
      ).toJson(),
    ];
    await SpUtil.putString(spTokenBeanList, jsonEncode(raw));

    final MultiAccountUserInfoViewModel store = MultiAccountUserInfoViewModel();

    expect(store.tokenBeans.length, 2);
    expect(store.activeSlotIndices, <int>[0, 1]);
    expect(store.tokenBeans[0].userName, 'alice');
    expect(store.tokenBeans[1].host, 'https://b.example');
    expect(
      jsonDecode(SpUtil.getString(spTokenBeanList)) as List<dynamic>,
      hasLength(2),
      reason: '规范化后的有效槽位应写回本地',
    );
  });

  test('退出/移除空槽位不压缩索引，容量与添加槽位按有效账号计算', () async {
    final MultiAccountUserInfoViewModel store = MultiAccountUserInfoViewModel();
    store.updateToken(
      0,
      'https://a.example',
      'token-a',
      false,
      'A',
      userName: 'alice',
    );
    store.updateToken(
      1,
      'https://b.example',
      'token-b',
      false,
      'B',
      userName: 'bob',
    );
    expect(store.activeSlotIndices, <int>[0, 1]);
    expect(store.firstFreeSlot(), 2);

    store.removeTokenBean(0);
    expect(store.tokenBeans.length, 2, reason: '运行期槽位保持固定索引');
    expect(store.activeSlotIndices, <int>[1]);
    expect(store.activeSlotCount, 1);
    expect(store.firstFreeSlot(), 0);
    expect(store.hasOtherActiveSlot(0), isTrue);
    expect(store.hasOtherActiveSlot(1), isFalse);

    store.updateToken(
      0,
      'https://c.example',
      'token-c',
      false,
      'C',
      userName: 'carol',
    );
    expect(store.activeSlotIndices, <int>[0, 1]);
    expect(store.tokenBeans[0].userName, 'carol');
  });

  test('同一面板不同用户名各自保留历史记录并可精确移除', () async {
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

    expect(store.historyAccounts.length, 2);
    expect(
      store.historyAccounts.map((UserInfoBean e) => e.userName).toList(),
      containsAll(<String>['alice', 'bob']),
    );

    store.save2HistoryAccount(
      UserInfoBean(
        host: 'https://same.example',
        userName: 'alice',
        password: 'p1-new',
        alias: 'Alice2',
      ),
    );
    expect(store.historyAccounts.length, 2);
    expect(
      store.historyAccounts
          .firstWhere((UserInfoBean e) => e.userName == 'alice')
          .alias,
      'Alice2',
    );

    store.removeHistoryAccount('https://same.example', userName: 'alice');
    expect(store.historyAccounts.length, 1);
    expect(store.historyAccounts.single.userName, 'bob');
  });
}
