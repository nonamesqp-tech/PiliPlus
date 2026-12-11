import 'dart:async';
import 'dart:convert' show base64Url, utf8;
import 'dart:io' show ContentType, HttpHeaders, HttpRequest, HttpServer, InternetAddress;

import 'package:dio/dio.dart' show Options, Response, ResponseType;
import 'package:get/get.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:webdav_client/webdav_client.dart' as webdav;

/// 本机 HTTP 代理：把 WebDAV 上的远程缓存伪装成普通 http 资源，
/// 供 media_kit 的 NetworkSource 直接播放（含 Range 支持）。
class RemoteCacheProxy extends GetxService {
  static RemoteCacheProxy get I => Get.find<RemoteCacheProxy>();

  late HttpServer _server;

  String get baseUrl => 'http://127.0.0.1:${_server.port}';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(_handleRequest);
  }

  /// 生成可播放 URL。remoteEntryDirPath 是 WebDAV 上 entry 目录的绝对路径；
  /// typeTag/file 是 entry 内相对路径，例如 typeTag='116...' file='0.mp4'
  /// 或 typeTag=null file='cover.jpg'。
  String urlFor(
    String remoteEntryDirPath, {
    String? typeTag,
    String? file,
  }) {
    final seg = base64Url.encode(utf8.encode(remoteEntryDirPath));
    final buffer = StringBuffer('$baseUrl/r/${Uri.encodeComponent(seg)}');
    if (typeTag != null && typeTag.isNotEmpty) {
      buffer.write('/${Uri.encodeComponent(typeTag)}');
    }
    if (file != null) {
      buffer.write('/${Uri.encodeComponent(file)}');
    }
    return buffer.toString();
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final method = request.method.toUpperCase();
    if (method != 'GET' && method != 'HEAD') {
      request.response
        ..statusCode = 405
        ..headers.set(HttpHeaders.allowHeader, 'GET, HEAD')
        ..write('Method Not Allowed')
        ..close();
      return;
    }

    final response = request.response;
    final segments = request.uri.pathSegments;
    if (segments.length < 2 || segments[0] != 'r' || segments[1].isEmpty) {
      response
        ..statusCode = 404
        ..write('Not Found')
        ..close();
      return;
    }

    Response<dynamic>? resp;
    try {
      final remoteDirPath = utf8.decode(base64Url.decode(segments[1]));
      final relative = segments.sublist(2);
      var fullRemotePath = remoteDirPath;
      for (final segment in relative) {
        if (segment.isEmpty) continue;
        if (fullRemotePath.endsWith('/')) {
          fullRemotePath += segment;
        } else {
          fullRemotePath += '/$segment';
        }
      }
      if (fullRemotePath.isEmpty) fullRemotePath = '/';

      final client = webdav.newClient(
        Pref.cacheRemoteUri,
        user: Pref.cacheRemoteUsername,
        password: Pref.cacheRemotePassword,
      );
      final range = request.headers.value(HttpHeaders.rangeHeader);
      resp = await client.c.req<dynamic>(
        client,
        'GET',
        fullRemotePath,
        optionsHandler: (Options o) {
          o.headers ??= <String, dynamic>{};
          if (range != null) {
            o.headers![HttpHeaders.rangeHeader] = range;
          }
          o.responseType = ResponseType.stream;
        },
      );

      final status = resp.statusCode;
      if (status != null && status >= 400) {
        response.statusCode = status;
        response.headers.contentType = ContentType.text;
        response.write('WebDAV responded $status');
        await response.close();
        return;
      }
      response.statusCode = status ?? (range != null ? 206 : 200);

      String? headerValue(String name) {
        final values = resp!.headers[name];
        if (values == null || values.isEmpty) return null;
        return values.first;
      }

      final contentType = headerValue(HttpHeaders.contentTypeHeader);
      if (contentType != null && contentType.isNotEmpty) {
        response.headers.contentType = ContentType.parse(contentType);
      } else {
        response.headers.contentType = ContentType.binary;
      }

      final contentRange = headerValue(HttpHeaders.contentRangeHeader);
      if (contentRange != null) {
        response.headers.set(HttpHeaders.contentRangeHeader, contentRange);
      }
      final acceptRanges = headerValue(HttpHeaders.acceptRangesHeader) ??
          (range != null ? 'bytes' : null);
      if (acceptRanges != null) {
        response.headers.set(HttpHeaders.acceptRangesHeader, acceptRanges);
      }
      final contentLength = headerValue(HttpHeaders.contentLengthHeader);
      if (contentLength != null) {
        response.headers.set(HttpHeaders.contentLengthHeader, contentLength);
      }
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');

      if (method == 'HEAD') {
        await response.close();
        return;
      }

      final dynamic data = resp.data;
      Stream<List<int>> stream;
      if (data is Stream<List<int>>) {
        stream = data;
      } else if (data is List<int>) {
        stream = Stream<List<int>>.value(data);
      } else {
        try {
          stream = (data as dynamic).stream as Stream<List<int>>;
        } catch (_) {
          throw const FormatException('unexpected body');
        }
      }
      await response.addStream(stream);
    } catch (e) {
      final statusCode = resp?.statusCode;
      response.statusCode = statusCode == 404 ? 404 : 502;
      response.headers.contentType = ContentType.text;
      response.write('Proxy error: $e');
      await response.close();
    }
  }

  @override
  void onClose() {
    _server.close(force: true);
    super.onClose();
  }
}
