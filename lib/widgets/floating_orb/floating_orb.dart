import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:PiliPlus/widgets/floating_orb/orb_controller.dart';
import 'package:PiliPlus/widgets/floating_orb/orb_panel.dart';

const double _kOrbSize = 56.0;
const double _kEdge = 12.0;
/// 沉入屏幕边缘的一半球宽：只露半颗球。
const double _kHalfOrb = _kOrbSize / 2;
const Duration _kMoveDuration = Duration(milliseconds: 220);

/// 应用内悬浮球入口：由 lead 在 main.dart 的 Stack 最外层挂载。
/// 自身只读取 OrbController 的可见性，不接管页面其它点击。
class FloatingOrb extends StatelessWidget {
  const FloatingOrb({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!OrbController.to.orbVisible.value) {
        return const SizedBox.shrink();
      }
      return const _OrbHost();
    });
  }
}

class _OrbHost extends StatefulWidget {
  const _OrbHost();

  @override
  State<_OrbHost> createState() => _OrbHostState();
}

class _OrbHostState extends State<_OrbHost> {
  @override
  void initState() {
    super.initState();
    OrbController.to.markActive();
  }

  double _defaultX(Size size) =>
      (size.width - _kOrbSize - _kEdge).clamp(0.0, size.width - _kOrbSize);

  double _defaultY(Size size) => size.height * 0.55;

  double _clampX(double x, Size size) {
    // 拖动（使用中）始终整颗完整显示在屏幕内。
    final minX = _kEdge;
    final maxX = (size.width - _kOrbSize - _kEdge).clamp(_kEdge, double.infinity);
    return x.clamp(minX, maxX);
  }

  double _clampY(double y, Size size) {
    final maxY = (size.height - _kOrbSize - _kEdge).clamp(_kEdge, double.infinity);
    return y.clamp(_kEdge, maxY);
  }

  /// 闲置（半沉）时按所在半屏只露半颗球；使用中整颗完整贴边显示。
  /// 纯函数计算，不依赖 controller 的 timer 副作用。
  double _resolvedX(Size size) {
    final controller = OrbController.to;
    final rawX = controller.orbX.value ?? _defaultX(size);
    final isLeft = rawX + _kOrbSize / 2 < size.width / 2;
    if (controller.orbIdle.value && !controller.isDragging.value) {
      // 闲置不用：一半沉入最近边缘。
      return isLeft ? -_kHalfOrb : size.width - _kHalfOrb;
    }
    // 使用中：整颗完整显示，贴内侧边距 12dp。
    return isLeft
        ? _kEdge.clamp(0.0, size.width - _kOrbSize)
        : (size.width - _kOrbSize - _kEdge).clamp(0.0, size.width - _kOrbSize);
  }

  void _handlePanUpdate(DragUpdateDetails details, Size size) {
    final controller = OrbController.to;
    final baseX = controller.orbX.value ?? _defaultX(size);
    final baseY = controller.orbY.value ?? _defaultY(size);
    controller.orbX.value = _clampX(baseX + details.delta.dx, size);
    controller.orbY.value = _clampY(baseY + details.delta.dy, size);
    controller.markActive();
  }

  void _handlePanEnd(Size size) {
    final controller = OrbController.to;
    controller.setScreenSize(size);
    controller.snapToEdge();
    controller.orbY.value = _clampY(controller.orbY.value ?? _defaultY(size), size);
    controller.persistPosition(); // 松手即记住位置
    controller.markActive();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final theme = Theme.of(context);
    OrbController.to.setScreenSize(size);
    // 首次拿到屏幕尺寸时主动贴一次边；orbX 一旦有值就不再重复 snap，
    // 避免每帧 snap 打断拖动或覆盖用户已选的位置。
    if (OrbController.to.orbX.value == null) {
      OrbController.to.snapToEdge();
    }

    return Positioned.fill(
      child: Stack(
        children: <Widget>[
          Obx(() {
            final x = _resolvedX(size);
            final y = _clampY(OrbController.to.orbY.value ?? _defaultY(size), size);
            return AnimatedPositioned(
              duration: OrbController.to.isDragging.value
                  ? Duration.zero
                  : _kMoveDuration,
              curve: Curves.easeOut,
              left: x,
              top: y,
              width: _kOrbSize,
              height: _kOrbSize,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  OrbController.to.expanded.value =
                      !OrbController.to.expanded.value;
                  OrbController.to.markActive();
                },
                onPanStart: (_) {
                  OrbController.to.isDragging.value = true;
                  OrbController.to.markActive();
                },
                onPanUpdate: (details) => _handlePanUpdate(details, size),
                onPanEnd: (_) {
                  OrbController.to.isDragging.value = false;
                  _handlePanEnd(size);
                },
                onPanCancel: () {
                  OrbController.to.isDragging.value = false;
                  OrbController.to.snapToEdge();
                },
                child: Obx(
                  () => Opacity(
                    opacity: OrbController.to.orbIdle.value ? 0.35 : 1.0,
                    child: const _OrbBall(),
                  ),
                ),
              ),
            );
          }),
          Obx(() {
            if (!OrbController.to.expanded.value) {
              return const SizedBox.shrink();
            }
            final x = _resolvedX(size);
            final y = _clampY(OrbController.to.orbY.value ?? _defaultY(size), size);
            return _buildPanelPositioned(context, size, x, y, theme);
          }),
        ],
      ),
    );
  }

  Widget _buildPanelPositioned(
    BuildContext context,
    Size size,
    double ballX,
    double ballY,
    ThemeData theme,
  ) {
    const panelGap = 8.0;
    const estimatedPanelHeight = 230.0;
    final panelWidth = (260.0).clamp(0.0, size.width - _kEdge * 2);
    final placeAbove = ballY > estimatedPanelHeight + panelGap + _kEdge;
    final maxHeight = placeAbove
        ? (ballY - panelGap - _kEdge).clamp(80.0, size.height)
        : (size.height - (ballY + _kOrbSize + panelGap) - _kEdge)
            .clamp(80.0, size.height);
    final top = placeAbove
        ? (ballY - estimatedPanelHeight - panelGap).clamp(
            _kEdge,
            (size.height - _kEdge - estimatedPanelHeight).clamp(_kEdge, size.height),
          )
        : (ballY + _kOrbSize + panelGap).clamp(
            _kEdge,
            (size.height - _kEdge - estimatedPanelHeight).clamp(_kEdge, size.height),
          );
    final left = ballX + _kOrbSize / 2 >= size.width / 2
        ? (ballX + _kOrbSize - panelWidth).clamp(
            _kEdge,
            (size.width - _kEdge - panelWidth).clamp(_kEdge, size.width),
          )
        : ballX.clamp(
            _kEdge,
            (size.width - _kEdge - panelWidth).clamp(_kEdge, size.width),
          );

    return Positioned(
      left: left,
      top: top,
      width: panelWidth,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: const OrbPanel(),
      ),
    );
  }
}

class _OrbBall extends StatelessWidget {
  const _OrbBall();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Obx(() {
      final expanded = OrbController.to.expanded.value;
      return Container(
        width: _kOrbSize,
        height: _kOrbSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colorScheme.surface.withValues(alpha: 0.55),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: expanded ? 0.75 : 0.35),
            width: expanded ? 1.6 : 1.0,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.22),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Center(
              child: Icon(
                expanded ? Icons.close : Icons.auto_awesome,
                color: colorScheme.primary,
                size: 26,
              ),
            ),
          ),
        ),
      );
    });
  }
}
