import 'package:dio/dio.dart';
import 'package:qinglong_app/base/http/url.dart';
import 'package:qinglong_app/main.dart';
import 'package:qinglong_app/module/home/system_bean.dart';

import '../userinfo_viewmodel.dart';

class TokenInterceptor extends Interceptor {
  String host;
  int index;

  TokenInterceptor(this.host, this.index);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers["User-Agent"] = "Mozilla/5.0 (iPhone; CPU iPhone OS 13_2_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/13.0.3 Mobile/15E148 Safari/604.1";

    options.headers["Content-Type"] = "application/json;charset=UTF-8";

    if (!Url.inWhiteList(options.path) && !_skipTimestamp(options)) {
      options.queryParameters["t"] =
          (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    }

    if (!Url.inLoginList(options.path)) {
      if (getIt<UserInfoViewModel>(instanceName: index.toString()).token !=
              null &&
          getIt<UserInfoViewModel>(instanceName: index.toString())
              .token!
              .isNotEmpty) {
        options.headers["Authorization"] =
            "Bearer ${getIt<UserInfoViewModel>(instanceName: index.toString()).token!}";
      }
    }
    return handler.next(options);
  }

  /// 面板 v2.20.0 的脚本/依赖 GET 接口 Joi query 未允许额外字段，
  /// 附加 t 会导致校验失败；v2.21 起官方已补 `.unknown(true)`。
  bool _skipTimestamp(RequestOptions options) {
    if (options.method.toUpperCase() != "GET") {
      return false;
    }
    try {
      final SystemBean bean = getIt<SystemBean>(instanceName: index.toString());
      if (bean.versionCode != 22000) {
        return false;
      }
    } catch (_) {
      return false;
    }
    final String path = options.path.split("?").first;
    return path == "/api/scripts" ||
        path == "/open/scripts" ||
        path == "/api/dependencies" ||
        path == "/open/dependencies" ||
        path == "/api/scripts/detail" ||
        path == "/open/scripts/detail" ||
        path.startsWith("/api/scripts/") ||
        path.startsWith("/open/scripts/");
  }
}
