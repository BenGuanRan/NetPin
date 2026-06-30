# NetPin

[English](README.md)

NetPin 是一个轻量 macOS 菜单栏网络状态工具，把当前联网国家和实时上下行速度固定显示在屏幕顶部。

![NetPin 菜单栏状态](assets/netpin-menubar.png)

![NetPin 下拉菜单](assets/netpin-menu.png)

```text
美国 · ↓8.4 ↑1.2
```

它适合经常切换 Wi-Fi、VPN、代理、热点或远程网络的人：不用打开网络面板，也能快速确认当前流量从哪个国家出口。

## 设计

NetPin 故意让菜单栏显示尽量短：

```text
国家 · ↓下载 ↑上传
```

完整 IP 和城市不放在菜单栏里，因为长状态项很容易被 macOS 其他图标挤掉，尤其是在刘海屏 MacBook 或菜单栏空间紧张时。

点击菜单栏条目后可以查看：

- 公网 IP
- 国家、地区和城市
- 运营商或组织
- 当前网络接口
- 更新时间
- 实时下载和上传速度
- 所在地语言切换

## 所在地语言

NetPin 默认使用英文显示 IP 所在地。

你可以在菜单里切换所在地语言：

```text
所在地语言
  English
  中文
```

切换到中文后，菜单栏里的国家会从：

```text
United States · ↓8.4 ↑1.2
```

变成：

```text
美国 · ↓8.4 ↑1.2
```

国家名不靠项目自己维护翻译表。NetPin 会优先读取 IP 服务返回的 ISO 国家码，例如 `US`、`CN`、`JP`，再使用 macOS `Locale` 显示本地化名称。城市和地区保留在详情菜单里。

## 状态

```text
美国 · ↓8.4 ↑1.2
更新中 · ↓0 ↑0
离线 · ↓0 ↑0
位置未知 · ↓8.4 ↑1.2
```

当 IP 或位置查询失败时，NetPin 会尽量继续显示本机实时网速。网速来自本机网络接口字节计数，不依赖测速服务器。

## 安装

安装最新版本：

```bash
curl -fsSL https://raw.githubusercontent.com/BenGuanRan/NetPin/main/install.sh | bash
```

默认安装到下面的位置，不使用 `sudo`：

```text
~/Applications/NetPin.app
```

卸载：

```bash
curl -fsSL https://raw.githubusercontent.com/BenGuanRan/NetPin/main/install.sh | bash -s -- --uninstall
```

## 功能

- macOS 菜单栏短状态：国家、下载速度、上传速度
- 点击查看公网 IP、所在地、运营商、网络接口和更新时间
- 一键复制 IP
- 每秒采样本机网卡流量
- 每 5 分钟刷新公网 IP 和位置
- 所在地语言可选，默认 English，可切换中文
- 多个公开 IP 服务 fallback
- 无需 API Key
- 默认不显示 Dock 图标
- 支持开机自动启动
- 支持一行命令安装，适合开源分发

## 从源码运行

要求：

- macOS 13 或更新版本
- Xcode Command Line Tools 或 Xcode
- Swift 5.9 或更新版本

本地运行：

```bash
git clone https://github.com/BenGuanRan/NetPin.git
cd NetPin
swift run NetPin
```

构建 `.app`：

```bash
./scripts/build_app.sh
open dist/NetPin.app
```

构建脚本会生成：

```text
dist/NetPin.app
dist/NetPin-macOS-<arch>.zip
```

## 发布

1. 把仓库推到 GitHub。
2. 创建版本 tag：

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

3. GitHub Actions 会自动构建 app zip 并上传到 Release。
4. 用户即可使用一行 `curl` 命令安装。

## 实现

NetPin 是原生 Swift/AppKit 菜单栏应用。

- 使用 `NSStatusBar` 常驻菜单栏
- 使用 `LSUIElement` 作为辅助应用运行，不显示 Dock 图标
- 通过公开 JSON 接口获取公网 IP 和位置，并带 fallback
- 通过 ISO 国家码和 macOS `Locale` 本地化国家名
- 通过本机网络接口字节计数计算实时网速
- 在支持的 macOS 版本上使用 `ServiceManagement` 处理开机启动

## 说明

IP 地理位置可能受 VPN、代理、运营商 NAT 和公开查询服务影响。NetPin 显示的网速是本机实时流量，不是最大宽带测速结果。

未签名的开源构建可能触发 macOS Gatekeeper 提示。如果要面向更多用户分发，建议使用 Apple Developer ID 签名并公证。
