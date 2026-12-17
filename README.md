# Ichino 2.0.0

Ichino 是一个面向 Windows、macOS、Linux、Android、iOS 的 Flutter 工具，用于管理账号数据、票据、收藏品与本地资源。

- 版本号：**2.0.0+20000**
- 设计语言：**Material 3 Expressive**，可在设置中切换为 **MiuiX** 界面风格，支持浅色 / 深色主题与自定义主题色
- 目标平台：Windows 10+、macOS、Linux、Android、iOS（Flutter）

## 功能一览

| 功能 | 说明 |
| --- | --- |
| 自定义窗口边框 | Windows / macOS / Linux 使用 `window_manager` 隐藏系统标题栏，右上角悬浮 Inline 胶囊控制最小化 / 最大化 / 关闭；顶部整条可拖动、双击最大化 |
| 侧栏账号 | 登录后在左侧栏显示头像、用户名与在线状态，用户名全角 ASCII 自动转半角 |
| 连接配置 | 在设置中维护服务器与连接参数，修改后自动保存，无需手动点击保存 |
| 主题 | 设置中选择 Material / MiuiX 界面风格，切换跟随系统 / 浅色 / 深色与自定义主题色；Android 支持 Monet 时可跟随系统配色 |
| 登录 / 退出 | 点击「登录」粘贴二维码解析内容，可选择普通模式或 Preview 只读模式；登录成功后立即同步账号数据，写入通道仍需等待 60 秒；退出前等待 2 秒；UpsertUserAll 发送成功后自动退出登录 |
| 地区信息 | 在设置中按需获取地区与店铺信息，不会随登录自动发送 |
| 账号快照 | 登录后立即同步乐曲、道具、收藏品、旅行伙伴、玩家头像与成绩；Get 请求不受写入冷却限制 |
| 普通票据 | 支持 2倍 / 3倍 / 5倍票，每次发放 1 张 |
| 收藏品 | 支持称号、头像、姓名框、背景，可筛选并自定义数量 |
| 旅行伙伴 | 内置 27 位伙伴，支持搜索、筛选与自定义 ID |
| Rating | 支持修改玩家 Rating 与预览 Rating |
| 舞里程 | 支持自定义数值并校验范围 |
| 歌曲解锁 | 支持本体 / 隐藏曲、Master、Re:Master，可搜索、条件筛选、多选与自定义 ID；歌曲别名会缓存到本地 |
| 清除成绩 | 可清除指定歌曲与难度的成绩记录 |
| 票据守卫 | 检测未用完的普通票据并拦截写入；可先销毁票据 |
| Preview 模式 | 只读展示玩家概要，不发送 UserLoginApi、不进入冷却；可从总览页继续登录或退出 |
| OPT 工坊 | 支持从直链下载 .opt 并自动解包，也支持选择本地 .opt 文件 |
| 关于 | 展示开源许可与落雪查分器致谢 |
| 活动日志 | 记录操作与错误，可查看、复制和清空 |

## 快速开始

1. 打开「设置」，填写服务器与连接参数；修改会自动保存。
2. 需要时在「设置 → PowerOn 地区信息」点击「获取 PowerOn」。
3. 回到「总览」点击「登录」，在弹窗中粘贴二维码解析内容：
   - 不勾选 Preview 模式：完成登录并立即同步账号数据；写入通道进入 60 秒冷却。
   - 勾选 Preview 模式：只查看玩家概要，可从总览页继续登录游戏服务器或退出预览。
4. 若账号有未用完的普通票据，按页面提示销毁后再继续写入。
5. 前往收藏品、票据、旅行伙伴、歌曲解锁、Rating & 成绩等功能页使用。`UpsertUserAll`
   发送成功后会自动退出登录；手动退出需等待 2 秒。

## 开源许可与资源致谢

- 本项目完全免费且开源，采用 GPL-3.0 许可。完整文本见项目根目录的 `LICENSE`。
- 玩家头像与歌曲别名数据来自落雪查分器。相关权利归其作者及落雪查分器所有。
- 界面基于 Flutter 构建；部分实现思路参考了相关开源项目，具体以各项目许可为准。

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
