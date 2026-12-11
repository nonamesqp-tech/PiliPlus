import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';

import 'package:PiliPlus/widgets/floating_orb/orb_controller.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

/// 悬浮球历史总结面板：由 OrbPanel 的「历史记录」按钮打开，
/// 经 OrbHistoryOverlay 挂在 main 最外层 Stack，不依赖 Navigator。
class OrbHistorySheet extends StatelessWidget {
  const OrbHistorySheet({super.key, this.maxHeight});

  /// 覆层传入的真实可用高度；MediaQuery 在此上下文不可靠时用它兜底。
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);

    return Material(
      color: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: maxHeight ?? (size.height * 0.55),
        child: Column(
          mainAxisSize: MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
              // 顶部拖拽指示条
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 4),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.onSurface.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 8, 10),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.history, size: 20, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '历史总结',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Obx(
                      () => Text(
                        '${OrbController.to.history.length} 条',
                        style: TextStyle(
                          fontSize: 11,
                          color: colorScheme.onSurface.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => OrbController.to.clearHistory(),
                      child: Text(
                        '清空全部',
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // 搜索框：按 标题 / 总结 / 来源 过滤
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: _HistorySearchField(colorScheme: colorScheme),
              ),
              Divider(height: 1, color: colorScheme.primary.withValues(alpha: 0.18)),
              Expanded(
                child: Obx(() {
                  final history = OrbController.to.history;
                  final query = OrbController.to.historyQuery.value.trim();
                  final match = query.isEmpty
                      ? null
                      : query.toLowerCase();
                  // 过滤后保留原始下标（openHistoryItem 按 history 下标取）
                  final entries = <(int, OrbResultCard)>[
                    for (var i = 0; i < history.length; i++)
                      if (match == null ||
                          history[i].title.toLowerCase().contains(match) ||
                          history[i].summary.toLowerCase().contains(match) ||
                          history[i].source.toLowerCase().contains(match))
                        (i, history[i]),
                  ];
                  if (entries.isEmpty) {
                    final skipped = OrbController.to.historyLoadSkipped.value;
                    final tip = history.isEmpty
                        ? (skipped > 0
                              ? '已有记录读取失败（$skipped 条）'
                              : '暂无历史总结')
                        : '没有匹配的记录';
                    return SizedBox(
                      height: 180,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              tip,
                              style: TextStyle(
                                fontSize: 13,
                                color: colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '内存 ${history.length} 条 / 磁盘 ${Pref.aiHistory.length} 条',
                              style: TextStyle(
                                fontSize: 11,
                                color: colorScheme.onSurface.withValues(alpha: 0.45),
                              ),
                            ),
                            if (OrbController
                                .to
                                .historyPersistError
                                .value
                                .isNotEmpty) ...<Widget>[
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: Text(
                                  '写入错误：${OrbController.to.historyPersistError.value}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: colorScheme.error.withValues(
                                      alpha: 0.85,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                    itemCount: entries.length,
                    itemBuilder: (BuildContext context, int index) {
                      final (origIndex, item) = entries[index];
                      final preview = item.summary.length > 60
                          ? '${item.summary.substring(0, 60)}…'
                          : item.summary;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: colorScheme.surface.withValues(alpha: 0.35),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: colorScheme.primary.withValues(alpha: 0.18),
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            OrbController.to.openHistoryItem(origIndex);
                            OrbController.to.historyExpanded.value = false;
                          },
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _formatCreatedAt(item.createdAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: colorScheme.onSurface.withValues(alpha: 0.55),
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  preview,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: colorScheme.onSurface.withValues(alpha: 0.85),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '来源：${item.source}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colorScheme.primary.withValues(alpha: 0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        ),
      );
  }

  static String _formatCreatedAt(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$month-$day $hour:$minute';
  }
}

/// 历史搜索框：输入即过滤（标题/总结/来源），清空按钮复位。
class _HistorySearchField extends StatefulWidget {
  const _HistorySearchField({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  State<_HistorySearchField> createState() => _HistorySearchFieldState();
}

class _HistorySearchFieldState extends State<_HistorySearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: OrbController.to.historyQuery.value,
  );

  @override
  void initState() {
    super.initState();
    // 只靠 TextField.onChanged 在 IME 直接提交文本时可能不触发，
    // 用 controller 监听兜底，保证过滤一定联动。
    _controller.addListener(_syncQuery);
  }

  void _syncQuery() {
    final String text = _controller.text;
    if (text == OrbController.to.historyQuery.value) return;
    OrbController.to.historyQuery.value = text;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = OrbController.to.historyQuery.value;
    return TextField(
      controller: _controller,
      onChanged: (value) {
        OrbController.to.historyQuery.value = value;
        setState(() {});
      },
      style: TextStyle(fontSize: 13, color: widget.colorScheme.onSurface),
      decoration: InputDecoration(
        isDense: true,
        hintText: '搜索标题 / 总结 / 来源',
        hintStyle: TextStyle(
          fontSize: 13,
          color: widget.colorScheme.onSurface.withValues(alpha: 0.45),
        ),
        prefixIcon: Icon(
          Icons.search,
          size: 18,
          color: widget.colorScheme.onSurface.withValues(alpha: 0.55),
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 36,
          minHeight: 32,
        ),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                tooltip: '清空',
                icon: Icon(
                  Icons.clear,
                  size: 16,
                  color: widget.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
                onPressed: () {
                  _controller.clear();
                  OrbController.to.historyQuery.value = '';
                  setState(() {});
                },
              ),
        suffixIconConstraints: const BoxConstraints(
          minWidth: 32,
          minHeight: 32,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 8,
        ),
        filled: true,
        fillColor: widget.colorScheme.surface.withValues(alpha: 0.4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: widget.colorScheme.primary.withValues(alpha: 0.18),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: widget.colorScheme.primary.withValues(alpha: 0.18),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: widget.colorScheme.primary.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}

/// 全屏覆盖层（放在 main 的 Stack 里）：遮罩 + 底部历史面板。
/// 悬浮球 Stack 是 Navigator 的兄弟节点，无法用 showModalBottomSheet，
/// 因此用普通 Stack 覆盖层实现同样的交互。
class OrbHistoryOverlay extends StatelessWidget {
  const OrbHistoryOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (BuildContext ctx, BoxConstraints c) {
          // 用覆层真实约束算高度：MediaQuery.sizeOf 在根 Stack 下不一定可用。
          final double h = c.maxHeight.isFinite && c.maxHeight > 240
              ? c.maxHeight * 0.72
              : 520.0;
          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => OrbController.to.historyExpanded.value = false,
                  child: Container(color: Colors.black.withValues(alpha: 0.25)),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                // 覆层挂在 MaterialApp.builder 的根 Stack 上，够不到 App 的
                // Localizations，TextField 会因 MaterialLocalizations.of 抛
                // Null check operator 而整列变 ErrorWidget，这里补一份。
                child: Localizations(
                  locale: const Locale('zh', 'CN'),
                  delegates: const <LocalizationsDelegate<dynamic>>[
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                  ],
                  child: OrbHistorySheet(maxHeight: h),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
