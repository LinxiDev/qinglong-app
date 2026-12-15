/// 任务新增 / 编辑的请求体构造。
///
/// 单独抽出来便于单测：额外定时规则（面板 v2.16.3+ 已支持）等字段，
/// 以及 v2.25 预发布版才支持的队列/补跑字段，一旦在 UI 到请求体之间丢失，
/// 会在测试里直接暴露。
Map<String, dynamic> buildTaskPayload({
  required String name,
  required String command,
  required String schedule,
  required int allowMultipleInstances,
  String workDir = "",
  String logName = "",
  String taskBefore = "",
  String taskAfter = "",
  bool includeInstanceConfig = true,
  bool includeWorkDir = true,
  bool includeTaskHooks = true,
  bool includeExtraSchedules = true,
  List<String> extraSchedules = const <String>[],
  bool? skipIfPending,
  int maxQueueWait = 0,
  int catchupSeconds = 0,
}) {
  final Map<String, dynamic> payload = <String, dynamic>{
    "name": name,
    "command": command,
    "schedule": schedule,
  };

  // allow_multiple_instances / log_name：面板 v2.20.0+
  if (includeInstanceConfig) {
    payload["allow_multiple_instances"] = allowMultipleInstances;
    payload["log_name"] = logName;
  }

  // work_dir：面板 v2.21.0+
  if (includeWorkDir) {
    payload["work_dir"] = workDir;
  }

  // task_before / task_after：面板 v2.16.3+
  if (includeTaskHooks) {
    payload["task_before"] = taskBefore;
    payload["task_after"] = taskAfter;
  }

  // extra_schedules：面板 v2.16.3+
  if (includeExtraSchedules) {
    payload["extra_schedules"] = extraSchedules
        .map((e) => <String, dynamic>{"schedule": e})
        .toList();
  }

  // 队列与补跑：仅面板 v2.25 预发布版支持
  if (skipIfPending != null) {
    payload["skip_if_pending"] = skipIfPending;
    payload["max_queue_wait"] = maxQueueWait;
    payload["catchup_seconds"] = catchupSeconds;
  }

  return payload;
}
