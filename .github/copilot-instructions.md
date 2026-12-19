# Copilot 说明：PiliPlus 定制改版

这是 [PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus)（B 站第三方客户端，Flutter）的**定制改版**，
基线版本记录在 `docs/upstream-base.txt`，默认分支 `custom/2.2.1` 同时承载定制改动与跟随上游的 rebase。

## 本仓库自带的功能（改动都相对上游）

| 特性 | 主要文件 |
| --- | --- |
| 界面向 B 站原生靠拢（底 `#F4F4F6` / 白卡片 / 封面左下播放弹幕数 / 两行标题） | `lib/utils/theme_utils.dart`、`lib/common/widgets/video_card/`、`lib/common/style.dart`、`lib/pages/rcmd/view.dart` |
| 楼中楼对比度 | `lib/pages/video/reply/widgets/reply_item_grpc.dart` |
| 护眼模式（四档，含视频画面） | `lib/main.dart`（`eyeCareNotifier`）、`lib/pages/setting/models/style_settings.dart` |
| App 亮度（20–100%，不改系统亮度，预设档位） | 同上 + `lib/pages/setting/widgets/slider_dialog.dart` |
| 悬浮球工作台（应用内静音 / AI 总结 / 历史记录 + 搜索） | `lib/widgets/floating_orb/*`、`lib/main.dart` 根 Stack |
| AI 总结接任意 OpenAI 兼容接口、自定义提示词、历史留存 | `lib/http/ai_custom.dart`、`lib/services/ai_summary/*`、`lib/pages/setting/models/ai_settings.dart` |
| 离线缓存支持 WebDAV 远程缓存（本地 127.0.0.1 Range 代理） | `lib/services/download/remote_cache_proxy.dart`、`lib/services/download/download_service.dart` |
| 播放器右下角字幕开关 + 按视频记忆选择 | `lib/utils/subtitle_memory.dart`、`lib/pages/video/controller.dart`、`lib/plugin/pl_player/view/view.dart` |

特性清单的**唯一真相**是 `docs/features.json`；`README.md` 里 `<!-- FEATURES:START -->` 之间的段落和
`docs/release-notes.md` 都由 `python3 scripts/gen_readme.py` 生成，**不要手改这两处**，改完 json 再跑脚本。

## 构建前提（缺一不可，CI 的 `.github/workflows/custom-build.yml` 是参考实现）

1. Flutter **3.47.9**、`compileSdk/targetSdk = 37`。
2. 必须给 Flutter SDK 打项目自带的补丁：`bash scripts/apply-sdk-patches.sh <flutter根目录>`
   （其中 `bottom_sheet_ios_flutter.patch` 虽然叫 ios，Android 也需要）。
3. `pubspec.yaml` 里 `material_ui` 钉在 **1.11.1**，并对它打 9 个材料补丁：
   `bash scripts/apply-material-patches.sh`（脚本会从 `.dart_tool/package_config.json` 里找真实目录，
   国内镜像时目录是 `~/.pub-cache/hosted/pub.flutter-io.cn/material_ui-1.11.1`）。
4. 上游 `pubspec.lock` 里若干 git 依赖指向的提交已被 force-push（`not our ref`），
   所以 CI 会 `rm -f pubspec.lock` 后重新解析；**易漂移的四个上游 fork 依赖已全部内联到 `third_party/`**，
   不要把它们改回远端 git 依赖：
   - `canvas_danmaku`（上游新版删了 `DanmakuScreen.size`）
   - `extended_nested_scroll_view`（上游新版删了 `OnDrag`）
   - `flutter_cached_network_image_ce`（上游新版删了 `memCacheWidth`，且需保留 `dependency_overrides`）
   - `octo_image`（上游新版删了 `OctoProgressIndicatorBuilder`）

## 跟随上游（rebase）时怎么做

- 上游新 tag 出来后，`.github/workflows/sync-upstream.yml` 会自动 `git rebase --onto <新tag> <基线>`。
- 冲突常见于我们改过的文件：`lib/main.dart`、`lib/pages/setting/models/style_settings.dart`、
  `lib/utils/{storage_key,storage_pref,theme_utils}.dart`、`lib/pages/video/controller.dart`、
  `lib/pages/video/reply/widgets/reply_item_grpc.dart`、`lib/common/widgets/video_card/*`。
  解决原则：**保留上游新逻辑，把我们的定制点重新追加回去**（不要整段回退上游改动）。
- rebase 后必须：更新 `docs/upstream-base.txt`、`python3 scripts/gen_readme.py`、
  `flutter analyze`，再让 CI 构建通过才算完成。

## 约定

- 提交信息用中文，格式 `type(scope): 说明`，例如 `feat(player): 右下角字幕开关`。
- 只在必要时加注释，注释写「为什么」，不写「做了什么」。
- 不要提交 `android/key.properties`、`android/local.properties`、`*.jks`、构建产物。
- 签名：正版 `applicationId=com.example.piliplus`（与上游官方签名不同，装过一次官方包需先卸载）；
  ALT 共存版由 CI 用 `sed` 改成 `com.example.piliplus.alt` 构建，不要在源码里改死。
- 没有单元测试；验收靠 `flutter analyze` + CI 出包 + `docs/screenshots/` 里的真机截图（截图由维护者提供，不要伪造）。
