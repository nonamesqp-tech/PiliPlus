import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webdav_client/webdav_client.dart' as webdav;

/// 浏览 WebDAV 并选择一个目录。
///
/// 服务器返回的普通文件会在进入列表前过滤，界面只展示可进入的文件夹。
Future<String?> showRemoteDirPicker(
  BuildContext context, {
  String initialPath = '/',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RemoteDirPickerDialog(initialPath: initialPath),
  );
}

class _RemoteDirPickerDialog extends StatefulWidget {
  const _RemoteDirPickerDialog({required this.initialPath});

  final String initialPath;

  @override
  State<_RemoteDirPickerDialog> createState() => _RemoteDirPickerDialogState();
}

class _RemoteDirPickerDialogState extends State<_RemoteDirPickerDialog> {
  late final _client =
      webdav.newClient(
          Pref.cacheRemoteUri,
          user: Pref.cacheRemoteUsername,
          password: Pref.cacheRemotePassword,
        )
        ..setConnectTimeout(12000)
        ..setReceiveTimeout(20000)
        ..setSendTimeout(20000);

  late String _currentPath = _normalize(widget.initialPath);
  final _directories = <String>[];
  bool _loading = true;
  Object? _error;
  int _generation = 0;

  static String _normalize(String value) {
    var result = value.trim();
    if (result.isEmpty) return '/';
    if (!result.startsWith('/')) result = '/$result';
    while (result.length > 1 && result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  static String _nameOf(String path) {
    if (path == '/') return '/';
    return path.substring(path.lastIndexOf('/') + 1);
  }

  static String _parentOf(String path) {
    if (path == '/') return '/';
    final index = path.lastIndexOf('/');
    return index <= 0 ? '/' : path.substring(0, index);
  }

  @override
  void initState() {
    super.initState();
    _load(_currentPath);
  }

  @override
  void dispose() {
    _generation++;
    _client.c.close(force: true);
    super.dispose();
  }

  Future<void> _load(String path) async {
    final target = _normalize(path);
    final generation = ++_generation;
    setState(() {
      _currentPath = target;
      _loading = true;
      _error = null;
      _directories.clear();
    });

    if (Pref.cacheRemoteUri.isEmpty) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = '请先在「远程缓存配置」中填写 WebDAV 地址';
      });
      return;
    }

    try {
      final listing = await _client.readDir(target);
      if (!mounted || generation != _generation) return;
      final result = <String>[];
      for (final item in listing) {
        // 文件和 isDir 未知的条目都不进入目录选择器。
        if (item.isDir != true) continue;
        final rawPath = item.path;
        if (rawPath == null || rawPath.trim().isEmpty) continue;
        final directory = _normalize(rawPath);
        // PROPFIND 通常会把当前目录本身也放在响应里。
        if (directory == target) continue;
        if (!result.contains(directory)) result.add(directory);
      }
      result.sort(
        (a, b) => _nameOf(a).toLowerCase().compareTo(_nameOf(b).toLowerCase()),
      );
      setState(() {
        _directories
          ..clear()
          ..addAll(result);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      clipBehavior: Clip.hardEdge,
      titlePadding: EdgeInsets.zero,
      title: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
        child: Row(
          children: [
            IconButton(
              tooltip: _currentPath == '/' ? '关闭' : '上一级',
              onPressed: () {
                if (_currentPath == '/') {
                  Navigator.of(context).pop();
                } else {
                  _load(_parentOf(_currentPath));
                }
              },
              icon: Icon(
                _currentPath == '/' ? Icons.close : Icons.arrow_back,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('选择远程文件夹'),
                  Text(
                    _currentPath,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '刷新',
              onPressed: _loading ? null : () => _load(_currentPath),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 40),
                    const SizedBox(height: 12),
                    Text(
                      '目录读取失败：$_error',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => _load(_currentPath),
                      icon: const Icon(Icons.refresh),
                      label: const Text('重试'),
                    ),
                  ],
                ),
              )
            : _directories.isEmpty
            ? const Center(child: Text('这个目录里没有子文件夹'))
            : ListView.builder(
                itemCount: _directories.length,
                itemBuilder: (context, index) {
                  final directory = _directories[index];
                  return ListTile(
                    key: ValueKey(directory),
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(_nameOf(directory)),
                    subtitle: Text(
                      directory,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _load(directory),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _loading || _error != null
              ? null
              : () => Navigator.of(context).pop(_currentPath),
          child: const Text('选择当前目录'),
        ),
      ],
    );
  }
}
