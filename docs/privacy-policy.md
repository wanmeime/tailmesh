# TailMesh 隐私政策

更新日期：2026年8月23日

## 引言

TailMesh（以下简称"本应用"）是一款基于 Tailscale 协议的 HarmonyOS NEXT 原生 VPN 客户端。本应用允许用户通过自己的 Tailscale 账号创建系统级 VPN 连接，实现设备间的安全网络互通。

我们高度重视您的隐私。本隐私政策说明本应用收集、使用和保护您个人信息的方式。

## 信息收集与使用

### 1. 用户主动提供的信息
- **Tailscale 控制服务器地址**：您输入的 Tailscale 控制面服务器 URL，用于建立 VPN 连接。
- **激活码（Auth Key）**：您输入的 Tailscale 激活码，用于设备注册认证。

### 2. 设备生成的信息
- **设备密钥**：本应用在本地生成 WireGuard 加密密钥对（公钥和私钥），私钥仅存储在设备本地，不会上传到任何服务器。
- **设备标识**：Tailscale 协议运行时生成的节点密钥和 disco 密钥，用于设备间认证和通信。

### 3. 网络通信
- **VPN 流量**：本应用通过 HarmonyOS VPN 扩展 API 创建系统级 VPN 隧道，您的网络流量将通过 WireGuard 加密后经 Tailscale 网络传输。我们不对您的 VPN 流量内容进行任何记录或分析。
- **控制面通信**：本应用与您指定的 Tailscale 控制服务器通信以完成设备注册和状态同步。

### 4. 不收集的信息
本应用**不收集**以下信息：
- 您的姓名、电子邮件、电话号码等个人身份信息
- 您的地理位置信息
- 您的浏览历史或应用使用习惯
- 您的通讯录或文件内容

## 信息存储

- 所有密钥和配置信息仅存储在您的设备本地（HarmonyOS 应用沙箱目录）。
- 信息不会上传到任何第三方服务器。
- 卸载本应用后，所有本地数据将被自动清除。

## 信息安全

- 本应用使用 WireGuard 协议对 VPN 流量进行端到端加密。
- 设备密钥使用现代加密算法（Curve25519）生成。
- 本应用不包含任何第三方数据分析或广告 SDK。

## 权限使用

- **网络权限（ohos.permission.INTERNET）**：用于建立 VPN 连接和网络通信。
- **VPN 扩展权限**：用于创建系统级 VPN 隧道。

## 第三方服务与商标声明

- **Tailscale**：本应用基于 Tailscale 协议实现，与您自己的 Tailscale 账号和服务器通信。Tailscale 的隐私政策请参阅其官方网站（https://tailscale.com/privacy）。**"Tailscale" 是 Tailscale Inc. 的注册商标**，本应用不隶属于 Tailscale Inc.，也未获得其官方认可或赞助。
- **开源组件**：本应用使用 tailscale-rs（BSD-3-Clause 开源协议）等开源组件，由 Tailscale Inc. 开源发布。
- **WireGuard**：本应用使用 WireGuard 协议，"WireGuard" 是 Jason A. Donenfeld 的注册商标。
- TailMesh 是独立开发的第三方客户端，与 Tailscale 官方客户端无关联。

## 隐私政策更新

本隐私政策可能不时更新。更新后的政策将在本页面发布，并更新"更新日期"。

## 联系我们

如对本隐私政策有任何疑问，请通过电子邮件联系我们：jiaoduan@126.com
