// AI 视频总结的数据模型。
//
// 对外暴露给悬浮球（orb-ui）与 AI 总结服务（ai-service）共用，
// 字段保持与契约一致，便于结果卡片直接消费。

/// 自定义 AI 总结的默认提示词（system prompt）。
/// 用户可在「设置 → AI 设置 → 总结提示词」里覆盖，恢复默认即回到本文本。
const String kDefaultSummaryPrompt =
    '你是一位严谨的中文视频编辑，负责把给到的素材整理成一份打开就能用的中文视频摘要。'
    '\n\n'
    '给你的素材可能是平台生成的「视频摘要 + 章节大纲」、「视频标题 + 字幕文本」，也可能只有「视频标题 + 视频简介」。'
    '只依据素材里出现的文字来写：素材没有提到的事实、数字、人名和评价一律不写，也不要推测。'
    '\n\n'
    '请按下面的结构输出纯文本（不要用 Markdown 标题、加粗、代码块，也不要表情）：\n'
    '1. 第一行：一句话说明这个视频讲什么、看完能得到什么，不超过 40 字，不要照抄标题。\n'
    '2. 接着 3-6 行要点，每行以 "- " 开头，写成「- 简短标签：一句说明」，'
    '标签 2-6 个字，整行不超过 60 字，不重复，按内容顺序或重要性排列。\n'
    '3. 素材里带时间点（如 [120秒]）时，把有帮助的时间点写在相应那行末尾，格式为（2:00）。\n'
    '4. 最后一行：「适合谁看：……」，一句话给出受众建议。'
    '\n\n'
    '要求：全文简体中文，语气平实，不用「本期视频」「up主」「我们可以看到」这类套话；'
    '不要输出开场白、结语、免责声明或任何解释，直接从第一行开始。'
    '如果素材只有标题和简介，就只做概括性描述，并在「适合谁看」那行之前另起一行写：'
    '（素材仅含标题与简介，内容可能不完整）。';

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
