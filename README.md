# TailMesh

> Tailscale for HarmonyOS NEXT — 在鸿蒙设备上运行 Tailscale 协议客户端

![向导](opensource/screenshots/01_wizard.jpeg)
![已连接](opensource/screenshots/07_connected.jpeg)

## 简介

TailMesh 是一款 HarmonyOS NEXT 原生的 Tailscale 协议兼容客户端。它允许你通过自己的 Tailscale 账号在鸿蒙设备上创建系统级 VPN 连接，实现与 Tailscale 生态中其他设备（Linux、macOS、Windows、iOS、Android）的安全网络互通。

### 核心特性

- 🌐 **系统级 VPN**：基于 HarmonyOS VPN 扩展 API，全局流量经 WireGuard 加密传输
- 🔑 **Tailscale 协议兼容**：使用自己的 Tailscale 控制服务器和 Auth Key
- 📱 **HarmonyOS NEXT 原生**：ArkTS + Rust（tailscale-rs），非 WebView 套壳
- 🔒 **端到端加密**：WireGuard 协议，Curve25519 密钥交换
- 🚀 **自动重连**：VPN 扩展进程保活，应用重启后自动恢复连接
- 📋 **设备列表**：实时查看 tailnet 中其他设备的在线状态和 IP

## 安装

> TailMesh 目前通过开源发布，需要开发者模式安装。详见 [INSTALL.md](INSTALL.md)。

### 快速开始（hdc 侧载）

```bash
# 1. 开启鸿蒙设备 USB 调试（设置 → 关于 → 开发者选项）
# 2. 连接设备到电脑
# 3. 安装
hdc install TailMesh-1.0.0.hap
```

### 从源码编译

```bash
git clone https://github.com/your-username/TailMesh.git
cd TailMesh
hvigorw.bat assembleHap -p product=default -p buildMode=release
hdc install entry/build/default/outputs/default/entry-default-signed.hap
```

## 使用方法

1. **获取 Tailscale Auth Key**
   - 登录 https://login.tailscale.com/admin
   - Settings → Keys → Generate auth key
   - 勾选 Reusable（可复用）

2. **配置 TailMesh**
   - 打开 TailMesh 应用
   - 向导第 1 步：输入 Tailscale 控制服务器地址（默认 `https://controlplane.tailscale.com`）
   - 向导第 2 步：粘贴 Auth Key
   - 向导第 3 步：测试连接
   - 完成 ✅

3. **启用全局 VPN**（可选）
   - 在主界面点击"启动 VPN"
   - 其他应用的网络流量也将通过 tailnet 路由

## 技术架构

```
┌─────────────────────────────────────┐
│           ArkTS UI 层               │
│     (Index.ets / 向导 / 状态展示)    │
├─────────────────────────────────────┤
│         VPN Extension               │
│      (VpnExtAbility.ets)            │
├─────────────────────────────────────┤
│         Rust FFI 层                  │
│    (tailscale-rs + wireguard-rs)    │
├─────────────────────────────────────┤
│       HarmonyOS Native API          │
│   (VPN / Network / File / Crypto)   │
└─────────────────────────────────────┘
```

- **UI 层**：ArkTS，设置向导 + 连接状态 + 设备列表
- **VPN 扩展**：HarmonyOS VPN Extension Ability，系统级隧道
- **协议层**：tailscale-rs（BSD-3-Clause）+ wireguard-rs，Rust 编译为 libentry.so
- **签名**：应用内使用 debug 签名（开源发布），生产环境可自行配置 release 签名

## 系统要求

- HarmonyOS NEXT（API 12+，即 5.0.0+）
- 设备已开启开发者模式 + USB 调试
- 有效的 Tailscale 账号 + Auth Key

## 开源协议

本项目 UI 代码和集成层基于 **MIT** 协议开源。

依赖的开源组件：
- [tailscale-rs](https://github.com/tailscale-dev/tailscale-rs) — BSD-3-Clause
- [wireguard-rs](https://github.com/WireGuard/wireguard-rs) — MIT

## 商标声明

- "Tailscale" 是 Tailscale Inc. 的注册商标，本应用不隶属于 Tailscale Inc.
- "WireGuard" 是 Jason A. Donenfeld 的注册商标
- "HarmonyOS" 是华为技术有限公司的商标

TailMesh 是独立开发的第三方客户端，与 Tailscale 官方客户端无关联。

## 贡献

欢迎提交 Issue 和 PR！

- Bug 反馈：请附上 `hilog` 日志（应用内"关于"→ 查看日志）
- 功能建议：请先开 Issue 讨论再提交 PR
- 代码贡献：请遵循现有代码风格，确保 `hvigor assembleHap` 编译通过

## 联系方式

- 邮箱：jiaoduan@126.com
- Issue：[GitHub Issues](https://github.com/your-username/TailMesh/issues)

## Roadmap

- [x] 基础 VPN 连接
- [x] Tailscale 协议集成
- [x] 系统级 VPN 扩展
- [x] 自动重连
- [x] 设备列表展示
- [ ] 自定义 DERP 中继配置
- [ ] MagicDNS 支持
- [ ] Taildrop 文件传输
- [ ] 应用市场上架（待备案）

## 致谢

- [Tailscale Inc.](https://tailscale.com/) — 开源 tailscale-rs 项目
- [WireGuard](https://www.wireguard.com/) — WireGuard 协议
- [华为 HarmonyOS](https://www.harmonyos.com/) — 操作系统平台