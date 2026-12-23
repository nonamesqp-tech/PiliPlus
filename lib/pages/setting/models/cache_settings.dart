import 'dart:io';

import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/widgets/remote_dir_picker.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:webdav_client/webdav_client.dart' as webdav;

/// 缓存设置分组 —— 针对 Pili 视频下载缓存地址与管理。
List<SettingsModel> get cacheSettings => [
  NormalModel(
    title: '视频下载缓存目录',
    getSubtitle: _downPathLabel,
    leading: const Icon(Icons.folder_open_outlined),
    onTap: _showDownPathDialog,
  ),
  NormalModel(
    title: '远程缓存配置',
    subtitle: '自定义 WebDAV 地址与缓存目录',
    getSubtitle: _remoteLabel,
    leading: const Icon(Icons.cloud_outlined),
    onTap: _showRemoteConfigDialog,
  ),
  NormalModel(
    title: '导出缓存到远程',
    subtitle: '打包下载缓存并上传到上面配置的 WebDAV 地址',
    getSubtitle: _remoteLabel,
    leading: const Icon(Icons.cloud_upload_outlined),
    onTap: (context, setState) => _exportToRemote(),
  ),
  NormalModel(
    title: '缓存管理',
    subtitle: '查看、更新与删除已缓存视频',
    leading: const Icon(Icons.video_library_outlined),
    onTap: (context, setState) => Get.toNamed('/download'),
  ),
  NormalModel(
    title: '缓存统计',
    subtitle: '点击查看已缓存视频数量与占用空间',
    leading: const Icon(Icons.info_outline),
    onTap: (context, setState) => _showCacheStat(),
  ),
  NormalModel(
    title: '清空所有缓存',
    subtitle: '删除全部已缓存视频，不可恢复',
    leading: const Icon(Icons.delete_sweep_outlined),
    onTap: _clearAllCache,
  ),
];

String _downPathLabel() {
  try {
    return downloadPath;
  } catch (_) {
    return '默认（应用内下载目录）';
  }
}

String _remoteLabel() {
  final uri = Pref.cacheRemoteUri;
  final dir = Pref.cacheRemoteDir;
  if (uri.isEmpty && dir.isEmpty) return '未设置';
  return '${uri.isEmpty ? '未设地址' : uri} · ${dir.isEmpty ? '/' : dir}';
}

Future<void> _showCacheStat() async {
  SmartDialog.showLoading();
  try {
    final service = Get.find<DownloadService>();
    await service.waitForInitialization;
    final count = service.downloadList.length;
    final dir = Directory(downloadPath);
    final size = dir.existsSync() ? await _dirSize(dir) : 0;
    SmartDialog.dismiss(status: SmartStatus.loading);
    SmartDialog.showToast(
      '已缓存 $count 个视频，占用 ${_formatBytes(size)}\n路径：$downloadPath',
    );
  } catch (e) {
    SmartDialog.dismiss(status: SmartStatus.loading);
    SmartDialog.showToast('统计失败：$e');
  }
}

/// 缓存目录选择：可添加多个本地目录，从中任选其一作为当前下载缓存地址。
void _showDownPathDialog(BuildContext context, VoidCallback setState) {
  final dirs = <String>[...Pref.cacheDirs];
  final remoteDirs = <String>[...Pref.cacheRemoteDirs];
  String selected = Pref.downloadPath ?? '';
  String selectedRemote = Pref.cacheRemoteActive;

  showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) {
        final colorScheme = Theme.of(context).colorScheme;
        Future<void> pickLocalDir() async {
          final newPath = await FilePicker.getDirectoryPath(
            initialDirectory: Directory(downloadPath).existsSync()
                ? downloadPath
                : null,
          );
          if (newPath == null) return;
          if (!dirs.contains(newPath)) {
            dirs.add(newPath);
            await GStorage.setting.put(SettingBoxKey.cacheDirs, dirs);
          }
          selected = newPath;
          await _applyDownloadPath(newPath);
          setDialogState(() {});
          setState();
        }

        Future<void> pickAddType() async {
          final type = await showDialog<String>(
            context: context,
            builder: (context) => SimpleDialog(
              title: const Text('添加目录类型'),
              children: [
                SimpleDialogOption(
                  onPressed: () => Get.back(result: 'local'),
                  child: const ListTile(
                    leading: Icon(Icons.folder_open_outlined),
                    title: Text('本地目录'),
                    subtitle: Text('作为下载写入位置'),
                  ),
                ),
                SimpleDialogOption(
                  onPressed: () => Get.back(result: 'remote'),
                  child: const ListTile(
                    leading: Icon(Icons.cloud_outlined),
                    title: Text('远程 WebDAV 目录'),
                    subtitle: Text('仅用于查看和播放远程缓存'),
                  ),
                ),
              ],
            ),
          );
          if (!context.mounted) return;
          if (type == 'local') {
            await pickLocalDir();
          } else if (type == 'remote') {
            await _addRemoteDir(context, remoteDirs, setDialogState, setState);
          }
        }

        Future<void> apply(String value) async {
          selected = value;
          await _applyDownloadPath(value);
          setDialogState(() {});
          setState();
        }

        return AlertDialog(
          clipBehavior: Clip.hardEdge,
          title: const Text('视频下载缓存目录'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    dense: true,
                    selected: selected.isEmpty,
                    selectedTileColor: colorScheme.primary.withValues(
                      alpha: 0.08,
                    ),
                    leading: Icon(
                      selected.isEmpty
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                    ),
                    title: const Text('默认（应用内下载目录）'),
                    onTap: () => apply(''),
                  ),
                  ...dirs.map(
                    (dir) => ListTile(
                      dense: true,
                      selected: selected == dir,
                      selectedTileColor: colorScheme.primary.withValues(
                        alpha: 0.08,
                      ),
                      leading: Icon(
                        selected == dir
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 20,
                      ),
                      title: Text(
                        dir,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: '移除该目录',
                        onPressed: () async {
                          dirs.remove(dir);
                          await GStorage.setting.put(
                            SettingBoxKey.cacheDirs,
                            dirs,
                          );
                          if (selected == dir) {
                            selected = '';
                            await _applyDownloadPath('');
                            setState();
                          }
                          setDialogState(() {});
                        },
                      ),
                      onTap: () => apply(dir),
                    ),
                  ),
                  if (remoteDirs.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 10, 16, 2),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '远程缓存源（使用「远程缓存配置」的地址与账号，仅查看/播放）',
                        ),
                      ),
                    ),
                    _RemoteSourceTile(
                      title: '全部已添加目录',
                      selected: selectedRemote.isEmpty,
                      icon: Icons.cloud_done_outlined,
                      onTap: selectedRemote.isEmpty
                          ? null
                          : () async {
                              setDialogState(() => selectedRemote = '');
                              await GStorage.setting.delete(
                                SettingBoxKey.cacheRemoteActive,
                              );
                              Get.find<DownloadService>().initDownloadList();
                              setState();
                              SmartDialog.showToast('正在显示全部远程缓存目录');
                            },
                    ),
                    ...remoteDirs.map(
                      (dir) => _RemoteSourceTile(
                        title: dir,
                        selected: selectedRemote == dir,
                        icon: Icons.cloud_outlined,
                        onRemove: () async {
                          setDialogState(() {
                            remoteDirs.remove(dir);
                            if (selectedRemote == dir) selectedRemote = '';
                          });
                          await GStorage.setting.put(
                            SettingBoxKey.cacheRemoteDirs,
                            remoteDirs,
                          );
                          if (Pref.cacheRemoteActive == dir) {
                            await GStorage.setting.delete(
                              SettingBoxKey.cacheRemoteActive,
                            );
                          }
                          Get.find<DownloadService>().initDownloadList();
                          setState();
                        },
                        onTap: selectedRemote == dir
                            ? null
                            : () async {
                                // 先更新界面，选中动画不等待网络和持久化。
                                setDialogState(() => selectedRemote = dir);
                                await GStorage.setting.put(
                                  SettingBoxKey.cacheRemoteActive,
                                  dir,
                                );
                                Get.find<DownloadService>().initDownloadList();
                                setState();
                                SmartDialog.showToast(
                                  '已选择远程缓存源：$dir，在「离线缓存」页查看/播放',
                                );
                              },
                      ),
                    ),
                  ],
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.add),
                    title: const Text('添加新目录…'),
                    onTap: pickAddType,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                Get.back();
                try {
                  PathUtils.openDir(downloadPath);
                } catch (e) {
                  SmartDialog.showToast('打开失败：$e');
                }
              },
              child: const Text('打开当前'),
            ),
            TextButton(
              onPressed: () async {
                Get.back();
                try {
                  Utils.copyText(downloadPath);
                  SmartDialog.showToast('路径已复制');
                } catch (e) {
                  SmartDialog.showToast('复制失败：$e');
                }
              },
              child: const Text('复制路径'),
            ),
            TextButton(onPressed: Get.back, child: const Text('完成')),
          ],
        );
      },
    ),
  );
}

class _RemoteSourceTile extends StatelessWidget {
  const _RemoteSourceTile({
    required this.title,
    required this.selected,
    required this.icon,
    this.onTap,
    this.onRemove,
  });

  final String title;
  final bool selected;
  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: selected
            ? colorScheme.primary.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: Icon(
            selected ? Icons.check_circle : icon,
            key: ValueKey(selected ? 'selected' : icon.codePoint),
            size: selected ? 22 : 20,
            color: selected ? colorScheme.primary : null,
          ),
        ),
        title: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 180),
          style: TextStyle(
            color: selected ? colorScheme.primary : colorScheme.onSurface,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          ),
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: onRemove == null
            ? null
            : IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: '移除该远程目录',
                onPressed: onRemove,
              ),
        onTap: onTap,
      ),
    );
  }
}

/// 添加一个远程 WebDAV 缓存目录（共用「远程缓存配置」的地址与账号）。
Future<void> _addRemoteDir(
  BuildContext context,
  List<String> remoteDirs,
  StateSetter setDialogState,
  VoidCallback setState,
) async {
  final ctl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      clipBehavior: Clip.hardEdge,
      title: const Text('添加远程 WebDAV 目录'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '使用「远程缓存配置」里填写的地址与账号连接；这里只填远程缓存所在的目录路径。',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ctl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: '远程目录路径',
              hintText: '/PiliPlus/cache',
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final selected = await showRemoteDirPicker(context);
                if (selected != null && context.mounted) {
                  ctl.text = selected;
                  ctl.selection = TextSelection.collapsed(
                    offset: ctl.text.length,
                  );
                }
              },
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('浏览 WebDAV 文件夹（不显示文件）'),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: Get.back, child: const Text('取消')),
        TextButton(
          onPressed: () => Get.back(result: true),
          child: const Text('添加'),
        ),
      ],
    ),
  );
  if (ok != true) {
    ctl.dispose();
    return;
  }
  var dir = ctl.text.trim();
  ctl.dispose();
  if (dir.isEmpty) {
    SmartDialog.showToast('目录不能为空');
    return;
  }
  if (!dir.startsWith('/')) dir = '/$dir';
  if (dir.length > 1 && dir.endsWith('/')) {
    dir = dir.substring(0, dir.length - 1);
  }
  if (!remoteDirs.contains(dir)) {
    remoteDirs.add(dir);
    await GStorage.setting.put(SettingBoxKey.cacheRemoteDirs, remoteDirs);
    Get.find<DownloadService>().initDownloadList();
    SmartDialog.showToast('已添加远程缓存目录：$dir');
  } else {
    SmartDialog.showToast('该远程目录已存在');
  }
  setDialogState(() {});
  setState();
}

/// value 为空字符串代表恢复默认。
Future<void> _applyDownloadPath(String value) async {
  try {
    if (value.isEmpty) {
      downloadPath = defDownloadPath;
      await GStorage.setting.delete(SettingBoxKey.downloadPath);
    } else {
      // 目录创建失败不阻断设置（如 SAF 路径），设置本身必须落库。
      try {
        final dir = Directory(value);
        if (!dir.existsSync()) await dir.create(recursive: true);
      } catch (_) {}
      downloadPath = value;
      await GStorage.setting.put(SettingBoxKey.downloadPath, value);
    }
    Get.find<DownloadService>().initDownloadList();
    SmartDialog.showToast(
      value.isEmpty ? '已恢复默认下载目录' : '下载缓存目录已设为：$value',
    );
  } catch (e) {
    SmartDialog.showToast('设置失败：$e');
  }
}

/// 远程缓存：可自定义 WebDAV 地址、账号、密码与目录路径。
Future<void> _showRemoteConfigDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final uriCtl = TextEditingController(text: Pref.cacheRemoteUri);
  final userCtl = TextEditingController(text: Pref.cacheRemoteUsername);
  final passCtl = TextEditingController(text: Pref.cacheRemotePassword);
  final dirCtl = TextEditingController(text: Pref.cacheRemoteDir);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      clipBehavior: Clip.hardEdge,
      title: const Text('远程缓存配置（WebDAV）'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: uriCtl,
              decoration: const InputDecoration(
                labelText: '地址',
                hintText: 'https://dav.example.com/remote.php/dav',
              ),
            ),
            TextField(
              controller: userCtl,
              decoration: const InputDecoration(labelText: '账号'),
            ),
            TextField(
              controller: passCtl,
              obscureText: true,
              decoration: const InputDecoration(labelText: '密码'),
            ),
            TextField(
              controller: dirCtl,
              decoration: const InputDecoration(
                labelText: '缓存目录路径',
                hintText: '/PiliPlus/cache',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: Get.back,
          child: Text(
            '取消',
            style: TextStyle(color: ColorScheme.of(context).outline),
          ),
        ),
        TextButton(
          onPressed: () => Get.back(result: true),
          child: const Text('保存'),
        ),
      ],
    ),
  );
  if (confirmed != true) {
    uriCtl.dispose();
    userCtl.dispose();
    passCtl.dispose();
    dirCtl.dispose();
    return;
  }
  final uri = uriCtl.text.trim();
  final user = userCtl.text.trim();
  final pass = passCtl.text;
  final dir = dirCtl.text.trim();
  uriCtl.dispose();
  userCtl.dispose();
  passCtl.dispose();
  dirCtl.dispose();

  await GStorage.setting.put(SettingBoxKey.cacheRemoteUri, uri);
  await GStorage.setting.put(SettingBoxKey.cacheRemoteUsername, user);
  await GStorage.setting.put(SettingBoxKey.cacheRemotePassword, pass);
  await GStorage.setting.put(SettingBoxKey.cacheRemoteDir, dir);
  setState();

  final service = Get.find<DownloadService>();
  if (uri.isEmpty || dir.isEmpty) {
    await service.initDownloadList();
    SmartDialog.showToast('远程缓存配置已保存');
    return;
  }
  SmartDialog.showLoading(msg: '正在连接并扫描远程缓存…');
  Object? failure;
  try {
    await service.initDownloadList();
  } catch (e) {
    failure = e;
  } finally {
    SmartDialog.dismiss(status: SmartStatus.loading);
  }
  final error = failure?.toString() ?? service.lastRemoteCacheError;
  SmartDialog.showToast(
    error == null
        ? '远程缓存已生效，共 ${service.remoteCacheCount} 个视频'
        : '配置已保存，但远程扫描失败：$error',
    displayTime: error == null
        ? const Duration(seconds: 2)
        : const Duration(seconds: 6),
  );
}

/// 把下载缓存按原生 pageDir/entryDir 目录结构同步到 WebDAV，
/// 使远程缓存能被原生离线缓存页识别与播放（不是 zip 包）。
Future<void> _exportToRemote() async {
  final uri = Pref.cacheRemoteUri;
  if (uri.isEmpty) {
    SmartDialog.showToast('请先在「远程缓存配置」里填写 WebDAV 地址');
    return;
  }
  SmartDialog.showLoading(msg: '正在同步缓存到远程…');
  try {
    final sourceDir = Directory(downloadPath);
    if (!sourceDir.existsSync() || sourceDir.listSync().isEmpty) {
      SmartDialog.dismiss(status: SmartStatus.loading);
      SmartDialog.showToast('当前没有可导出的缓存');
      return;
    }
    final client =
        webdav.newClient(
            uri,
            user: Pref.cacheRemoteUsername,
            password: Pref.cacheRemotePassword,
          )
          ..setHeaders({'accept-charset': 'utf-8'})
          ..setConnectTimeout(12000)
          ..setReceiveTimeout(30000)
          ..setSendTimeout(30000);
    var remoteRoot = Pref.cacheRemoteDir;
    if (!remoteRoot.startsWith('/')) remoteRoot = '/$remoteRoot';
    if (remoteRoot.endsWith('/')) {
      remoteRoot = remoteRoot.substring(0, remoteRoot.length - 1);
    }
    await client.mkdirAll(remoteRoot);

    var uploadedFiles = 0;
    await for (final pageDir in sourceDir.list()) {
      if (pageDir is! Directory) continue;
      final pageName = path.basename(pageDir.path);
      await for (final entryDir in pageDir.list()) {
        if (entryDir is! Directory) continue;
        final entryName = path.basename(entryDir.path);
        final remoteEntryDir = '$remoteRoot/$pageName/$entryName';
        await client.mkdirAll(remoteEntryDir);
        await for (final file in entryDir.list(recursive: true)) {
          if (file is! File) continue;
          final rel = path.relative(file.path, from: entryDir.path);
          final remoteFile = '$remoteEntryDir/$rel';
          try {
            await client.writeFromFile(file.path, remoteFile);
            uploadedFiles++;
          } catch (_) {}
        }
      }
    }
    SmartDialog.dismiss(status: SmartStatus.loading);
    SmartDialog.showToast('已同步 $uploadedFiles 个文件到远程：$remoteRoot');
  } catch (e) {
    SmartDialog.dismiss(status: SmartStatus.loading);
    SmartDialog.showToast('导出失败：$e');
  }
}

void _clearAllCache(BuildContext context, VoidCallback setState) {
  showConfirmDialog(
    context: context,
    title: const Text('确定清空所有已缓存视频？此操作不可恢复。'),
    onConfirm: () async {
      SmartDialog.showLoading();
      try {
        final dir = Directory(downloadPath);
        if (dir.existsSync()) {
          for (final entity in dir.listSync()) {
            if (entity is Directory) {
              await entity.delete(recursive: true);
            } else {
              await entity.delete();
            }
          }
        }
        Get.find<DownloadService>()
          ..downloadList.clear()
          ..initDownloadList();
        setState();
        SmartDialog.dismiss(status: SmartStatus.loading);
        SmartDialog.showToast('已清空所有缓存');
      } catch (e) {
        SmartDialog.dismiss(status: SmartStatus.loading);
        SmartDialog.showToast('清空失败：$e');
      }
    },
  );
}

Future<int> _dirSize(Directory dir) async {
  var total = 0;
  try {
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        total += await entity.length();
      }
    }
  } catch (_) {}
  return total;
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}
