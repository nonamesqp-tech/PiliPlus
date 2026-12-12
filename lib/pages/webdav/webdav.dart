import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/main.dart' show MyApp;
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/widgets/floating_orb/orb_controller.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:webdav_client/webdav_client.dart' as webdav;

typedef _WebDavConfig = ({
  String uri,
  String username,
  String password,
  String directory,
});

class WebDav {
  _WebDavConfig? _clientConfig;
  webdav.Client? _client;

  WebDav._internal();
  static final WebDav _instance = WebDav._internal();
  factory WebDav() => _instance;

  /// 回滚快照：恢复前往这里存一份当前设置，万一导入写坏可以手动找回。
  static const String rollbackFileName = 'setting_rollback.json';

  _WebDavConfig _getConfig() {
    String directory = Pref.webdavDirectory;
    if (!directory.endsWith('/')) {
      directory += '/';
    }
    return (
      uri: Pref.webdavUri,
      username: Pref.webdavUsername,
      password: Pref.webdavPassword,
      directory: '$directory${Constants.appName}',
    );
  }

  Future<webdav.Client> _connect(
    _WebDavConfig config, {
    bool force = false,
  }) async {
    final cachedClient = _client;
    if (!force && cachedClient != null && _clientConfig == config) {
      return cachedClient;
    }

    final client =
        webdav.newClient(
            config.uri,
            user: config.username,
            password: config.password,
          )
          ..setHeaders({'accept-charset': 'utf-8'})
          ..setConnectTimeout(12000)
          ..setReceiveTimeout(12000)
          ..setSendTimeout(12000);

    await client.mkdirAll(config.directory);
    _clientConfig = config;
    _client = client;
    return client;
  }

  Future<Pair<bool, String?>> init() async {
    try {
      final config = _getConfig();
      // 配置刚改过时强制重连，并用一次真实读写验证权限，而不是只看 MKCOL。
      final client = await _connect(config, force: true);
      final probe = '${config.directory}/.piliplus_probe';
      await client.write(probe, utf8.encode('ok'));
      await client.remove(probe);
      return Pair(first: true, second: null);
    } catch (e) {
      return Pair(first: false, second: e.toString());
    }
  }

  String _getFileName() {
    return 'piliplus_settings_${DeviceUtils.platformName}.json';
  }

  String _remotePath(_WebDavConfig config) {
    return '${config.directory}/${_getFileName()}';
  }

  static String _fmtSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
  }

  /// 从 JSON 文本里数出各个缓存库的条数，用于回读校验与提示。
  static ({int setting, int video}) _countPayload(Map<String, dynamic> map) {
    final dynamic setting = map['setting'];
    final dynamic video = map['video'];
    return (
      setting: setting is Map ? setting.length : 0,
      video: video is Map ? video.length : 0,
    );
  }

  Future<void> backup() async {
    final config = _getConfig();
    if (config.uri.isEmpty) {
      SmartDialog.showToast('备份失败：请先填写 WebDAV 地址');
      return;
    }

    // 导出也可能失败（例如某个设置项不可 JSON 序列化），要给出明确原因，
    // 不能像以前那样把异常抛到按钮外面、界面毫无反应。
    final String data;
    try {
      data = GStorage.exportAllSettings();
    } catch (e) {
      SmartDialog.showToast('备份失败：导出本机设置出错 $e');
      return;
    }
    final bytes = utf8.encode(data);
    final counts = _countPayload(jsonDecode(data) as Map<String, dynamic>);

    SmartDialog.showLoading(msg: '正在备份…');
    try {
      final client = await _connect(config);
      final remote = _remotePath(config);
      try {
        await client.remove(remote);
      } catch (_) {}
      await client.write(remote, bytes);

      // 回读校验：远端字节数必须和本地一致，否则「备份成功」是假的。
      final List<int> check = await client.read(remote);
      SmartDialog.dismiss(status: SmartStatus.loading);
      if (check.length != bytes.length) {
        SmartDialog.showToast(
          '备份异常：写入 ${_fmtSize(bytes.length)}，远端实为 ${_fmtSize(check.length)}',
        );
        return;
      }
      SmartDialog.showToast(
        '备份成功：${counts.setting} 项设置 + ${counts.video} 项视频设置（${_fmtSize(bytes.length)}）',
      );
    } catch (e) {
      SmartDialog.dismiss(status: SmartStatus.loading);
      SmartDialog.showToast('备份失败：$e');
    }
  }

  Future<void> restore() async {
    final config = _getConfig();
    if (config.uri.isEmpty) {
      SmartDialog.showToast('恢复失败：请先填写 WebDAV 地址');
      return;
    }

    SmartDialog.showLoading(msg: '正在读取备份…');
    final String text;
    try {
      final client = await _connect(config);
      final raw = await client.read(_remotePath(config));
      SmartDialog.dismiss(status: SmartStatus.loading);
      if (raw.isEmpty) {
        SmartDialog.showToast('恢复失败：远端备份文件是空的');
        return;
      }
      text = utf8.decode(raw);
    } catch (e) {
      SmartDialog.dismiss(status: SmartStatus.loading);
      SmartDialog.showToast('恢复失败：读不到备份文件 $e');
      return;
    }

    final Map<String, dynamic> payload;
    try {
      final dynamic decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        SmartDialog.showToast('恢复失败：备份文件格式不正确');
        return;
      }
      payload = decoded;
    } catch (e) {
      SmartDialog.showToast('恢复失败：备份文件不是合法 JSON（$e）');
      return;
    }

    final counts = _countPayload(payload);
    if (counts.setting == 0 && counts.video == 0) {
      SmartDialog.showToast('恢复失败：备份文件里没有任何设置项');
      return;
    }

    // 先把当前设置写一份本地快照，导入出问题还能对照找回。
    try {
      File(
        path.join(appSupportDirPath, rollbackFileName),
      ).writeAsStringSync(GStorage.exportAllSettings());
    } catch (_) {}

    try {
      await GStorage.importAllJsonSettings(payload);
    } catch (e) {
      SmartDialog.showToast('恢复失败：写入本机设置出错 $e');
      return;
    }

    // 回读校验：写完必须真的落到 box 里，条数对不上说明没生效。
    final int appliedSetting = GStorage.setting.length;
    final int appliedVideo = GStorage.video.length;
    if (appliedSetting < counts.setting) {
      SmartDialog.showToast(
        '恢复不完整：备份 ${counts.setting} 项，实际写入 $appliedSetting 项',
      );
      return;
    }

    _applyLive();

    SmartDialog.showToast(
      '恢复成功：$appliedSetting 项设置 / $appliedVideo 项视频设置已写入并即时应用'
      '${appliedSetting > 0 && counts.setting != appliedSetting ? '（含 ${appliedSetting - counts.setting} 项本机原有设置）' : ''}',
    );
  }

  /// 回滚到「上一次恢复前」的本机快照（恢复时自动生成）。
  Future<void> rollbackLocal() async {
    final file = File(path.join(appSupportDirPath, rollbackFileName));
    if (!file.existsSync()) {
      SmartDialog.showToast('没有可回滚的快照（每次恢复前会自动生成一份）');
      return;
    }
    try {
      final dynamic decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map<String, dynamic>) {
        SmartDialog.showToast('回滚失败：快照格式不正确');
        return;
      }
      final counts = _countPayload(decoded);
      await GStorage.importAllJsonSettings(decoded);
      _applyLive();
      SmartDialog.showToast(
        '已回滚：${GStorage.setting.length} 项设置'
        '（快照内 ${counts.setting} 项 / 视频 ${counts.video} 项）',
      );
    } catch (e) {
      SmartDialog.showToast('回滚失败：$e');
    }
  }

  /// 恢复后立即可见的部分：护眼、App 亮度、悬浮球位置与历史。
  /// 其余设置（主题、播放器内核参数等）在下次进入对应页面或重启 App 时生效。
  void _applyLive() {
    try {
      MyApp.eyeCareNotifier.value = Pref.eyeCareLevel;
    } catch (_) {}
    try {
      MyApp.brightnessNotifier.value = Pref.appBrightness;
    } catch (_) {}
    try {
      if (Get.isRegistered<OrbController>()) {
        OrbController.to.refreshFromStorage();
      }
    } catch (_) {}
  }
}
