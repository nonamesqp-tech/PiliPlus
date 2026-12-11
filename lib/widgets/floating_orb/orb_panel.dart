import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:PiliPlus/widgets/floating_orb/orb_controller.dart';

/// 悬浮球展开后的小面板：一键静音 + AI 视频总结 + 进度。
class OrbPanel extends StatelessWidget {
  const OrbPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: colorScheme.surface.withValues(alpha: 0.55),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Obx(() {
            final controller = OrbController.to;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _PanelAction(
                    icon: controller.isMuted.value ? Icons.volume_off : Icons.volume_up,
                    label: controller.isMuted.value ? '取消静音' : '一键静音',
                    active: controller.isMuted.value,
                    onTap: controller.toggleMute,
                  ),
                  const SizedBox(height: 6),
                  _PanelAction(
                    icon: Icons.auto_awesome,
                    label: 'AI 视频总结',
                    active: false,
                    onTap: controller.summarizing.value ? null : controller.startSummary,
                  ),
                  if (controller.summarizing.value) ...<Widget>[
                    const SizedBox(height: 10),
                    LinearProgressIndicator(value: controller.progress.value),
                    const SizedBox(height: 4),
                    Text(
                      controller.progressStage.value.isEmpty
                          ? '总结中…'
                          : controller.progressStage.value,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  _PanelAction(
                    icon: Icons.history,
                    label: '历史记录',
                    active: false,
                    onTap: () {
                      controller.expanded.value = false;
                      controller.historyExpanded.value = true;
                    },
                  ),
                  if (controller.resultCard.value != null &&
                      !controller.summarizing.value) ...<Widget>[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => controller.cardExpanded.value = true,
                      icon: const Icon(Icons.article_outlined, size: 16),
                      label: const Text('查看总结卡片'),
                      style: TextButton.styleFrom(
                        foregroundColor: colorScheme.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _PanelAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  const _PanelAction({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: active
          ? Colors.red.withValues(alpha: 0.14)
          : colorScheme.primary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 18, color: active ? Colors.red : colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: active ? Colors.red : colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
