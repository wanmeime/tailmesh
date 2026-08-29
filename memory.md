# TailMesh 项目记忆（HarmonyOS NEXT 的 Tailscale 兼容客户端）

> 本文档由开发会话整理生成于 2026-08-26，供 Hindsight 记忆库初始化使用。
> 每个章节为一条独立记忆，可逐条写入记忆库。

---

## 1. 项目定位与整体架构

TailMesh 是 HarmonyOS NEXT 平台的 Tailscale 协议兼容客户端（VPN 应用），上架华为 AppGallery（AGC）。仓库结构分两部分：

- **`codearts\TailMesh`** — HarmonyOS 应用工程（目录于 2026-08-26 由 GoVerify 更名为 TailMesh，与 APP 名一致；包名 `com.tailmesh.app`，应用名 TailMesh）
  - `entry\src\main\ets\pages\Index.ets` — 主 UI（约 900 行，@Entry 组件）：设置向导（4步）、连接状态机、设备列表、诊断日志弹窗
  - `entry\src\main\ets\vpnability\VpnExtAbility.ets` — VPN 扩展进程（type: vpn 的 ExtensionAbility）
  - `entry\src\main\cpp\napi_init.cpp` — NAPI 层（libentry.so），包装 Rust FFI；另有 libgotest.so 历史 Go 库
  - `docs\` — 上架材料（APP 包、截图、协议 HTML 源码、提交文案 agc-submission.md）
  - `certs\` — 签名材料（TailMesh.p12 / TailMeshRelease.p7b / 发布证书 cer）
- **`codearts\tailscale-rs`** — Tailscale 协议的 Rust 实现（fork 自官方 monorepo 结构），crate 前缀 `ts_*`：ts_control（控制面客户端）、ts_runtime（运行时/actor 模型）、ts_ffi（C FFI 导出）、ts_derpe 等
- 数据链路：ArkTS → napi_init.cpp → ts_ffi C ABI → Rust runtime → 控制面(controlplane.tailscale.com) + DERP

## 2. 构建体系与环境变量

- hvigorw 不在 PATH，必须用 DevEco 自带路径：`D:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat`
- PowerShell 环境变量（每次 bash 会话都要设）：
  `$env:Path = "D:\Program Files\Huawei\DevEco Studio\jbr\bin;" + $env:Path; $env:DEVECO_SDK_HOME = "D:\Program Files\Huawei\DevEco Studio\sdk"`
- **HAP 构建**：`.\hvigorw.bat assembleHap --mode module -p product=default -p buildMode=release --no-daemon`（workdir=TailMesh）
- **APP 构建**：`.\hvigorw.bat assembleApp -p product=default -p buildMode=release --no-daemon` —— **不能加 `--mode module`**（加了会报错）
- **Rust 编译**：`cargo build --target aarch64-unknown-linux-ohos --release -p ts_ffi`（workdir=tailscale-rs）
- HAP 产物：`entry\build\default\outputs\default\entry-default-signed.hap`（调试签名）/ `-unsigned.hap`
- APP 产物：`build\outputs\default\GoVerify-default-unsigned.app`（注意在项目根 build，不在 entry 下；⚠️ 目录更名后新构建的产物文件名可能变为 TailMesh-default-*.app，以实际输出为准）
- build-profile.json5 里 signingConfigs 是 DevEco 自动生成的**调试材料**（default_GoVerify_*.p12, keyAlias=debugKey），SignHap/SignApp 步骤产出的是调试签名包，**不能上架**

## 3. Release 签名流程（hap-sign-tool 参数坑）

签名工具：`D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\lib\hap-sign-tool.jar`
该版本 sign-app 参数命名特殊，报 `11011005 Param is not trusted` 就是参数名不对。正确命令：

```
java -jar hap-sign-tool.jar sign-app \
  -mode localSign \
  -keyAlias tailmeshkey -keyPwd <密码> \
  -keystoreFile certs\TailMesh.p12 -keystorePwd <密码> \
  -appCertFile certs\release.cer \        # 注意不是 -certFile；中文文件名 cer 会编码出错，先复制为 ASCII 名
  -profileFile certs\TailMeshRelease.p7b \ # 注意不是 -profile
  -inFile build\outputs\default\GoVerify-default-unsigned.app -inForm zip \  # .zip 格式必须 -inForm zip
  -signAlg SHA256withECDSA \               # 华为 CBG 证书链是 ECC
  -outFile docs\TailMesh-release.app
```

- 密码均为 `TailMesh2026`，keyAlias=`tailmeshkey`
- 该工具不认 `-h` 子命令参数，顶层 `java -jar hap-sign-tool.jar -h` 可看全部用法
- 签完校验：`verify-app -inFile <signed.app> -inForm zip -outCertChain <out.cer> -outProfile <out.p7b>`
- 成品：`docs\TailMesh-release.app`（2026-08-26 版已含全部最新改动，verify 通过）

## 4. 设备部署与 hdc 使用坑

- 设备序列号：`5BJ0225507009252`（真机）
- hdc 路径：`D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe`
- **大坑：hdc 的本地文件路径（install/file send）不能用绝对路径**，会被拼接到 hdc 进程 cwd 后面导致找不到文件；必须用**相对于当前 workdir 的路径**
- 安装：`hdc -t <serial> install [-r] <相对路径.hap>`（-r 为覆盖安装，保留数据）；卸载：`hdc -t <serial> uninstall com.tailmesh.app`
- 启动应用：`hdc shell aa start -a EntryAbility -b com.tailmesh.app`
- 应用沙箱日志目录：`/data/app/el2/100/base/com.tailmesh.app/haps/entry/files/`（ts_rust.log / tsrs_keys.json / ts_vpn_status.json）；file recv 目标也要用相对路径
- **HarmonyOS NEXT 不支持侧载**：文件管理器点 .hap 弹「选择打开方式」；应用市场没有「安装本地包」入口；.app 是上架母包格式不能直接装。本地装包只有开发者通道（hdc / DevEco Run / bm 工具）
- 最终用户安装链路：AGC 审核通过 → 华为用市场分发证书重签 → 应用市场内一键安装（系统级通道，无需任何用户操作技巧）

## 5. 进程模型与连接状态机（核心架构决策）

- **两个进程**：UI 进程（EntryAbility）与 VPN 扩展进程（VpnExtAbility）各自持有独立的 tailscale 实例能力
- **铁律：同一个 key file 不能被两个进程同时 init**，否则两进程争抢同一设备身份造成无限互踢重连（CPU 满载、隧道失效）
- 流程设计：向导阶段 UI 进程直接 `tailscaleInit(url, authKey, keyPath)` 连接验证 → 用户点「开启全局连接」时 UI 先 `tailscaleDeinit()` 释放实例，再通过 want parameters（controlUrl/authKey/keyFilePath）拉起 VpnExtAbility，扩展进程用同一 key file 启动自己的实例并创建 TUN
- 状态共享：扩展进程把状态写 `ts_vpn_status.json` {status, ip, ts}，每 5 秒心跳刷新时间戳；进程被杀则心跳停止，UI 检测时间戳过期判定扩展死亡，避免显示虚假"已连接"
- UI 主界面状态机：isConnecting→橙灯"连接中"；vpnRunning&&vpnIp→绿灯"VPN 已连接"；vpnRunning&&!vpnIp→橙灯"启动中"；tailnetIp→绿灯"tailnet 已连接"；否则灰灯"未连接"
- loadConfig 决策树：isSetupDone=false→向导；vpnWasRunning=true→只轮询状态不自己 init；否则 autoConnect()（空 authKey 复用已有 key file）
- C++ 层保护：authKey 为空且 key 文件不存在时明确报错"首次使用请输入激活码"，不会盲连；ts_ipv4_addr 最多重试 30 次×2s 等 netmap 下发

## 6. VPN 权限结论（重要合规事实）

- 官方《连接 VPN》文档仅要求 `ohos.permission.INTERNET`（普通权限，无需 ACL 受限授权）
- 受限开放权限清单中没有 VPN 相关条目；Release Profile 空 allowed-acls 无影响
- module.json5 只声明 INTERNET 符合规范，AGC 审核无风险

## 7. AGC 标准化隐私托管（本次改造重点）

- **硬规则**：接入标准化隐私声明托管后，首次打开系统自动弹出华为标准隐私弹窗；**应用内严禁自实现隐私弹窗展示声明，否则发布审核被驳回**
- 已完成的改造：删除 Index.ets 中自实现 PrivacyDialog/@Builder 及 agreePrivacy/disagreePrivacy/checkPrivacyAndLoad 全套逻辑
- 新逻辑 `initPrivacyFlow()`：
  1. 订阅公共事件 `usual.event.PRIVACY_STATE_CHANGED`（用户点同意后应用市场发出，resultType=1 表示同意完整模式）→ 触发 loadConfig
  2. 启动时调 `privacyManager.getAppPrivacyResult()`（from '@kit.AppGalleryKit'）查询签署状态，已同意(FULL_MODE_AGREED)则直接 loadConfig
  3. 返回 REQUIRE_RESIGNING_VERSION_UPDATE(2) 时主动调 `privacyManager.requestAppPrivacyConsent(uiContext)` 拉起标准弹窗重签（该 API 的官方设计用途）
  4. 合规口径不变：用户同意前不 loadConfig、不发起任何网络连接（tailscaleInit 会连控制面）
- **未上架应用真机调试的关键**：module.json5 预置 metadata 三字段才能弹出标准弹窗：
  - `appgallery_privacy_hosted` = "1"
  - `appgallery_privacy_link_privacy_statement` = https://wanmeime.github.io/tailmesh-docs/privacy-policy.html
  - `appgallery_privacy_link_user_agreement` = https://wanmeime.github.io/tailmesh-docs/user-agreement.html
  （上架后由 AGC 托管配置自动接管，metadata 可保留不冲突）
- 限制：仅真机支持（模拟器不行）、需网络连通且华为应用市场可用；覆盖安装不清签署记录（不会再弹），彻底卸载重装才会重新弹
- 加固：新增 @State waitingPrivacy，未取得签署结果时主界面显示黄条提示「等待隐私协议确认…」，避免空白界面被误解为"连不上"

## 8. 激活码输入框显隐交互（本次 UI 改动）

- 最终形态：TextInput `.type(InputType.Password)` + `.showPasswordIcon(true)`——右侧系统自带睁眼/闭眼图标，点击临时明文
- 教训：第一版自定义 Stack+Text("显示"/"隐藏") 与系统自带眼睛图标重叠，录屏观感差，已废弃；不要在 Password 输入框上再叠自定义开关
- @State showAuthKey 已删除

## 9. 「卸载重装后连不上」排查结论（2026-08-26 会话核心成果）

- **代码链路无必现 bug**：卸载清空 files(tsrs_keys.json)+prefs → 新版首启自动走向导重新激活；C++ 层有"无 key 又无激活码则明确报错"的保护
- **根因九成是一次性激活码失效**：non-reusable auth key 用过一次即作废，重装=新设备身份必须新码；复用旧码服务端拒绝
- 日志特征（ts_rust.log）：网络正常（控制面每 5 秒应答 registration response）但 `machine_authorized=false auth_url=` → `Err(MachineNotAuthorized(None))` "machine was not authorized by control to join tailnet"，ControlRunner actor 报错 shutdown，UI 卡"正在连接控制面..."
- 正确操作：Admin Console → Settings → Keys → Generate auth key 勾选 **Reusable**；用复制按钮避免漏字/带空格；粘贴后可点眼睛图标核对
- 错误文案已加固：ts_init null 时提示三种常见原因（激活码一次性失效/网络不通/URL 错误）
- 附：2026-08-26 用户最后一次测试又遇 MachineNotAuthorized，用户自行判断是复制错了激活码，待其换新 reusable key 重试

## 10. AGC 上架进展与既定决策

- appId: 6917614433758067356；versionCode 1 / versionName 1.0.0
- **销售范围方案 A**：全选销售地区后取消「中国内地」（港澳台保留）→ 判定为非中国大陆应用：电子版权证书不需要、ICP 备案选「服务器不在中国大陆」（应用依赖联网不可选单机）
- 商店文案口径：允许说「兼容 Tailscale 协议」（事实陈述+免责声明隔离商标风险）；**禁止**标题/首图/宣传语出现"Tailscale 官方""for Tailscale"等官方暗示
- 隐私协议：AGC 标准化托管已完成填写并通过终审（数据项：操作系统信息/WIFI状态/网络类型/IP地址/Tailscale激活码[敏感]；目的=App functionality；userLinked/tracking=否）；⚠️ 待办：补填更新日期 2026.08.26 后提交为已完成
- 用户协议：外链式，链接 https://wanmeime.github.io/tailmesh-docs/user-agreement.html ，名称「TailMesh 用户协议」
- 发布准备页已定项：应用内资费留空（非必填）；审核备注已给文案（激活码时效说明+向导路径）；测试账号=不适用；隐私标签勾选与协议一致
- 截图：`docs\screenshots_agc\01~04_tailmesh.jpeg`（1080×1920 合规成品：主界面已连接态/关于弹窗/向导第1步/第2步）；**旧 screenshots 目录含真实激活码明文，禁止上传**
- 自测材料策略：不给审核员真实凭据，用操作演示视频代替
- 待办：重传新版软件包（docs\TailMesh-release.app 已重签好）→ 上传 4 张截图 + 操作视频 → 提交审核

## 11. 录屏脚本（自测视频分镜）

前提：彻底卸载重装（首启才弹标准隐私弹窗）+ 新生成的 reusable 激活码。
分镜：打开 App → 华为标准隐私弹窗点同意 → 向导第1步填 https://login.tailscale.com → 第2步粘贴激活码（圆点掩码，点眼睛临时看一眼再隐藏）→ 连接成功显示 tailnet IP(100.x) → 杀进程重开自动恢复 → 关于页版本号收尾。全程不泄露完整激活码明文。

## 12. 关键外部资源

- GitHub Pages（协议托管源）：https://wanmeime.github.io/tailmesh-docs/ ，仓库 git@github.com:wanmeime/tailmesh-docs.git（本地在 TailMesh\docs\.git）
- tailnet: tail01b402.ts.net；开发者：焦法茂 jiaoduan@126.com；Copyright © 2026 焦法茂 (Jiao Famao)
- AGC 控制台应用协议管理页 appId 6917614433758067356
- DevEco Studio 安装路径：D:\Program Files\Huawei\DevEco Studio（jbr/sdk/tools/hvigor 都在其下）

## 13. 待办清单（截至 2026-08-26 会话结束）

1. [高] 用户换新 reusable 激活码完成真机连接测试（上次 MachineNotAuthorized 因疑似复制错码）
2. [高] 测通后彻底卸载重装录屏自测视频
3. [中] 重传 docs\TailMesh-release.app 到 AGC 软件包（替换 8/25 旧版）
4. [中] AGC 隐私协议补填更新日期 2026.08.26 并提交为已完成
5. [中] 上传 4 张截图 + 视频，填完其余发布准备项后提交审核
6. 若审核驳回：把驳回理由带回分析修复

## 14. 已知残余风险与注意事项

- 标准隐私弹窗依赖真机上华为应用市场可用且联网；异常时 getAppPrivacyResult 抛 1006700003，UI 显示等待提示（不会死机但也不初始化网络功能，属预期合规行为）
- 同一 tailnet 反复卸载重装会在后台 Machines 列表留下多个 offline 旧节点条目，可在 Admin Console 手动清理
- hilog 中 getContext 已弃用告警（Index.ets 3处）为原有代码风格，非错误，未处理
- tailscale-rs 是实验性软件（TS_RS_EXPERIMENT 未设置警告为预期）

## 15. 项目目录更名记录（2026-08-26）

- 工程目录由 `codearts\GoVerify` 更名为 `codearts\TailMesh`，与 APP 发布名一致，Hindsight 记忆库随之使用独立的项目级库
- 更名方式：因旧目录被后台进程（CodeGraph 索引服务等）锁定无法原地改名，采用 robocopy 全量复制（18,131 文件 / 499.6 MB，零失败）到新目录
- **旧目录 `codearts\GoVerify` 尚未删除**（句柄占用），待电脑重启后手动删除即可；在删除之前，一切工作只在新目录 TailMesh 进行，避免双目录混淆
- docs\.git（tailmesh-docs 的 GitHub Pages 本地仓库）随复制完整迁移，remote 为 GitHub URL 不受影响
- bundleName（com.tailmesh.app）、签名材料、AGC 配置均与目录名无关，不受更名影响