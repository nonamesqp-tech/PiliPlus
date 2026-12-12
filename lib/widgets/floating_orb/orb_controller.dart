import 'dart:async';

import 'dart:ui' show Size;

import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

import 'package:PiliPlus/plugin/pl_player/controller.dart' show PlPlayerController;
import 'package:PiliPlus/services/ai_summary/ai_summary_model.dart';
import 'package:PiliPlus/services/ai_summary/ai_summary_service.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

/// 当前视频页面的快照信息，由视频页 controller 写入。
class OrbInfo {
  final String bvid;
  final int cid;
  final String heroTag;
  final int? upMid;
  final String? title;

  OrbInfo({
    required this.bvid,
    required this.cid,
    required this.heroTag,
    this.upMid,
    this.title,
  });
}

/// 悬浮卡片展示的数据。
class OrbResultCard {
  final String title;
  final String summary;
  final List<AiOutlineItem> outline;
  final String source;
  final DateTime createdAt;
  final String bvid;
  final int cid;
  final int? upMid;

  OrbResultCard({
    required this.title,
    required this.summary,
    required this.outline,
    required this.source,
    required this.createdAt,
    this.bvid = '',
    this.cid = 0,
    this.upMid,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'summary': summary,
    'outline': outline
        .map((e) => <String, dynamic>{
              'timestamp': e.timestamp,
              'title': e.title,
              'content': e.content,
            })
        .toList(),
    'source': source,
    'createdAt': createdAt.toIso8601String(),
    'bvid': bvid,
    'cid': cid,
    'upMid': upMid,
  };

  factory OrbResultCard.fromJson(Map<String, dynamic> json) {
    final rawOutline = json['outline'];
    final outline = <AiOutlineItem>[];
    if (rawOutline is List) {
      for (final item in rawOutline) {
        if (item is! Map) continue;
        final m = Map<String, dynamic>.from(item);
        outline.add(AiOutlineItem(
          timestamp: m['timestamp'] is int ? m['timestamp'] as int : null,
          title: (m['title'] as String?) ?? '',
          content: (m['content'] as String?) ?? '',
        ));
      }
    }
    return OrbResultCard(
      title: (json['title'] as String?) ?? '',
      summary: (json['summary'] as String?) ?? '',
      outline: outline,
      source: (json['source'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      bvid: (json['bvid'] as String?) ?? '',
      cid: (json['cid'] as int?) ?? 0,
      upMid: json['upMid'] is int ? json['upMid'] as int : null,
    );
  }
}

class OrbController extends GetxController {
  static OrbController get to => Get.find<OrbController>();

  final RxBool isMuted = false.obs;
  final RxBool orbVisible = true.obs;
  final RxBool expanded = false.obs;
  final RxBool summarizing = false.obs;
  final RxString progressStage = ''.obs;
  final RxDouble progress = 0.0.obs;
  final Rxn<OrbResultCard> resultCard = Rxn<OrbResultCard>();
  final RxBool cardExpanded = false.obs;
  final Rxn<OrbInfo> currentVideo = Rxn<OrbInfo>();

  /// AI 总结历史（最新在前，持久化到 GStorage.setting）
  final RxList<OrbResultCard> history = <OrbResultCard>[].obs;
  final RxBool historyExpanded = false.obs;
  final RxString historyQuery = ''.obs;
  static const int _maxHistory = 30;

  /// 悬浮球位置与闲置态提升到常驻控制器， widget 重建不再丢失。
  final Rxn<double> orbX = Rxn<double>();
  final Rxn<double> orbY = Rxn<double>();
  final RxBool orbIdle = false.obs;
  final RxBool isDragging = false.obs;

  /// 由悬浮球 build 写入屏幕宽度，供自动贴边使用。
  double? _screenWidth;
  void setScreenSize(Size size) => _screenWidth = size.width;

  static const double orbSize = 56.0;
  static const double edge = 12.0;

  /// 吸附到最近的左右边缘（X 贴边，Y 保持）。
  void snapToEdge() {
    final w = _screenWidth;
    if (w == null) return;
    final half = orbSize / 2;
    final x = orbX.value ?? (w - half);
    final snapLeft = x + orbSize / 2 < w / 2;
    // 只露半颗球：左侧 left=-28，右侧 left=w-28。
    orbX.value = snapLeft ? -half : w - half;
  }

  static const Duration _idleDelay = Duration(seconds: 4);
  Timer? _idleTimer;

  double? _volumeBeforeMute;

  @override
  void onInit() {
    orbVisible.value = Pref.orbEnabled;
    _loadHistory();
    _loadPosition();
    super.onInit();
  }

  /// 恢复上次保存的悬浮球位置。
  void _loadPosition() {
    final x = Pref.orbPosX;
    final y = Pref.orbPosY;
    if (x != null) orbX.value = x;
    if (y != null) orbY.value = y;
  }

  /// 保存当前贴边位置，重启 App 后恢复。
  void persistPosition() {
    try {
      final x = orbX.value;
      final y = orbY.value;
      if (x != null) GStorage.setting.put(SettingBoxKey.orbPosX, x);
      if (y != null) GStorage.setting.put(SettingBoxKey.orbPosY, y);
    } catch (_) {}
  }

  /// 从设置库重新载入（WebDAV 恢复设置后调用，让面板立刻反映新值）。
  void refreshFromStorage() {
    orbVisible.value = Pref.orbEnabled;
    _loadHistory();
    _loadPosition();
  }

  /// 读取历史：逐条容错，单条坏数据不再拖垮整个列表。
  void _loadHistory() {
    final list = <OrbResultCard>[];
    var skipped = 0;
    try {
      final raw = Pref.aiHistory;
      for (final e in raw) {
        if (e is! Map) {
          skipped++;
          continue;
        }
        try {
          list.add(OrbResultCard.fromJson(Map<String, dynamic>.from(e)));
        } catch (_) {
          skipped++;
        }
      }
    } catch (_) {
      skipped = -1;
    }
    historyLoadSkipped.value = skipped;
    history.value = list;
  }

  /// 读取历史时被跳过（解析失败）的条数；-1 表示整体读取异常。
  final RxInt historyLoadSkipped = 0.obs;

  /// 最近一次持久化失败的错误信息（空=正常），用于面板诊断显示。
  final RxString historyPersistError = ''.obs;

  void _persistHistory() {
    try {
      GStorage.setting.put(
        SettingBoxKey.aiHistory,
        history.map((e) => e.toJson()).toList(),
      );
      historyPersistError.value = '';
    } catch (e) {
      historyPersistError.value = e.toString();
    }
  }

  /// 用户有交互时清除闲置态，并在允许自动半隐藏时重启 4 秒计时。
  void markActive() {
    _idleTimer?.cancel();
    if (orbIdle.value) {
      orbIdle.value = false;
    }
    if (!Pref.orbAutoHide) return;
    _idleTimer = Timer(_idleDelay, () {
      orbIdle.value = true;
      snapToEdge(); // 闲置自动贴到最近边缘
    });
  }

  @override
  void onClose() {
    _idleTimer?.cancel();
    super.onClose();
  }

  void setCurrentVideo({
    required String bvid,
    required int cid,
    required String heroTag,
    int? upMid,
    String? title,
  }) {
    currentVideo.value = OrbInfo(
      bvid: bvid,
      cid: cid,
      heroTag: heroTag,
      upMid: upMid,
      title: title,
    );
  }

  /// 只静音当前 App 内的播放器，不改系统音量。
  Future<void> toggleMute() async {
    try {
      final controller = PlPlayerController.instance;
      final player = controller?.videoPlayerController;
      if (isMuted.value) {
        // 恢复：用静音前记住的应用内音量，兜底 1.0。
        final target = (_volumeBeforeMute ?? 1.0).clamp(0.0, 1.0);
        await player?.setVolume(target * 100);
        controller?.volume.value = target;
        isMuted.value = false;
      } else {
        // 静音：记住当前非零应用内音量，再把播放器增益置 0。
        final current = controller?.volume.value ?? 1.0;
        if (current > 0) _volumeBeforeMute = current;
        await player?.setVolume(0);
        controller?.volume.value = 0.0;
        isMuted.value = true;
      }
    } catch (_) {
      // 播放器不可用时仍翻转状态，保证 UI 可继续操作。
      isMuted.value = !isMuted.value;
    }
  }

  Future<void> startSummary() async {
    final video = currentVideo.value;
    if (video == null) {
      progressStage.value = '未在当前视频页';
      return;
    }

    summarizing.value = true;
    progress.value = 0.0;
    progressStage.value = '准备中';
    try {
      final result = await AiSummaryService.summarize(
        bvid: video.bvid,
        cid: video.cid,
        upMid: video.upMid,
        videoTitle: video.title,
        mode: Pref.aiSummarySource,
        onProgress: (String stage, double value) {
          progressStage.value = stage;
          progress.value = value;
        },
      );
      final card = OrbResultCard(
        title: result.title,
        summary: result.summary,
        outline: result.outline,
        source: result.source,
        createdAt: DateTime.now(),
        bvid: video.bvid,
        cid: video.cid,
        upMid: video.upMid,
      );
      resultCard.value = card;
      history.insert(0, card);
      if (history.length > _maxHistory) {
        history.removeRange(_maxHistory, history.length);
      }
      _persistHistory();
      cardExpanded.value = true;
    } catch (e) {
      resultCard.value = OrbResultCard(
        title: '总结失败',
        summary: e.toString(),
        outline: <AiOutlineItem>[],
        source: '错误',
        createdAt: DateTime.now(),
      );
      cardExpanded.value = true;
    } finally {
      summarizing.value = false;
    }
  }

  /// 是否已配置自定义 AI（API 地址与 Key 齐备）。
  bool get hasCustomAi =>
      Pref.aiApiKey.trim().isNotEmpty && Pref.aiApiBaseUrl.trim().isNotEmpty;

  /// 用自定义 AI 对卡片所属视频重新总结（卡片上的「用自己的 AI 总结」按钮）。
  Future<void> resummarizeWithCustom() async {
    final card = resultCard.value;
    final video = currentVideo.value;
    final bvid = (card != null && card.bvid.isNotEmpty) ? card.bvid : video?.bvid;
    if (bvid == null || bvid.isEmpty) {
      SmartDialog.showToast('无法确定视频，无法重新总结');
      return;
    }
    if (!hasCustomAi) {
      SmartDialog.showToast('未配置自定义 AI，请到「设置 → AI 设置」填写 API 地址与 Key');
      return;
    }
    final cid = (card != null && card.cid != 0) ? card.cid : (video?.cid ?? 0);
    final upMid = card?.upMid ?? video?.upMid;
    final videoTitle = video?.title;

    summarizing.value = true;
    progress.value = 0.0;
    progressStage.value = '自定义 AI 总结中…';
    try {
      final result = await AiSummaryService.summarize(
        bvid: bvid,
        cid: cid,
        upMid: upMid,
        videoTitle: card?.title.isNotEmpty == true ? card!.title : videoTitle,
        mode: 'custom',
        onProgress: (String stage, double value) {
          progressStage.value = stage;
          progress.value = value;
        },
      );
      final newCard = OrbResultCard(
        title: result.title,
        summary: result.summary,
        outline: result.outline,
        source: result.source,
        createdAt: DateTime.now(),
        bvid: bvid,
        cid: cid,
        upMid: upMid,
      );
      resultCard.value = newCard;
      history.insert(0, newCard);
      if (history.length > _maxHistory) {
        history.removeRange(_maxHistory, history.length);
      }
      _persistHistory();
      cardExpanded.value = true;
    } catch (e) {
      SmartDialog.showToast('自定义 AI 总结失败：$e');
    } finally {
      summarizing.value = false;
    }
  }

  /// 从历史记录打开某条总结到悬浮卡片。
  void openHistoryItem(int index) {
    if (index < 0 || index >= history.length) return;
    resultCard.value = history[index];
    cardExpanded.value = true;
  }

  void clearHistory() {
    history.clear();
    _persistHistory();
  }

  void closeCard() {
    resultCard.value = null;
    cardExpanded.value = false;
  }
}
