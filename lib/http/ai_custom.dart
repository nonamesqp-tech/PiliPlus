import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:dio/dio.dart';

/// 自定义 OpenAI 兼容 chat/completions 客户端。
///
/// 配置由设置页写入 [Pref]：Base URL、API Key、模型名。
/// 请求直连上游，失败时抛出带状态码与响应摘要的异常，
/// 便于上层（AiSummaryService）降级保留 B 站原始结论。
class AiCustomClient {
  /// 发起一次 chat 请求，返回 assistant 的纯文本内容。
  ///
  /// 超时 60 秒；非 2xx 或响应结构异常时抛出可读的 [Exception]。
  static Future<String> chat(
    String system,
    String user, {
    CancelToken? cancelToken,
  }) async {
    final baseUrl = _normalizeBaseUrl(Pref.aiApiBaseUrl);
    final apiKey = Pref.aiApiKey.trim();
    final model = Pref.aiModel.trim();

    if (baseUrl.isEmpty) {
      throw Exception('自定义 AI：Base URL 未配置');
    }
    if (apiKey.isEmpty) {
      throw Exception('自定义 AI：API Key 未配置');
    }
    if (model.isEmpty) {
      throw Exception('自定义 AI：模型名未配置');
    }

    final uri = Uri.parse('$baseUrl/chat/completions');
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 60),
        headers: {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
        },
      ),
    );

    try {
      final resp = await dio.postUri(
        uri,
        cancelToken: cancelToken,
        data: {
          'model': model,
          'messages': [
            {'role': 'system', 'content': system},
            {'role': 'user', 'content': user},
          ],
          'temperature': 0.3,
        },
      );

      final status = resp.statusCode;
      if (status == null || status < 200 || status >= 300) {
        throw Exception(
          '自定义 AI 请求失败，状态码：$status，响应：${_brief(resp.data)}',
        );
      }

      final data = resp.data;
      final content = data is Map
          ? data['choices'] is List && data['choices'].isNotEmpty
                ? data['choices'][0] is Map
                      ? data['choices'][0]['message'] is Map
                            ? data['choices'][0]['message']['content']
                            : null
                      : null
                : null
          : null;

      if (content is String && content.isNotEmpty) {
        return content.trim();
      }
      throw Exception('自定义 AI 响应缺少 content，响应：${_brief(data)}');
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw Exception(
        '自定义 AI 请求异常（statusCode: ${status ?? '无'}）：${e.message} ${_brief(e.response?.data)}',
      );
    } on Exception {
      rethrow;
    } catch (e) {
      throw Exception('自定义 AI 请求异常：$e');
    } finally {
      dio.close();
    }
  }

  /// 从 OpenAI 兼容的 /models 接口拉取模型 id 列表，保序去重。
  ///
  /// 未配置 Base URL / API Key、非 2xx 或响应结构异常时抛出可读的 [Exception]。
  /// 列表为空时正常返回空列表，由 UI 决定是否回退到手动输入。
  static Future<List<String>> fetchModels() async {
    final baseUrl = _normalizeBaseUrl(Pref.aiApiBaseUrl);
    final apiKey = Pref.aiApiKey.trim();

    if (baseUrl.isEmpty) {
      throw Exception('自定义 AI：Base URL 未配置');
    }
    if (apiKey.isEmpty) {
      throw Exception('自定义 AI：API Key 未配置');
    }

    final uri = Uri.parse('$baseUrl/models');
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 60),
        headers: {
          'Authorization': 'Bearer $apiKey',
        },
      ),
    );

    try {
      final resp = await dio.getUri(uri);

      final status = resp.statusCode;
      if (status == null || status < 200 || status >= 300) {
        throw Exception(
          '自定义 AI 获取模型列表失败，状态码：$status，响应：${_brief(resp.data)}',
        );
      }

      final data = resp.data;
      if (data is! Map || data['data'] is! List) {
        throw Exception('自定义 AI 模型列表响应结构异常：${_brief(data)}');
      }

      final models = <String>[];
      final seen = <String>{};
      for (final item in data['data'] as List) {
        final id = item is Map ? item['id'] : null;
        if (id is String && id.isNotEmpty && seen.add(id)) {
          models.add(id);
        }
      }
      return models;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw Exception(
        '自定义 AI 获取模型列表异常（statusCode: ${status ?? '无'}）：${e.message} ${_brief(e.response?.data)}',
      );
    } on Exception {
      rethrow;
    } catch (e) {
      throw Exception('自定义 AI 获取模型列表异常：$e');
    } finally {
      dio.close();
    }
  }

  static String _normalizeBaseUrl(String raw) {
    var url = raw.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  /// 把响应体压成一行短文本，避免异常信息过长。
  static String _brief(Object? data) {
    if (data == null) {
      return '';
    }
    final text = data.toString().replaceAll(RegExp(r'\s+'), ' ');
    return text.length > 300 ? '${text.substring(0, 300)}…' : text;
  }
}
