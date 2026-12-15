import 'package:flutter_test/flutter_test.dart';
import 'package:qinglong_app/module/appkey/appkey_viewmodel.dart';
import 'package:qinglong_app/module/setting/system_option_options.dart';

void main() {
  test('官方时区列表完整且无重复', () {
    expect(kQinglongTimezones.length, 446);
    expect(kQinglongTimezones.toSet().length, kQinglongTimezones.length);
    expect(kQinglongTimezones, contains('UTC'));
    expect(kQinglongTimezones, contains('Asia/Shanghai'));
  });

  test('面板语言选项与官方一致', () {
    expect(kPanelLanguageOptions.map((e) => e.value).toList(), <String>[
      '',
      'zh',
      'en',
    ]);
    expect(kPanelLanguageOptions.first.label, '跟随系统');
  });

  test('AppKey 权限全集与 scope key 双向映射', () {
    expect(AppKeyViewModel.scopeLabels.length, 17);
    const List<String> keys = <String>[
      'crons',
      'crons:read',
      'envs',
      'envs:read',
      'subscriptions',
      'subscriptions:read',
      'configs',
      'configs:read',
      'scripts',
      'scripts:read',
      'logs',
      'logs:read',
      'dependencies',
      'dependencies:read',
      'system',
      'dashboard',
      'dashboard:read',
    ];
    expect(AppKeyViewModel.scopeLabels.keys.toList(), keys);

    final List<String> names = AppKeyViewModel.getScopeNames(keys);
    expect(names.first, '定时任务');
    expect(names, contains('订阅管理（只读）'));
    expect(names, contains('仪表盘'));
    expect(AppKeyViewModel.getScopeKeys(names), keys);

    expect(AppKeyViewModel.getScopeNames(<dynamic>['future_scope']), <String>[
      'future_scope',
    ]);
    expect(AppKeyViewModel.getScopeKeys(<String>['future_scope']), <String>[
      'future_scope',
    ]);
  });
}
