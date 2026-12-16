# Ichino 2.0.0

Ichino 是一个面向 Windows、macOS、Linux、Android、iOS 的 Flutter 工具，把账号数据管理、
固定等待、票据守卫与本地资源处理做成界面的一部分。

- 版本号：**2.0.0+20000**
- 设计语言：**Material 3 Expressive**（黑 / 白 / 蓝三色配色，超圆角卡片、胶囊按钮、可并置的深浅色主题）
- 目标平台：Windows 10+、macOS、Linux、Android、iOS（Flutter）

## 功能一览

| 功能 | 说明 |
| --- | --- |
| 自定义窗口边框 | Windows / macOS / Linux 使用 `window_manager` 隐藏系统标题栏，右上角悬浮 Inline 胶囊控制最小化 / 最大化 / 关闭；顶部整条可拖动、双击最大化 |
| 侧栏账号 | 登录后在左侧栏显示头像、用户名与在线状态，用户名全角 ASCII 自动转半角 |
| 连接配置 | 在设置中维护服务器与连接参数，修改后自动保存，无需手动点击保存 |
| 登录 / 退出 | 点击「登录」粘贴二维码解析内容，可选择普通模式或 Preview 只读模式；登录成功后需等待 60 秒，退出前等待 2 秒 |
| 地区信息 | 在设置中按需获取地区与店铺信息，不会随登录自动发送 |
| 账号快照 | 冷却结束后自动同步账号数据，包括乐曲、道具、收藏品、旅行伙伴与成绩 |
| 普通票据 | 支持 2倍 / 3倍 / 5倍票，每次发放 1 张 |
| 收藏品 | 支持称号、头像、姓名框、背景，可筛选并自定义数量 |
| 旅行伙伴 | 内置 27 位伙伴，支持搜索、筛选与自定义 ID |
| Rating | 支持修改玩家 Rating 与预览 Rating |
| 舞里程 | 支持自定义数值并校验范围 |
| 歌曲解锁 | 支持本体 / 隐藏曲、Master、Re:Master，可搜索、条件筛选、多选与自定义 ID；歌曲别名会缓存到本地 |
| 清除成绩 | 可清除指定歌曲与难度的成绩记录 |
| 票据守卫 | 写入前检查未用完的普通票据；存在残留时拦截并提示，可销毁票据后继续 |
| Preview 模式 | 只展示玩家概要，不执行登录写入、不进入冷却；可在总览页继续登录或退出预览 |
| OPT 工坊 | 支持从直链下载 .opt 并自动解包，也支持选择本地 .opt 文件 |
| 关于 | 声明本项目完全免费且开源、遵守 GPL-3.0 许可，并致谢落雪查分器 |
| 活动日志 | 记录操作与错误，可复制、清空和查看 |

## 快速开始

1. 打开「设置」，填写服务器与连接参数；修改会自动保存。
2. 需要时在「设置 → PowerOn 地区信息」点击「获取 PowerOn」；该操作仅在手动触发时执行。
3. 回到「总览」点击「登录」，在弹窗中粘贴二维码解析内容：
   - 不勾选 Preview 模式：完成登录并进入 60 秒冷却，冷却结束后自动同步账号数据。
   - 勾选 Preview 模式：只查看玩家概要，可从总览页继续登录游戏服务器或退出预览。
4. 若账号有未用完的普通票据，按页面提示销毁后再继续写入。
5. 前往收藏品、票据、旅行伙伴、歌曲解锁、Rating & 成绩等功能页使用。退出时点击「退出」，
   应用会等待 2 秒后结束会话。

## 开源许可与资源致谢

- 本项目**完全免费且开源**，遵守 **GPL 3 许可**（GNU General Public License v3.0）。
  完整许可证文本见项目根目录的 `LICENSE`（同时提供 `LICENCE` 副本）。
- 本项目使用了来自**落雪查分器**的资源，包括玩家头像与歌曲别名数据。
  感谢落雪查分器的支持；相关资源权利归其作者及落雪查分器所有。
- 界面基于 Flutter 构建，部分实现思路参考了相关开源项目；具体以各项目许可为准。

## 配置兼容

- 设置页支持配置导入与导出，也支持从 1.0 版本配置自动迁移。
- 首次启动默认不预填任何连接信息。

## 目录结构

```
lib/                          应用源码（页面、状态、服务、模型、主题）
assets/                       离线数据与字体
tool/                         资源生成脚本
test/                         自动化测试
.github/workflows/            GitHub Actions 构建与发布
```

## 构建

```powershell
flutter pub get
flutter test
flutter build windows --release
flutter build macos --release    # 需 macOS / Xcode
flutter build linux --release    # 需 Linux GTK 工具链
flutter build apk --release      # 需 Android SDK
flutter build ios --release --no-codesign   # 需 macOS / Xcode
```

Windows 输出：`build\windows\x64\runner\Release\ichino.exe`
（已打包好的分发压缩包：`dist\Ichino-2.0.0-windows-x64.zip`；纯源码包：`dist\Ichino-2.0.0-source.zip`）

### GitHub Actions

工作流定义在 [.github/workflows/build.yml](.github/workflows/build.yml)：

- push 到 `main` / `master`、Pull Request 或手动 `workflow_dispatch`：运行 `flutter analyze`、`flutter test`，并构建五个平台的 Release 产物上传为 Artifact。
- 推送 `v*` 标签：全部构建通过后，自动创建 GitHub Release 并附带以下文件：
  - `ichino-android.apk`
  - `ichino-windows-x64.zip`
  - `ichino-linux-x64.tar.gz`
  - `ichino-macos.zip`
  - `ichino-ios-unsigned.ipa`
- Android / Windows / Linux 为未配置正式签名的 Release 构建；iOS 产物未签名，macOS 产物未做 Developer ID 签名与公证。正式分发时请在对应平台接入签名 Secrets。
