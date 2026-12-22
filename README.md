> **这是个人改版（custom build），基线 2.2.1。**
> 新增：界面贴近 B 站原生配色与卡片、护眼模式、App 亮度、悬浮球工作台（应用内静音 / AI 视频总结 / 历史搜索）、
> AI 总结可接任意 OpenAI 兼容接口、离线缓存支持 WebDAV 远程播放。
> 改了什么 / 怎么编 / 怎么装 → **[CUSTOM.md](CUSTOM.md)**；成品 APK → **[Releases](../../releases)**。
> 原版请前往上游 [bggRGjQaUbCoE/PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus)。

<!-- FEATURES:START -->

## 改版特性

| 功能 | 说明 |
|---|---|
| **界面向 B 站原生靠拢** | 页面底色与卡片分色、卡片结构重排、封面比例对齐 |
| **护眼模式** | 四档降蓝偏暖，含视频画面，即时生效 |
| **App 亮度** | 只压暗本应用画面，不动系统亮度 |
| **悬浮球工作台** | 应用内静音 / AI 视频总结 / 历史搜索，闲置半沉 |
| **AI 视频总结可接自己的模型** | 任意 OpenAI 兼容接口 + 自定义提示词 + 本地历史 |
| **离线缓存支持 WebDAV 远程播放** | 远程缓存并进同一个列表，可直接播、可拖进度 |
| **播放器字幕开关与按视频记忆** | 控制栏右下角常驻字幕按钮，每个视频记住上次选的轨道（含 AI 字幕） |
| **下载图片自动带上 UP 主名称** | 保存动态/专栏/评论图片、视频封面、直播封面与实况视频时自动拼接作者昵称前缀 |

### 界面向 B 站原生靠拢

页面底色与卡片分色、卡片结构重排、封面比例对齐

<table><tr><td align="center"><img src="docs/screenshots/theme-home.jpg" width="300"><br><sub>主页：底部导航与卡片底色</sub></td><td align="center"><img src="docs/screenshots/card-compare.jpg" width="300"><br><sub>卡片结构：右为原生 B 站，左为本改版</sub></td></tr></table>

- 页面底 `#F4F4F6` + 纯白卡片（深色 `#121212` / `#1E1F22`），卡片不再和背景糊成一片
- 视频卡片重构：封面**左下角**播放数/弹幕数白字、**右下角**时长，底部 36dp 渐变遮罩
- 封面比例 16:10 → **1.4**，圆角 8，卡片零外边距
- 标题固定预留两行（15sp / 行高 1.32），UP 行带 `UP` 描边标签
- 评论区楼中楼改用色块 + 圆角 4，正文与用户名提到全对比度，分隔线改成不透明

### 护眼模式

四档降蓝偏暖，含视频画面，即时生效

<p align="center"><img src="docs/screenshots/eyecare.jpg" width="320"></p>
<p align="center"><sub>护眼模式 · 中</sub></p>

- 颜色矩阵整体降蓝偏暖，四档（关闭 / 弱 / 中 / 强）
- **包含视频画面**——与浏览器油猴脚本默认排除 `<video>` 的做法不同，这里按「护眼」本意不排除
- 改完立刻生效，不用重启

### App 亮度

只压暗本应用画面，不动系统亮度

<table><tr><td align="center"><img src="docs/screenshots/brightness-100.jpg" width="300"><br><sub>100%（跟随系统）</sub></td><td align="center"><img src="docs/screenshots/brightness-40.jpg" width="300"><br><sub>40%</sub></td></tr></table>

- 20%–100% 滑块，外加一排预设档位（20/30/…/100）
- 只压暗本应用画面（含视频），**不改系统亮度**，拖到 100% 即跟随系统
- 和播放器自带的亮度调节互不干扰（走颜色矩阵，不碰系统背光）

### 悬浮球工作台

应用内静音 / AI 视频总结 / 历史搜索，闲置半沉

- **一键静音** —— 只静音本 App 播放器，不动系统媒体音量
- **AI 视频总结** —— 就近把当前视频丢给模型，结果直接出卡片
- **历史记录** —— 最近 30 条，可按标题/摘要/来源搜索，可单条回看、可清空
- 闲置 4 秒后**半沉入屏幕边缘**并半透明；点一下 / 拖动 / 展开立刻恢复完整
- 位置会记住，重启后还在原处

### AI 视频总结可接自己的模型

任意 OpenAI 兼容接口 + 自定义提示词 + 本地历史

- 填 `api_url` / `api_key` / `model` 三个字段即可对接任意 **OpenAI 兼容**接口
- 总结提示词可改，也能一键「恢复默认」
- 结果进历史记录（本地 Hive，最多 30 条）
- B 站自身不提供 AI 总结（无字幕轨等）时自动降级走你的模型

### 离线缓存支持 WebDAV 远程播放

远程缓存并进同一个列表，可直接播、可拖进度

- 原版只认本地目录；现在会把 WebDAV 上的缓存条目并进「离线缓存」同一个列表
- **直接播放**：本地起 127.0.0.1 的 HTTP 代理，按 Range 透传给播放器，所以能拖进度条，不必先整包下载
- 配置复用原版已有的 WebDAV 设置项，不用重复填写

### 播放器字幕开关与按视频记忆

控制栏右下角常驻字幕按钮，每个视频记住上次选的轨道（含 AI 字幕）

- 播放控制栏右侧常驻字幕按钮，图标区分开/关；本视频没有可用字幕时置灰并给出提示
- 弹出的轨道列表标出当前选择，AI 字幕带「（AI）」后缀
- 按视频记忆（分 P 用 cid 区分）：记忆存的是「语言 + 是否 AI」而不是下标，列表顺序变化或本次没下发 AI 字幕时自动回退到同语言轨道
- 记忆失效时回落到全局「字幕偏好」设置，原有默认逻辑不变
- 只有用户手动选过才写入记忆，自动选轨与初始化流程不会覆盖

### 下载图片自动带上 UP 主名称

保存动态/专栏/评论图片、视频封面、直播封面与实况视频时自动拼接作者昵称前缀

- 下载原图或实况视频时自动在文件名前拼接 `<UP主昵称>_`，过滤非法文件名字符并限制前缀长度
- 覆盖动态、专栏（Opus/HTML）、评论区、转发列表、视频封面（详情页与卡片长按）、直播卡片、UP 主空间头像与头图
- 在「设置 → 额外设置」提供「下载图片命名包含 UP 主名称」开关（默认开启），可随时切回原文件名

*（本段由 `scripts/gen_readme.py` 生成，最近更新基于上游 `2.2.1`。）*

<!-- FEATURES:END -->


<div align="center">
    <img width="200" height="200" src="assets/images/logo/logo.png">
</div>



<div align="center">
    <h1>PiliPlus</h1>
<div align="center">

中文 | [English](README.en.md)

![GitHub repo size](https://img.shields.io/github/repo-size/bggRGjQaUbCoE/PiliPlus) 
![GitHub Repo stars](https://img.shields.io/github/stars/bggRGjQaUbCoE/PiliPlus) 
![GitHub all releases](https://img.shields.io/github/downloads/bggRGjQaUbCoE/PiliPlus/total) 
</div>
    <p>使用Flutter开发的BiliBili第三方客户端</p>
    
<img src="assets/screenshots/510shots_so.png" width="32%" alt="home" />
<img src="assets/screenshots/174shots_so.png" width="32%" alt="home" />
<img src="assets/screenshots/850shots_so.png" width="32%" alt="home" />
<br/>
<img src="assets/screenshots/main_screen.png" width="96%" alt="home" />
<br/>
</div>


<br/>

## 适配平台

- [x] Android
- [x] iOS
- [x] Pad
- [x] Windows
- [x] Linux

[![Packaging status](https://repology.org/badge/vertical-allrepos/piliplus.svg)](https://repology.org/project/piliplus/versions)

## refactor

- [ ] gRPC [wip]
- [x] 用户界面
- [x] 其他

## feat

- [x] 编辑动态
- [x] DLNA 投屏
- [x] 离线缓存/播放
- [x] 移动端支持点击弹幕悬停，点赞、复制、举报 by [@My-Responsitories](https://github.com/My-Responsitories)
- [x] 播放音频
- [x] 跳过番剧片头/片尾
- [x] 安卓端 `loudnorm` 适配 by [@My-Responsitories](https://github.com/My-Responsitories)
- [x] Win/Mac 支持极验、短信登录 by [@My-Responsitories](https://github.com/My-Responsitories)
- [x] 视频截取动图 by [@My-Responsitories](https://github.com/My-Responsitories)
- [x] AI 原声翻译
- [x] SuperChat
- [x] 播放课堂视频
- [x] 发起投票
- [x] 发布动态/评论支持`富文本编辑`/`表情显示`/`@用户`
- [x] 修改消息设置
- [x] 修改聊天设置
- [x] 展示折叠消息
- [x] 查看用户图文
- [x] 动态话题
- [x] 直播分区
- [x] 分享`视频`/`番剧`/`动态`/`专栏`/`直播`至消息
- [x] 创建/修改/删除关注分组
- [x] 移除粉丝
- [x] 直播弹幕发送表情
- [x] 收藏夹排序
- [x] 稍后再看 ~~`未看`~~ / `未看完` / ~~`已看完`~~ 分类
- [x] WebDAV 备份/恢复设置
- [x] 保存评论/动态
- [x] 高级弹幕 by [@My-Responsitories](https://github.com/My-Responsitories)
- [x] 取消/置顶评论
- [x] 记笔记
- [x] 多账号支持 by [@My-Responsitories](https://github.com/My-Responsitories)
- [x] 屏蔽带货动态/评论
- [x] 互动视频
- [x] 发评/动态反诈
- [x] 高能进度条
- [x] 滑动跳转预览视频缩略图
- [x] Live Photo
- [x] 复制/移动/排序收藏夹/稍后再看视频
- [x] 超分辨率
- [x] 合并弹幕
- [x] 会员彩色弹幕
- [x] 播放全部/继续播放/倒序播放
- [x] Cookie登录
- [x] 显示视频分段信息
- [x] 调节字幕大小
- [x] 调节全屏弹幕大小
- [x] 收藏夹/稍后再看多选删除
- [x] 搜索用户动态
- [x] 直播弹幕
- [x] 修改头像/用户名/签名/性别/生日
- [x] 创建/编辑/删除收藏夹
- [x] 评论楼中楼查看对话
- [x] 评论楼中楼定位点击查看的评论
- [x] 评论楼中楼按热度/时间排序
- [x] 评论点踩
- [x] 私信发图
- [x] 投币动画
- [x] 取消/追番，更新追番状态
- [x] 取消/订阅合集
- [x] SponsorBlock
- [x] 显示视频完整合集
- [x] 三连动画
- [x] 番剧三连
- [x] 带图评论
- [x] 视频TAG
- [x] 筛选搜索
- [x] 转发动态
- [x] 合集图片
- [x] 删除/置顶/撤回私信
- [x] 举报用户/评论/视频/动态
- [x] 删除/发布/置顶文本/图片动态
- [x] 其他

## opt

- [x] 专栏界面
- [x] 私信界面
- [x] 收藏面板
- [x] PIP
- [x] 视频封面
- [x] 回复界面
- [x] 系统通知
- [x] 评论显示
- [x] 亮度调节
- [x] 视频播放
- [x] 视频staff
- [x] 防止bottomsheet遮挡全屏视频
- [x] 其他

## fix

- [x] 番剧分集点赞/投币/收藏
- [x] bugs

<br/>

## 功能

- [x] 推荐视频列表(app端)
- [x] 最热视频列表
- [x] 热门直播
- [x] 番剧列表
- [x] 屏蔽黑名单内用户视频
- [x] 无痕模式（播放视为未登录）
- [x] 游客模式（推荐视为未登录）

- [x] 用户相关
  - [x] 粉丝、关注用户、拉黑用户查看
  - [x] 用户主页查看
  - [x] 关注/取关用户
  - [x] 离线缓存
  - [x] 稍后再看
  - [x] 观看记录
  - [x] 我的收藏
  - [x] 站内私信
  
- [x] 动态相关
  - [x] 全部、投稿、番剧分类查看
  - [x] 动态评论查看
  - [x] 动态评论回复功能

- [x] 视频播放相关
  - [x] 双击快进/快退
  - [x] 双击播放/暂停
  - [x] 垂直方向调节亮度/音量
  - [x] 垂直方向上滑全屏、下滑退出全屏
  - [x] 水平方向手势快进/快退
  - [x] 全屏方向设置
  - [x] 倍速选择/长按2倍速
  - [x] 硬件加速（视机型而定）
  - [x] 画质选择（高清画质未解锁）
  - [x] 音质选择（视视频而定）
  - [x] 解码格式选择（视视频而定）
  - [x] 弹幕
  - [x] 字幕
  - [x] 记忆播放
  - [x] 视频比例：高度/宽度适应、填充、包含等
     
- [x] 搜索相关
  - [x] 热搜
  - [x] 搜索历史
  - [x] 默认搜索词
  - [x] 投稿、番剧、直播间、用户搜索
  - [x] 视频搜索排序、按时长筛选
    
- [x] 视频详情页相关
  - [x] 视频选集(分p)切换
  - [x] 点赞、投币、收藏/取消收藏
  - [x] 相关视频查看
  - [x] 评论用户身份标识
  - [x] 评论(排序)查看、二楼评论查看
  - [x] 主楼、二楼评论回复功能
  - [x] 评论点赞
  - [x] 评论笔记图片查看、保存

- [x] 设置相关
  - [x] 画质、音质、解码方式预设      
  - [x] 图片质量设定
  - [x] 主题模式：亮色/暗色/跟随系统
  - [x] 震动反馈(可选)
  - [x] 高帧率
  - [x] 自动全屏
  - [x] 横屏适配
- [ ] 等等

<br/>

## 下载

可以从 [Releases](https://github.com/bggRGjQaUbCoE/PiliPlus/releases) 下载，或克隆仓库拉取代码后在本地编译。

<br/>

## 声明

此项目（PiliPlus）是个人为了兴趣而开发，仅用于学习和测试，请于下载后24小时内删除。
所用API皆从官方网站收集，不提供任何破解内容。
在此致敬原作者：[guozhigq/pilipala](https://github.com/guozhigq/pilipala)
在此致敬上游作者：[orz12/PiliPalaX](https://github.com/orz12/PiliPalaX)
本仓库做了更激进的修改，感谢原作者的开源精神。

感谢使用


<br/>

## 致谢

- [bilibili-API-collect](https://github.com/SocialSisterYi/bilibili-API-collect)
- [flutter_meedu_videoplayer](https://github.com/zezo357/flutter_meedu_videoplayer)
- [media-kit](https://github.com/media-kit/media-kit)
- [dio](https://pub.dev/packages/dio)
- 等等

<br/>
<br/>
<br/>

## Star History

<a href="https://star-history.dera.page/#bggRGjQaUbCoE/PiliPlus&Date">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://star-history.dera.page/svg?repos=bggRGjQaUbCoE/PiliPlus&type=Date&theme=dark" />
   <source media="(prefers-color-scheme: light)" srcset="https://star-history.dera.page/svg?repos=bggRGjQaUbCoE/PiliPlus&type=Date" />
   <img alt="Star History Chart" src="https://star-history.dera.page/svg?repos=bggRGjQaUbCoE/PiliPlus&type=Date" />
 </picture>
</a>
