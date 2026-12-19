import 'package:PiliPlus/models_new/video/video_play_info/subtitle.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';

/// 按视频记住手动选过的字幕轨道（含 AI 字幕）。
///
/// 存「语言 + 是否 AI」而不是下标：同一视频不同次请求返回的字幕列表顺序可能不同，
/// AI 字幕也不一定每次都有，用下标会串台。
abstract final class SubtitleMemory {
  static Map<dynamic, dynamic> get _all {
    final raw = GStorage.setting.get(SettingBoxKey.subtitleChoice);
    if (raw is Map) return raw;
    return const <dynamic, dynamic>{};
  }

  /// 返回上次选择在 [subs] 中的下标（0 = 关闭）；
  /// null 表示没有记忆或记忆已失效，交给全局字幕偏好决定。
  static int? indexOf(String videoKey, List<Subtitle> subs) {
    final saved = _all[videoKey];
    if (saved is! Map) return null;
    if (saved['off'] == true) return 0;
    final lan = saved['lan'];
    if (lan is! String || lan.isEmpty) return null;
    final ai = saved['ai'] == true;
    for (int i = 0; i < subs.length; i++) {
      if (subs[i].lan == lan && subs[i].isAi == ai) return i + 1;
    }
    // AI 字幕这次没下发时，退到同语言的普通轨道
    for (int i = 0; i < subs.length; i++) {
      if (subs[i].lan == lan) return i + 1;
    }
    return null;
  }

  /// 记录选择；[sub] 为 null 表示关闭字幕。
  static Future<void> save(String videoKey, Subtitle? sub) async {
    final map = Map<dynamic, dynamic>.from(_all);
    // 先删再插，把最近访问的视频移到队尾，保证超限时按 LRU 淘汰最久未用项。
    map.remove(videoKey);
    map[videoKey] = sub == null
        ? <String, dynamic>{'off': true}
        : <String, dynamic>{'lan': sub.lan, 'ai': sub.isAi};
    // 只留最近 300 个视频，避免无限增长
    if (map.length > 300) {
      for (final k in map.keys.take(map.length - 300).toList()) {
        map.remove(k);
      }
    }
    await GStorage.setting.put(SettingBoxKey.subtitleChoice, map);
  }
}
