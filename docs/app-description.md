# TailMesh 应用描述文案

## 应用名称
TailMesh

## 一句话简介
纯血鸿蒙版的 Tailscale 客户端 — 让 HarmonyOS NEXT 设备接入 Tailscale 生态

## 应用描述（详细）

TailMesh 是一款 HarmonyOS NEXT（纯血鸿蒙）原生的 Tailscale 协议兼容客户端。

HarmonyOS NEXT 不支持传统 Android 应用，而 Tailscale 官方尚未提供鸿蒙原生客户端。TailMesh 让使用 Tailscale 构建跨平台、跨网络互联方案的用户，在 HarmonyOS NEXT 设备上也能使用 Tailscale 协议。

TailMesh 是纯血鸿蒙接入 Tailscale 生态体系的入口，让您的 HarmonyOS NEXT 设备与 Linux、macOS、Windows、iOS、Android 等平台上的 Tailscale 节点一样，拥有完整的 tailnet 互联能力。

### 这意味着什么？
- 您的鸿蒙手机可以通过 tailnet IP（100.x.x.x）直接访问远程服务器、NAS、树莓派、办公电脑
- 跨网络、跨平台的安全互联不再需要逐个应用配置代理——一次连接，全局生效
- 基于 WireGuard 协议端到端加密，流量不经过任何第三方明文中转

### 主要功能
- **全局 VPN 隧道**：通过 HarmonyOS 系统 VPN 扩展 API 创建全局隧道，所有应用均可通过 tailnet IP 访问您的设备
- **Tailscale 协议完整兼容**：与官方 Tailscale 控制面（login.tailscale.com）对接，使用您现有的 Tailscale 账号和 tailnet
- **设备列表**：查看 tailnet 中所有在线设备及其 IP 地址
- **延迟测试**：实时测量 VPN 隧道延迟，掌握连接质量
- **诊断日志**：内置 Rust 引擎日志查看，方便排查问题

### 使用前提
**使用本应用前，您必须具备以下条件：**
1. **Tailscale 账号**：在 Tailscale 官网（https://tailscale.com）注册账号（免费）
2. **已有的 tailnet 虚拟网络**：您已经在其他设备（电脑、服务器等）上安装并登录了 Tailscale，拥有一个正常运行的 tailnet
3. **设备激活码（Auth Key）**：从 Tailscale 管理后台生成的设备接入密钥

> **如果您还没有 Tailscale 账号**：请先到 https://tailscale.com 注册，并在至少一台设备上安装 Tailscale 客户端创建 tailnet。本应用是接入已有 tailnet 的客户端，不负责创建新的 Tailscale 账号或 tailnet。

### 详细使用步骤

**第一步：生成设备激活码**
1. 在电脑浏览器中打开 Tailscale 管理后台：https://login.tailscale.com/admin/machines
2. 点击页面右上角的 "Generate auth key" 按钮
3. 选择 "Reusable"（可重复使用）或一次性使用
4. 点击 "Generate key"，复制生成的激活码（以 tskey- 开头的一长串字符）

**第二步：在 TailMesh 中连接**
1. 打开 TailMesh 应用
2. 在"服务器地址"栏输入 Tailscale 控制服务器地址（通常保持默认 login.tailscale.com 即可）
3. 在"激活码"栏粘贴您在第一步生成的激活码
4. 点击"连接"按钮
5. 等待连接建立（通常 5~15 秒），界面显示"已连接"即表示成功

**第三步：验证连接**
1. 连接成功后，在应用内"设备列表"页面可以看到您 tailnet 中的所有在线设备
2. 在其他设备上打开 Tailscale 管理后台，可以看到您的鸿蒙手机已出现在设备列表中
3. 现在您可以在鸿蒙手机上通过 tailnet IP（100.x.x.x）访问其他设备，其他设备也可以通过 tailnet IP 访问您的鸿蒙手机

### 技术特点
- **HarmonyOS NEXT 原生开发**：ArkTS + Rust 混合架构，非 Android 套壳，纯血鸿蒙原生体验
- **基于 tailscale-rs**：使用 Tailscale 官方 Rust 实现编译，协议兼容性有保障
- **系统级 VPN 扩展**：通过 HarmonyOS VPN ExtensionAbility 实现，不依赖 root 权限
- **开源组件**：tailscale-rs（BSD-3-Clause 协议）

### 商标与版权声明
- **"Tailscale" 是 Tailscale Inc. 的注册商标**，本应用不隶属于 Tailscale Inc.，也未获得 Tailscale Inc. 的官方认可或赞助。
- TailMesh 是一款独立开发的第三方客户端，基于 Tailscale Inc. 开源的 tailscale-rs 项目（BSD-3-Clause 协议）编译构建。
- TailMesh 与 Tailscale 官方客户端（Tailscale on iOS/Android/macOS/Windows/Linux）无关联，由独立开发者维护。
- "WireGuard" 是 Jason A. Donenfeld 的注册商标。

### 适用人群
- 使用 Tailscale 构建跨平台互联网络的用户和开发者
- 需要从鸿蒙设备远程访问服务器、NAS、办公内网的开发者
- 在 HarmonyOS NEXT 设备上需要安全 VPN 隧道的技术用户

### 注意事项
- 需要有效的 Tailscale 账号和激活码（在 Tailscale 官网免费注册）
- 当前版本使用 Tailscale 官方 DERP 中继服务器，网络延迟取决于您到最近 DERP 节点的距离
- 支持 HarmonyOS NEXT 6.1.1(API 24) 及以上版本

## 应用分类
工具 > 网络工具

## 关键词
Tailscale, VPN, 纯血鸿蒙, WireGuard, tailnet, 远程访问, 跨平台互联, 网络安全
