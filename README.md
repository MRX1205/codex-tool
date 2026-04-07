<div align="center">
  <img src="images/logo.png" alt="codex-tool logo" width="128" />

  # codex-tool

  原生 macOS 菜单栏工具，用来管理 Codex 多账号档案、快速切换本地登录状态，并查看额度与诊断信息。

  [![macOS 14.0+](https://img.shields.io/badge/macOS-14.0+-0A84FF.svg)](https://apple.com/macos)
  [![Swift 5.10](https://img.shields.io/badge/Swift-5.10-FA7343.svg)](https://swift.org)
  [![Xcode 15+](https://img.shields.io/badge/Xcode-15%2B-147EFB.svg)](https://developer.apple.com/xcode/)
  [![License: MIT](https://img.shields.io/badge/License-MIT-34C759.svg)](LICENSE)
</div>

## 项目介绍

`codex-tool` 的应用名称是 `Codex Account Switcher`。它是一个基于 SwiftUI 构建的原生 macOS 菜单栏应用，面向需要在多个 Codex 账号、工作区或身份状态之间频繁切换的用户。

它的核心思路不是“代替登录”，而是把你已经在本机完成授权的本地状态做成可管理的档案，然后通过安全的快照恢复、额度检测和日志脱敏能力，把重复登录、反复确认当前账号、手动排查异常这些高频动作变得更轻。

## 软件界面

![codex-tool screenshot](images/codex-tool.png)

## 主要功能

- 多档案管理：支持保存多个个人账号、企业账号或自定义档案，并区分当前激活项。
- 一键切换：切换时会先校验环境、关闭 Codex、备份当前状态，再恢复目标档案，失败时支持回滚。
- 快照采集与刷新：可直接把当前本机的 Codex 登录状态保存为新档案，或刷新已有档案。
- 额度检测：调用本机 `codex` CLI 做隔离式探测，提取 5 小时和 7 天额度信息，并显示最近检测状态。
- 健康诊断：展示 Codex 安装位置、认证模式、凭据模式、日志与环境异常提示。
- 本地优先：档案数据保存在 `~/Library/Application Support/CodexAccountSwitcher/`，不会把你的账号数据写进仓库。
- 日志脱敏：内置 `Redactor`，会对 `Bearer`、`access_token`、`refresh_token`、`cookie` 等敏感字段做脱敏处理。
- 开机启动：支持在登录时自动启动，适合长期常驻菜单栏使用。

## 适用场景

- 你同时维护个人账号和团队账号，希望快速切换。
- 你想保留多个 Codex 登录档案，避免重复登录或混用状态。
- 你希望在切换账号后，顺手看到当前额度、过期风险和诊断信息。
- 你希望开源一个不会携带本地真实凭据的桌面工具仓库。

## 使用方式

### 环境要求

- macOS 14.0 及以上
- Xcode 15 及以上
- 已安装 Codex Desktop
- 若要使用额度检测，系统中需要可执行的 `codex` CLI

### 从源码运行

```bash
git clone https://github.com/MRX1205/codex-tool.git
cd codex-tool
open CodexAccountSwitcher.xcodeproj
```

然后在 Xcode 中选择 `CodexAccountSwitcher` scheme，直接运行即可。

### 首次使用建议

1. 先在 Codex 中手动登录你要保存的目标账号。
2. 打开本工具，在“档案管理”中选择“采集个人账号”或“采集企业账号”。
3. 需要切换到其他账号时，先在 Codex 里完成登录，再回到工具里采集对应档案。
4. 以后日常使用时，可直接从菜单栏弹窗里完成切换、检测额度、打开档案目录和查看日志。

## 打包与分发

仓库内提供了一个本地打包脚本：

```bash
./Scripts/package_app.sh
```

执行后会在 `dist/` 目录下生成：

- `CodexAccountSwitcher.app`
- `CodexAccountSwitcher-macOS.zip`

如果你更习惯在 Xcode 中操作，也可以：

1. 打开 `CodexAccountSwitcher.xcodeproj`
2. 选择 `Any Mac` 目标设备
3. 将 Build Configuration 切到 `Release`
4. 执行 `Product > Build`
5. 在 DerivedData 的 `Build/Products/Release/` 中找到 `CodexAccountSwitcher.app`

## 项目结构

```text
CodexAccountSwitcher/
├── App/          # 应用入口与 ViewModel
├── Models/       # 档案、额度、事务等数据模型
├── Services/     # 环境检测、切换、额度探针、日志等核心服务
├── Stores/       # 文件与 Keychain 凭据存储
├── Utilities/    # 文件系统路径、时间格式化、错误定义等
├── Views/        # 菜单栏与主窗口界面
└── Resources/    # 资源文件与 AppIcon
```

## 隐私与安全

- 仓库不包含你的 `~/.codex`、`~/Library/Application Support/CodexAccountSwitcher` 或 Keychain 内容。
- 当前项目已忽略 `.build`、Xcode 用户数据、打包产物和本地计划文件，避免把本机痕迹一起提交。
- 额度检测在临时目录中执行，使用隔离的 `CODEX_HOME`，完成后自动清理。
- 日志输出经过脱敏处理，默认不会明文记录 token、cookie 等敏感值。

## 测试

```bash
swift test
```

如在受限环境中执行测试或构建，可把缓存目录定向到仓库内，再运行命令。

## 开源协议

本项目基于 [MIT License](LICENSE) 开源。
