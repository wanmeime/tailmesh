# TailMesh 安装指南

## 前置条件

1. **HarmonyOS NEXT 设备**（API 12+，即系统版本 5.0.0+）
2. **开启开发者模式**：
   - 设置 → 关于本机 → 连续点击"HarmonyOS 版本"7 次
   - 输入锁屏密码确认
3. **开启 USB 调试**：
   - 设置 → 系统和更新 → 开发人员选项
   - 打开"USB 调试"
4. **Tailscale 账号**：https://tailscale.com/ 注册
5. **数据线**：连接设备到电脑

---

## 安装方式

### 方式 1：hdc 命令侧载（推荐，最简单）

适合：只想用，不想编译的开发者

```bash
# 1. 下载 TailMesh-1.0.0.hap（从 GitHub Release 下载）

# 2. 确认设备已连接
hdc list targets
# 输出类似：Connect to Server: OK
#           123456789012345  Connected: yes

# 3. 安装
hdc install TailMesh-1.0.0.hap

# 4. 打开应用
# 在设备上找到 TailMesh 图标，点击打开
```

**卸载**：
```bash
hdc uninstall com.tailmesh.app
```

---

### 方式 2：DevEco Studio（推荐，方便调试）

适合：想看代码、改代码、调试的开发者

1. **安装 DevEco Studio**：
   - 下载：https://developer.huawei.com/consumer/cn/download/deveco-studio
   - 安装后配置 SDK（HarmonyOS NEXT 5.0.0+）

2. **打开项目**：
   ```
   DevEco Studio → File → Open → 选择 TailMesh 项目根目录
   ```

3. **配置签名**（首次需要）：
   ```
   File → Project Structure → Signing Configs → Automatically generate signature
   ```

4. **运行**：
   - 连接设备（USB）
   - 选择设备
   - 点击 Run ▶ 按钮

---

### 方式 3：命令行编译（适合 CI/CD）

适合：自动化构建场景

```bash
# 1. 克隆仓库
git clone https://github.com/your-username/TailMesh.git
cd TailMesh

# 2. 安装依赖
ohpm install

# 3. 构建 HAP
hvigorw.bat assembleHap -p product=default -p buildMode=release --no-daemon

# 4. 安装到设备
hdc install entry/build/default/outputs/default/entry-default-signed.hap
```

**构建 APP 包**（用于应用市场，需要自行配置签名）：
```bash
hvigorw.bat assembleApp -p product=default -p buildMode=release --no-daemon
# 产物：build/outputs/default/TailMesh-default-unsigned.app
```

---

## 配置 Tailscale

### 1. 获取 Auth Key

1. 登录 Tailscale 管理后台：https://login.tailscale.com/admin
2. 左侧菜单 → **Settings**
3. 滚动到 **Keys** 区域
4. 点击 **Generate auth key…**
5. 勾选 **Reusable**（可复用，推荐）
6. 点击 **Generate key**
7. 复制密钥（格式：`tskey-auth-xxxxx`）

### 2. 配置 TailMesh

1. 打开 TailMesh 应用
2. 向导第 1 步 — 服务器地址：
   - 默认：`https://controlplane.tailscale.com`
   - 自建控制面：填你的服务器地址
3. 向导第 2 步 — 激活码：
   - 粘贴刚才复制的 Auth Key
4. 向导第 3 步 — 测试：
   - 点击"测试连接"
   - 等待显示 ✓ 连接成功
5. 完成 — 设备已加入你的 tailnet

### 3. 启用全局 VPN（可选）

- 在主界面点击"启动 VPN"
- 所有应用的网络流量将通过 tailnet 路由
- 点击"停止 VPN"恢复

---

## 常见问题

### Q: 安装时报"签名验证失败"
A: 确保设备已开启开发者模式 + USB 调试。开源版使用 debug 签名，需要开发者模式才能安装。

### Q: 连接失败，提示"控制面不可达"
A: 检查网络是否能访问 `controlplane.tailscale.com`。如果在内网/防火墙后，可能需要配置代理。

### Q: VPN 启动后其他应用无法上网
A: 检查 Tailscale 后台是否已批准该设备。新设备需要在 tailnet 中有其他节点才能中继流量。

### Q: 应用重启后 VPN 断开
A: TailMesh 支持自动重连。如果 VPN 扩展进程被系统回收，打开应用会自动恢复。如果未恢复，点击"启动 VPN"手动重连。

### Q: 如何查看日志
A: 应用内"关于"→ 查看日志，或使用 `hdc hilog | grep GoVerify` 查看系统日志。

### Q: Pad 上首次打开没有向导
A: 已在 v1.0.0 修复。如果仍出现问题，请提交 Issue。

---

## 技术支持

- GitHub Issues：[提交反馈](https://github.com/your-username/TailMesh/issues)
- 邮箱：jiaoduan@126.com