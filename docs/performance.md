# TailMesh 性能说明与优化计划

## 当前性能状况

- **VPN 连接延迟**：avg 800~1000ms（min ~400ms, max ~1500ms）
- **成功率**：约 60~80%（WireGuard 冷启动前几次可能失败，之后稳定）
- **对比基准**：开发机直连服务器 32ms，公网 ping 8.8.8.8 = 72ms

## 性能瓶颈原因

TailMesh 使用 [tailscale-rs](https://github.com/tailscale/tailscale-rs)（Tailscale 协议的 Rust 开源实现）作为 VPN 引擎。

**tailscale-rs 目前不支持 NAT 打洞直连**，所有流量通过 DERP 中继服务器转发。官方 DERP 节点位于海外（新加坡 sin、东京 tok、香港 hkg 等），手机到海外节点的往返延迟加上海外节点到服务器的延迟，导致总延迟在 800ms 量级。

这是 tailscale-rs 上游的已知限制（非 bug），官方文档明确标注：
> "We currently rely on DERP relays for all communication. Direct connections via NAT holepunching will be a seamless upgrade in the future."

## 后续优化计划

### 计划 1：自建国内 DERP 中继服务器

在具有公网 IPv4 的国内云服务器上部署 DERP 中继节点，将其注入客户端 DERP map。客户端延迟测量会自动选择延迟最低的国内节点作为 home DERP，预期延迟降至 50~150ms。

**前提条件**：
- 一台具有公网 IPv4 的云服务器（需开放 TCP 443/8443 + UDP 3478 端口）
- 服务器部署 `derper`（Tailscale 官方 DERP 服务端）
- 客户端注入自定义 DERP region（代码框架已就绪，`CUSTOM_REGION_ENABLED` 开关控制）

### 计划 2：等待 tailscale-rs 上游实现 NAT 打洞

tailscale-rs 的 disco 协议和 STUN 地址发现框架已存在但未完成接入。一旦上游完成打洞直连，延迟将降至手机到服务器的物理 RTT（约 30~50ms），无需自建 DERP。

**当前状态**：disco 协议标注为 "incomplete implementation"，STUN 发现的公网地址处理被注释（上游 TODO），无明确时间表。

### 计划 3：自建 headscale 控制面（国内化）

当前控制面使用 Tailscale 官方 SaaS（login.tailscale.com，位于海外）。迁移到自建 headscale（开源 Tailscale 控制面）可：
- 消除控制面延迟（首次激活、密钥轮换更快）
- 取消设备数量限制
- 自定义 DERP map 配置
- 可与自建 DERP 同机部署

## 技术细节

### 为什么不能直接 ping 测试 VPN？

HarmonyOS VPN 路由按 UID 绑定，`hdc shell ping`（shell 用户）不走 VPN 路由。只有 App 自身 UID 的流量走 VPN。延迟测试需通过 App 内"延迟测试"功能。

### 为什么 WireGuard 冷启动慢？

WireGuard 隧道空闲后首次访问需要重新握手，前 4~5 次连接可能失败（约 10 秒），之后稳定。