# Release Notes

## v1.0.0 — 2026-08-29

🎉 首个开源发布版本！

### ✨ 功能

- **Tailscale 协议集成**：基于 tailscale-rs，兼容 Tailscale 控制面
- **系统级 VPN**：HarmonyOS VPN Extension，全局流量 WireGuard 加密
- **设置向导**：3 步配置（服务器地址 → 激活码 → 测试连接）
- **自动连接**：已配置设备重启后自动恢复 tailnet 连接
- **VPN 保活**：VPN 扩展进程独立运行，UI 进程退出不影响隧道
- **设备列表**：实时展示 tailnet 中其他设备的在线状态和 IP
- **网络诊断**：内置 tailnet/VPN 连通性测试 + 延迟测试
- **关于页面**：开源声明、联系方式、日志查看

### 🔧 技术细节

- **兼容 API**：HarmonyOS NEXT 5.0.0(API 12) ~ 6.1.1(API 24)
- **架构**：ArkTS UI + Rust(tailscale-rs) + VPN Extension
- **分层图标**：符合 HarmonyOS 应用图标规范（前景层 + 背景层）
- **隐私合规**：AGC 标准化隐私声明托管，应用内不自实现隐私弹窗

### 🐛 已知问题

- 使用 Tailscale 官方 DERP 中继，网络延迟取决于到最近 DERP 节点的距离
- 不支持 MagicDNS（后续版本计划）
- 不支持 Taildrop 文件传输（后续版本计划）

### 📦 安装

详见 [INSTALL.md](INSTALL.md)

### 🙏 致谢

- [tailscale-rs](https://github.com/tailscale-dev/tailscale-rs) — Tailscale Inc. 开源
- [wireguard-rs](https://github.com/WireGuard/wireguard-rs) — WireGuard 协议实现
- 华为 HarmonyOS NEXT 平台

---

## 后续计划

- [ ] 自定义 DERP 中继配置
- [ ] MagicDNS 支持
- [ ] Taildrop 文件传输
- [ ] 多语言支持（英文）
- [ ] 应用市场上架（待备案）