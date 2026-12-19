import 'package:PiliPlus/http/ai_custom.dart';
import 'package:PiliPlus/http/init.dart' show Request;
import 'package:PiliPlus/http/loading_state.dart'
    show Error, LoadingState, Success;
import 'package:PiliPlus/http/video.dart' show VideoHttp;
import 'package:PiliPlus/models_new/video/video_ai_conclusion/data.dart'
    show AiConclusionData;
import 'package:PiliPlus/models_new/video/video_ai_conclusion/outline.dart'
    show Outline;
import 'package:PiliPlus/models_new/video/video_ai_conclusion/part_outline.dart'
    show PartOutline;
import 'package:PiliPlus/services/ai_summary/ai_summary_model.dart';
import 'package:PiliPlus/utils/extension/string_ext.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

/// AI 视频总结服务。
///
/// 两种模式（由 `Pref.aiSummarySource` 决定，controller 传入）：
///   'bili'   —— 默认：拉取 B 站官方 AI 结论原样展示；
///              B 站不支持该视频时自动改用自定义 AI 总结。
///   'custom' —— 总是用自定义 AI 总结（素材优先用 B 站结论，其次视频字幕，最后标题+简介）；
///              自定义失败时降级回 B 站原始结论。
class AiSummaryService {
  static const int _maxTranscriptChars = 12000;

  /// 生成一次视频总结，全过程通过 [onProgress] 汇报阶段与进度（0.0 ~ 1.0）。
  ///
  /// [mode]：'bili'（默认）或 'custom'；[videoTitle] 用于自定义 AI 素材兜底。
  static Future<AiSummaryResult> summarize({
    required String bvid,
    required int cid,
    int? upMid,
    String? videoTitle,
    String mode = 'bili',
    required void Function(String stage, double value) onProgress,
  }) async {
    try {
      onProgress('正在获取视频信息…', 0.1);

      // —— B 站官方 AI 结论（尽力获取，失败不直接抛，交给模式逻辑处理）。
      onProgress('正在拉取 AI 结论…', 0.45);
      String biliSummary = '';
      List<AiOutlineItem> biliOutline = const [];
      String? biliError;
      try {
        final LoadingState<AiConclusionData> state = await VideoHttp.aiConclusion(
          bvid: bvid,
          cid: cid,
          upMid: upMid,
        );
        final AiConclusionData data = switch (state) {
          Success(:final response) => response,
          Error(:final errMsg, :final code) => throw Exception(
            errMsg ?? (code != null ? '错误码 $code' : '未知错误'),
          ),
          _ => throw Exception('请求未完成'),
        };
        biliSummary = data.modelResult?.summary ?? '';
        final List<Outline> rawOutline = data.modelResult?.outline ?? const [];
        final outline = <AiOutlineItem>[];
        for (final item in rawOutline) {
          final title = item.title ?? '';
          final List<PartOutline> parts = item.partOutline ?? const [];
          if (parts.isEmpty) {
            outline.add(AiOutlineItem(title: title, content: ''));
            continue;
          }
          for (final part in parts) {
            outline.add(
              AiOutlineItem(
                timestamp: part.timestamp,
                title: title,
                content: part.content ?? '',
              ),
            );
          }
        }
        biliOutline = outline;
        if (biliSummary.isEmpty && biliOutline.isEmpty) {
          biliError = '该视频没有 B 站 AI 结论';
        }
      } catch (e) {
        biliError = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      }

      final hasCustomAi = Pref.aiApiKey.trim().isNotEmpty;

      // —— mode = 'bili'：B 站结论原样返回；不支持时自动用自定义 AI。
      if (mode != 'custom') {
        if (biliError == null) {
          onProgress('完成', 1.0);
          return AiSummaryResult(
            title: videoTitle?.isNotEmpty == true ? videoTitle! : bvid,
            summary: biliSummary,
            outline: biliOutline,
            source: 'B站 AI',
          );
        }
        if (!hasCustomAi) {
          throw Exception('B站 AI 结论不可用：$biliError');
        }
        onProgress('B站不支持，改用自定义 AI 总结…', 0.8);
        final customText = await _customSummarize(
          bvid: bvid,
          cid: cid,
          videoTitle: videoTitle,
          biliSummary: biliSummary,
          biliOutline: biliOutline,
        );
        onProgress('完成', 1.0);
        return AiSummaryResult(
          title: videoTitle?.isNotEmpty == true ? videoTitle! : bvid,
          summary: customText,
          outline: biliOutline,
          source: '自定义 AI (${Pref.aiModel})（B站总结不可用）',
        );
      }

      // —— mode = 'custom'：自定义 AI 优先；失败降级 B 站原始结论。
      if (!hasCustomAi) {
        if (biliError == null) {
          onProgress('完成', 1.0);
          return AiSummaryResult(
            title: videoTitle?.isNotEmpty == true ? videoTitle! : bvid,
            summary: biliSummary,
            outline: biliOutline,
            source: 'B站 AI（未配置自定义 AI）',
          );
        }
        throw Exception('未配置自定义 AI（API Key 为空），且 B站结论不可用：$biliError');
      }
      onProgress('自定义 AI 总结中…', 0.8);
      try {
        final customText = await _customSummarize(
          bvid: bvid,
          cid: cid,
          videoTitle: videoTitle,
          biliSummary: biliSummary,
          biliOutline: biliOutline,
        );
        onProgress('完成', 1.0);
        return AiSummaryResult(
          title: videoTitle?.isNotEmpty == true ? videoTitle! : bvid,
          summary: customText,
          outline: biliOutline,
          source: '自定义 AI (${Pref.aiModel})',
        );
      } catch (e) {
        // 自定义链路失败不阻断：保留 B 站原结论，并在来源中标注简短错误。
        if (biliError == null) {
          final message = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
          onProgress('完成', 1.0);
          return AiSummaryResult(
            title: videoTitle?.isNotEmpty == true ? videoTitle! : bvid,
            summary: biliSummary,
            outline: biliOutline,
            source:
                'B站 AI（自定义失败：${message.length > 80 ? message.substring(0, 80) : message}）',
          );
        }
        rethrow;
      }
    } catch (e) {
      final message = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      throw Exception('AI 视频总结失败：$message');
    }
  }

  /// 调用自定义 AI 生成总结。素材优先级：B 站结论 > 视频字幕 > 标题+简介。
  static Future<String> _customSummarize({
    required String bvid,
    required int cid,
    String? videoTitle,
    required String biliSummary,
    required List<AiOutlineItem> biliOutline,
  }) async {
    final customPrompt = Pref.aiPrompt.trim();
    final system =
        customPrompt.isNotEmpty ? customPrompt : kDefaultSummaryPrompt;
    final material = StringBuffer();
    if (biliSummary.isNotEmpty || biliOutline.isNotEmpty) {
      material
        ..writeln('视频摘要：')
        ..writeln(biliSummary.isEmpty ? '（无摘要）' : biliSummary)
        ..writeln('章节大纲：');
      for (final item in biliOutline) {
        final ts = item.timestamp == null ? '' : '[${item.timestamp}秒] ';
        material.writeln('$ts${item.title}：${item.content}');
      }
    } else {
      // B 站没有结论：优先拉视频字幕轨，拿不到再退回标题+简介。
      final transcript = await _fetchSubtitleTranscript(bvid: bvid, cid: cid);
      String title = videoTitle ?? '';
      String desc = '';
      if (transcript.isEmpty || title.isEmpty) {
        try {
          final introState = await VideoHttp.videoIntro(bvid: bvid);
          final intro = switch (introState) {
            Success(:final response) => response,
            _ => null,
          };
          if (intro != null) {
            title = intro.title ?? title;
            desc = intro.desc ?? '';
          }
        } catch (_) {}
      }
      if (transcript.isNotEmpty) {
        material
          ..writeln('视频标题：${title.isEmpty ? '（无）' : title}')
          ..writeln('字幕文本：')
          ..writeln(transcript);
      } else {
        if (title.isEmpty && desc.isEmpty) {
          throw Exception('没有可用的总结素材');
        }
        material
          ..writeln('视频标题：${title.isEmpty ? '（无）' : title}')
          ..writeln('视频简介：${desc.isEmpty ? '（无）' : desc}');
      }
    }
    final customText = await AiCustomClient.chat(system, material.toString());
    if (customText.trim().isEmpty) {
      throw Exception('自定义 AI 返回为空');
    }
    return customText.trim();
  }

  /// 尽力拉取当前视频的首选字幕轨（SubtitleInfo 已按中文优先、人工优先排序），
  /// 拼成带稀疏时间点的纯文本；失败或无字幕时返回空字符串。
  static Future<String> _fetchSubtitleTranscript({
    required String bvid,
    required int cid,
  }) async {
    try {
      final infoState = await VideoHttp.playInfo(bvid: bvid, cid: cid);
      final subtitles = switch (infoState) {
        Success(:final response) => response.subtitle?.subtitles,
        _ => null,
      };
      if (subtitles == null || subtitles.isEmpty) return '';

      String? subtitleUrl;
      for (final sub in subtitles) {
        final url = sub.subtitleUrl?.trim();
        if (url != null && url.isNotEmpty) {
          subtitleUrl = url;
          break;
        }
      }
      if (subtitleUrl == null) return '';

      final res = await Request().get(subtitleUrl.http2https);
      final body = res.data is Map ? res.data['body'] : null;
      if (body is! List || body.isEmpty) return '';

      final sb = StringBuffer();
      int lastMarkedSec = -30;
      for (final item in body) {
        if (item is! Map) continue;
        final content = (item['content'] ?? '')
            .toString()
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        if (content.isEmpty) continue;

        final from = item['from'];
        final sec = from is num ? from.toInt() : null;
        if (sec != null && sec - lastMarkedSec >= 30) {
          if (sb.isNotEmpty) sb.writeln();
          sb.write('[${sec}秒] ');
          lastMarkedSec = sec;
        } else if (sb.isNotEmpty) {
          sb.write(' ');
        }
        sb.write(content);
        // 截断超长字幕，避免超出轻量模型的上下文上限。
        if (sb.length >= _maxTranscriptChars) {
          sb.write('\n（字幕过长，后续内容已截断）');
          break;
        }
      }
      return sb.toString().trim();
    } catch (_) {
      return '';
    }
  }
}
