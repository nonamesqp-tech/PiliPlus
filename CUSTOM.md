# PiliPlus 自定义改版（Custom Build）

本仓库是 [bggRGjQaUbCoE/PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus) 的个人改版，
基线版本 **2.2.1**，在保持原版功能完整的前提下，补了几处「用起来更顺」的东西。

> 与原版的关系：仅新增，未删改原版任何功能入口。所有改动都在 `lib/` 内，不涉及上游已移除/重构的模块。

---

## 改了什么

### 1. 界面向 B 站原生靠拢

| 项 | 原版 | 本改版 |
|---|---|---|
| 页面底色 / 卡片 | 同色，卡片浮不出来 | 底 `#F4F4F6` + 卡片 `#FFFFFF`（深色 `#121212` / `#1E1F22`） |
| 视频卡片 | 时长徽标 + 底部统计行 | 封面左下播放/弹幕数白字、右下时长，36dp 黑色渐变底 |
| 封面比例 | 16:10 | 1.4（对齐原生） |
| 标题 | 单行/自适应 | 固定预留两行，字号 15 / 行高 1.32 |
| UP 行 | 纯文字 | 带 `UP` 描边标签 |
| 评论区楼中楼 | 底色与正文同色，几无分隔 | 楼中楼 `surfaceContainerHigh` 色块 + 圆角 4、全不透明分隔线、正文/用户名全对比度 |

### 2. 护眼模式

外观设置里多了「护眼模式」，四档（关闭/弱/中/强），用颜色矩阵整体降蓝偏暖，
**包含视频画面**（与浏览器油猴脚本默认排除 video 的做法不同，这里按"护眼"本意不排除）。
即时生效，无需重启。

### 3. App 亮度

外观设置里多了「App 亮度」，20%–100% 滑块 + 一排预设档位。
只压暗本应用画面（含视频），**不改系统亮度**，拖到 100% 即跟随系统。

### 4. 悬浮球工作台

屏幕边缘一颗悬浮球，点开是三件事：

- **一键静音** —— 只静音本 App 的播放器（不动系统媒体音量）
- **AI 视频总结** —— 见下一节
- **历史记录** —— 最近 30 条总结，支持按标题 / 摘要 / 来源搜索，可单条回看、可清空

细节：闲置 4 秒后半沉入边缘并半透明，点击/拖动/展开时恢复完整显示；
位置会记住，重启后仍在原处。

### 5. AI 视频总结（可接自己的模型）

- 支持任意 **OpenAI 兼容**接口：填 `api_url` / `api_key` / `model` 三个字段即可
- 总结提示词可在设置里改，并有「恢复默认」
- 结果进历史记录（本地 Hive，最多 30 条）
- 若上游 B 站不提供 AI 总结，自动降级走自己的模型（优先拉取视频字幕轨作为素材，无字幕再回退标题与简介）

> ⚠️ `api_key` 与上游原版的其他设置一样，明文存在 App 私有目录的 Hive 里。

- 默认提示词按「一句话导语 + 3~6 条要点 + 适合谁看」输出，要求只用素材里出现过的事实、不推测，素材只有标题与简介时会显式标注
- 设置备份/恢复（WebDAV）按「备份为准、备份里没有的键保留本机现值」合并——旧备份或旧版本留下的文件不会把新版本才有的 AI 配置、悬浮球、护眼、亮度等设置清空

### 6. 离线缓存支持 WebDAV 远程缓存

原版「离线缓存」页只认本地目录。本改版额外扫描 WebDAV 上的缓存目录，
把远程条目并进同一个列表，可以直接**浏览、播放**（本地起一个 127.0.0.1 的 HTTP 代理
把 WebDAV 文件按 Range 透传给播放器，所以能拖进度条），不必先整包下载。
配置复用原版已有的 WebDAV 缓存设置项，无需重复填写；支持局域网 HTTP 与 HTTPS WebDAV。
保存配置会立即连接并扫描，离线缓存页也提供刷新按钮；连接或目录错误会直接显示，
不再静默表现为「没有远程缓存」。
下载缓存目录弹窗可单选一个远程源或显示全部目录，选中背景、图标和文字带过渡动画，
扫描范围与当前选中项保持一致。添加远程目录时可直接浏览 WebDAV，浏览器只列出文件夹，
普通文件不会进入列表；也可以继续手动填写路径。

---

## 构建

> 本改版与官方包**签名不同**，安装时不能覆盖官方版本，需要先卸载（或自行换签名）。

环境：Flutter **3.47.9**、Android SDK compileSdk/targetSdk **37**、JDK 17。

```bash
# 1) 给 Flutter SDK 打上游要求的补丁（仓库自带，见 lib/scripts/）
#    2.2.1 需要额外确认 bottom_sheet_ios_flutter.patch 已应用，
#    否则 material_ui 会报 `No named parameter with the name 'popGestureEnabled'`
cd $FLUTTER_ROOT && git apply <repo>/lib/scripts/media_query.patch
cd $FLUTTER_ROOT && git apply <repo>/lib/scripts/bottom_sheet_ios_flutter.patch

# 2) 给 material_ui 1.11.1 打 9 个补丁（脚本 scripts/apply-material-patches.sh）
#    路径以 pub 实际解析到的目录为准：
#    .dart_tool/package_config.json 里 material_ui 的 rootUri
#    注意 pubspec.yaml 里 material_ui 已钉死 1.11.1（上游是 ^1.0.0）

# 3) 构建
flutter pub get
flutter build apk --release --target-platform android-arm64
```

已知坑：

- 上游 `pubspec.lock` 里 media_kit / flutter_inappwebview 钉的 git commit 在远端已不可达
  （上游 force-push 过），直接 `flutter pub get` 会失败。**删掉 `pubspec.lock` 让它重新解析**即可，
  代价是 media_kit 会解析到较新的版本。
- 用国内镜像时（`PUB_HOSTED_URL=https://pub.flutter-io.cn`），补丁要打在
  `~/.pub-cache/hosted/pub.flutter-io.cn/material_ui-1.11.1`，不是 `pub.dev` 那份。
- `third_party/` 里内联了四个上游 fork 的 git 依赖（`canvas_danmaku`、`extended_nested_scroll_view`、
  `flutter_cached_network_image_ce`、`octo_image`）：连 `develop`/`main` 分支头都会改接口（删 `DanmakuScreen.size`、
  `OnDrag`、`CachedImage.memCacheWidth` 等），或者提交被 force-push 掉。改回 git 依赖会导致编译失败；
  `flutter_cached_network_image_ce` 还要在 `dependency_overrides` 里再写一遍（`audio_service` 也依赖它）。

---

## 装

Release 里挂了两个 APK：

| 文件 | 包名 | 说明 |
|---|---|---|
| `PiliPlus-custom-*.apk` | `com.example.piliplus` | 主改版，与官方包签名不同，需卸载后安装 |
| `PiliPlus-custom-*-ALT.apk` | `com.example.piliplus.alt` | 换包名 + 换签名的变体，可与官方版/主改版共存 |

---

## 许可证

上游为 **GPL-3.0**，本改版同样以 GPL-3.0 发布，完整源码即本仓库。
