// AI 视频总结的数据模型。
//
// 对外暴露给悬浮球（orb-ui）与 AI 总结服务（ai-service）共用，
// 字段保持与契约一致，便于结果卡片直接消费。

/// 自定义 AI 总结的默认提示词（system prompt）。
/// 用户可在「设置 → AI 设置 → 总结提示词」里覆盖，恢复默认即回到本文本。
const String kDefaultSummaryPrompt =
    '你是一位专业的中文视频总结助手。'
    '请根据提供的视频素材，写一段清晰、连贯、层次分明的中文总结，'
    '尽量以分点（- 开头的要点行）组织。'
    '只输出总结正文，不要输出标题或额外解释。';

/// 大纲中的一个条目：可带时间点（秒），以及标题与正文内容。
class AiOutlineItem {
  final int? timestamp;
  final String title;
  final String content;

  AiOutlineItem({
    this.timestamp,
    required this.title,
    required this.content,
  });
}

/// 一次视频总结的完整结果。
class AiSummaryResult {
  final String title;
  final String summary;
  final List<AiOutlineItem> outline;
  final String source;

  AiSummaryResult({
    required this.title,
    required this.summary,
    required this.outline,
    required this.source,
  });
}
