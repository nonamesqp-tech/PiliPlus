import 'dart:async';
import 'dart:convert' show base64Url, utf8;
import 'dart:io' show ContentType, HttpHeaders, HttpRequest, HttpServer, InternetAddress;

import 'package:dio/dio.dart' show CancelToken, Options, Response, ResponseType;
import 'package:get/get.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:webdav_client/webdav_client.dart' as webdav;

/// 本机 HTTP 代理：把 WebDAV 上的远程缓存伪装成普通 http 资源，
/// 供 media_kit 的 NetworkSource 直接播放（含 Range 支持）。
class RemoteCacheProxy extends GetxService {
  static RemoteCacheProxy get I => Get.find<RemoteCacheProxy>();

  HttpServer? _server;
  webdav.Client? _webdavClient;
  (String, String, String)? _clientCreds;

  String get baseUrl => 'http://127.0.0.1:${_server!.port}';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server!.listen(_handleRequest);
  }

  /// 复用 WebDAV 客户端以共享底层连接池；凭据或地址变化时再重建。
  webdav.Client _getClient() {
    final creds = (
      Pref.cacheRemoteUri,
      Pref.cacheRemoteUsername,
      Pref.cacheRemotePassword,
    );
    if (_webdavClient != null && _clientCreds == creds) {
      return _webdavClient!;
    }
    _webdavClient?.c.close();
    final client = webdav.newClient(
      creds.$1,
      user: creds.$2,
      password: creds.$3,
    );
    _webdavClient = client;
    _clientCreds = creds;
    return client;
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
        ..write('Method Not Allowed');
      await request.response.close();
      return;
    }

    final response = request.response;
    final segments = request.uri.pathSegments;
    if (segments.length < 2 || segments[0] != 'r' || segments[1].isEmpty) {
      response
        ..statusCode = 404
        ..write('Not Found');
      await response.close();
      return;
    }

    final cancelToken = CancelToken();
    // 播放器拖动进度条会主动断开旧连接，及时取消上游请求避免占用带宽与连接。
    unawaited(
      response.done.then(
        (_) {
          if (!cancelToken.isCancelled) cancelToken.cancel('client closed');
        },
        onError: (_) {
          if (!cancelToken.isCancelled) cancelToken.cancel('client error');
        },
      ),
    );

    Response<dynamic>? resp;
    var headersSent = false;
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

      final client = _getClient();
      final range = request.headers.value(HttpHeaders.rangeHeader);
      resp = await client.c.req<dynamic>(
        client,
        method,
        fullRemotePath,
        cancelToken: cancelToken,
        optionsHandler: (Options o) {
          o.headers ??= <String, dynamic>{};
          if (range != null) {
            o.headers![HttpHeaders.rangeHeader] = range;
          }
          if (method == 'GET') {
            o.responseType = ResponseType.stream;
          }
        },
      );

      final status = resp.statusCode;
      if (status != null && status >= 400) {
        if (!cancelToken.isCancelled) cancelToken.cancel('upstream $status');
        headersSent = true;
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
        headersSent = true;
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
      headersSent = true;
      await response.addStream(stream);
      await response.close();
    } catch (e) {
      if (!cancelToken.isCancelled) cancelToken.cancel('proxy error');
      if (!headersSent) {
        final statusCode = resp?.statusCode;
        response.statusCode = statusCode == 404 ? 404 : 502;
        response.headers.contentType = ContentType.text;
        response.write('Proxy error: $e');
      }
      try {
        await response.close();
      } catch (_) {}
    }
  }

  @override
  void onClose() {
    _webdavClient?.c.close(force: true);
    _webdavClient = null;
    _clientCreds = null;
    _server?.close(force: true);
    super.onClose();
  }
}
