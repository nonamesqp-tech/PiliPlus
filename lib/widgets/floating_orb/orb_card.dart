import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:PiliPlus/widgets/floating_orb/orb_controller.dart';

/// AI 总结结果悬浮卡片。由 lead 挂在最外层 Stack 中，与 FloatingOrb 并列。
class OrbCard extends StatelessWidget {
  const OrbCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = OrbController.to;
      final card = controller.resultCard.value;
      if (!controller.cardExpanded.value || card == null) {
        return const SizedBox.shrink();
      }
      return _OrbCardHost(card: card);
    });
  }
}

class _OrbCardHost extends StatefulWidget {
  final OrbResultCard card;

  const _OrbCardHost({required this.card});

  @override
  State<_OrbCardHost> createState() => _OrbCardHostState();
}

class _OrbCardHostState extends State<_OrbCardHost> {
  double? _x;
  double? _y;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = (360.0).clamp(0.0, size.width - 32.0);
    final maxHeight = size.height * 0.6;
    // 默认出现在球上方：水平居中、靠上，低于 16dp 留边。
    final x = (_x ?? (size.width - width) / 2).clamp(16.0, size.width - width - 16.0);
    final y = (_y ?? 16.0).clamp(16.0, (size.height - maxHeight - 16.0).clamp(16.0, size.height));

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      left: x,
      top: y,
      width: width,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: _CardBody(
          card: widget.card,
          onPanUpdate: (details) {
            setState(() {
              _x = (x + details.delta.dx).clamp(16.0, size.width - width - 16.0);
              _y = (y + details.delta.dy)
                  .clamp(16.0, (size.height - maxHeight - 16.0).clamp(16.0, size.height));
            });
          },
        ),
      ),
    );
  }
}

class _CardBody extends StatelessWidget {
  final OrbResultCard card;
  final void Function(DragUpdateDetails details) onPanUpdate;

  const _CardBody({required this.card, required this.onPanUpdate});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: colorScheme.surface.withValues(alpha: 0.55),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: onPanUpdate,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 8),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.auto_awesome, size: 18, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            card.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatCreatedAt(card.createdAt),
                            style: TextStyle(
                              fontSize: 10,
                              color: colorScheme.onSurface.withValues(alpha: 0.55),
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      icon: const Icon(Icons.close, size: 18),
                      color: colorScheme.onSurface.withValues(alpha: 0.7),
                      onPressed: () => OrbController.to.closeCard(),
                    ),
                  ],
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '来源：${card.source}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    if (card.bvid.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Obx(() {
                        final controller = OrbController.to;
                        if (controller.summarizing.value) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              LinearProgressIndicator(
                                value: controller.progress.value > 0
                                    ? controller.progress.value
                                    : null,
                                minHeight: 3,
                                borderRadius: BorderRadius.circular(2),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                controller.progressStage.value,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          );
                        }
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              foregroundColor: colorScheme.primary,
                              side: BorderSide(
                                color: colorScheme.primary
                                    .withValues(alpha: 0.45),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(Icons.smart_toy_outlined, size: 16),
                            label: const Text(
                              '用自己的 AI 总结',
                              style: TextStyle(fontSize: 12),
                            ),
                            onPressed: controller.summarizing.value
                                ? null
                                : () => controller.resummarizeWithCustom(),
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: 8),
                    ..._buildSummary(context, card.summary),
                    if (card.outline.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        '大纲',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ...card.outline.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              if (item.timestamp != null)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8, top: 1),
                                  child: Text(
                                    _formatTimestamp(item.timestamp!),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: colorScheme.primary,
                                      fontFeatures: const <FontFeature>[
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  item.title.isEmpty
                                      ? item.content
                                      : '${item.title}${item.content.isEmpty ? '' : '：${item.content}'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: colorScheme.onSurface.withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 把 summary 按行拆成结构化展示：要点行（"- " / "• " / "1. " 等）用小圆点或序号
  /// + 文字的分点样式，其余行作为普通段落原文显示。所有文本均可长按复制。
  static List<Widget> _buildSummary(BuildContext context, String summary) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = TextStyle(
      fontSize: 13,
      height: 1.5,
      color: colorScheme.onSurface,
    );
    final marker = RegExp(r'^\s*(?:[-•*]\s+|(\d+)[.)、]\s*)');
    final result = <Widget>[];

    for (final line in summary.split(RegExp(r'\r?\n'))) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        result.add(const SizedBox(height: 6));
        continue;
      }
      final match = marker.firstMatch(trimmed);
      if (match == null) {
        result.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: SelectableText(trimmed, style: textStyle),
        ));
        continue;
      }
      final content = trimmed.substring(match.end);
      if (content.isEmpty) {
        result.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: SelectableText(trimmed, style: textStyle),
        ));
        continue;
      }
      final number = match.group(1);
      result.add(Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (number != null)
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 1),
                child: Text(
                  '$number.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 8),
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.primary.withValues(alpha: 0.8),
                  ),
                ),
              ),
            Expanded(
              child: SelectableText(content, style: textStyle),
            ),
          ],
        ),
      ));
    }
    return result;
  }

  static String _formatCreatedAt(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$month-$day $hour:$minute';
  }

  static String _formatTimestamp(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final minutes = safe ~/ 60;
    final rest = safe % 60;
    return '${minutes.toString().padLeft(2, '0')}:${rest.toString().padLeft(2, '0')}';
  }
}
