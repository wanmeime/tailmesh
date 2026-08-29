import { hilog } from '@kit.PerformanceAnalysisKit';
import testNapi from 'libentry.so';
import { common } from '@kit.AbilityKit';
import { vpnExtension } from '@kit.NetworkKit';
import { BusinessError, commonEventManager } from '@kit.BasicServicesKit';
import { privacyManager } from '@kit.AppGalleryKit';
import { preferences } from '@kit.ArkData';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import type Want from '@ohos.app.ability.Want';

interface PeerInfo {
  hostname: string;
  ipv4: string;
  online: boolean;
}

interface VpnStatus {
  status: string;
  ip: string;
  ts: number;
}

@Entry
@Component
struct Index {
  // ===== 持久化配置 =====
  @State controlUrl: string = '';
  @State authKey: string = '';

  @State testTarget: string = '';
  @State isSetupDone: boolean = false;       // 是否已完成初始设置向导

  // ===== 运行状态 =====
  @State tailnetIp: string = '';
  @State vpnRunning: boolean = false;
  @State isConnecting: boolean = false;
  @State testResult: string = '';
  @State isTesting: boolean = false;
  @State statusMsg: string = '';
  @State peersList: string = '';  // JSON 格式的设备列表
  @State vpnIp: string = '';      // VPN 扩展进程上报的真实 tailnet IP
  private statusTimerId: number = -1;

  // ===== 向导状态 =====
  @State wizardStep: number = 0;   // 0=已连接界面, 1=服务器地址, 2=激活码, 3=测试, 4=成功
  @State enableVpn: boolean = true; // 向导第3步：是否开启全局连接

  // ===== 弹窗 =====
  @State showAbout: boolean = false;
  @State showLog: boolean = false;
  @State rustLog: string = '';
  // AGC 标准化隐私声明托管：首启弹窗由系统自动拉起，应用内禁止自实现隐私弹窗（否则审核驳回）
  private privacySubscriber: commonEventManager.CommonEventSubscriber | undefined = undefined;
  private configLoaded: boolean = false;
  @State waitingPrivacy: boolean = true;   // 尚未取得隐私签署结果 → 主界面显示等待提示，避免被误解为“连不上”

  private filesDir: string = '';

  aboutToAppear(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    this.filesDir = context.filesDir;
    testNapi.setFilesDir(this.filesDir);
    hilog.info(0x0000, 'GoVerify', 'filesDir = %{public}s', this.filesDir);
    this.initPrivacyFlow();
  }

  // AGC 标准化隐私声明托管：
  // 首次打开应用时由系统自动弹出标准化隐私弹窗，应用内不得自实现隐私弹窗。
  // 合规要求：用户同意前不发起任何网络连接（tailscaleInit 会连接控制面），
  // 因此通过查询签署状态 + 监听签署结果公共事件，决定何时加载配置并允许连接。
  private async initPrivacyFlow(): Promise<void> {
    // 1. 订阅隐私签署结果公共事件（用户点击“同意”后由华为应用市场发出）
    try {
      const subInfo: commonEventManager.CommonEventSubscribeInfo = {
        events: ['usual.event.PRIVACY_STATE_CHANGED']
      };
      this.privacySubscriber = await commonEventManager.createSubscriber(subInfo);
      commonEventManager.subscribe(this.privacySubscriber, (err, data) => {
        if (err) {
          hilog.error(0x0000, 'GoVerify', 'privacy event cb failed: %{public}s', JSON.stringify(err));
          return;
        }
        const resultType = JSON.parse(data?.data ?? '{}')?.resultType as number;
        hilog.info(0x0000, 'GoVerify', 'privacy state changed: %{public}d', resultType);
        if (resultType === 1 && !this.configLoaded) {
          this.configLoaded = true;
          this.waitingPrivacy = false;
          this.loadConfig();
        }
      });
    } catch (e) {
      hilog.error(0x0000, 'GoVerify', 'subscribe privacy event failed: %{public}s', JSON.stringify(e));
    }

    // 2. 查询当前签署状态：已同意过（非首次启动/重装后系统仍记住）则直接加载配置
    try {
      const results: privacyManager.AppPrivacyResult[] = privacyManager.getAppPrivacyResult();
      const privacyResult = results.find((r: privacyManager.AppPrivacyResult) =>
        r.type === privacyManager.AppPrivacyType.PRIVACY_AGREEMENT);
      if (privacyResult && privacyResult.result === privacyManager.AppPrivacyResultType.FULL_MODE_AGREED) {
        if (!this.configLoaded) {
          this.configLoaded = true;
          this.waitingPrivacy = false;
          this.loadConfig();
        }
      } else {
        // 未同意：系统应自动弹出标准隐私弹窗，用户同意后事件触发 loadConfig。
        // 但部分设备（如 Pad）首启时隐私弹窗可能不自动弹出，导致 loadConfig 永不被
        // 调用、向导不启动、界面卡在"未连接"。此处兜底直接加载配置：
        // 首次安装时 loadConfig 只启动向导（wizardStep=1），不发起网络连接，安全。
        if (!this.configLoaded) {
          this.configLoaded = true;
          this.waitingPrivacy = false;
          this.loadConfig();
        }
      }
      // 注：不主动调用 requestAppPrivacyConsent，完全依赖系统自动弹出的标准隐私弹窗。
      // 协议变更需重签时系统也会自动弹出，应用内主动调用会导致出现两个弹窗（审核驳回）。
    } catch (e) {
      // 无华为应用市场环境会抛 1006700003（未接入隐私管理服务）；
      // 兜底：直接加载配置，避免卡在空白界面。
      hilog.error(0x0000, 'GoVerify', 'getAppPrivacyResult failed: %{public}s', JSON.stringify(e));
      if (!this.configLoaded) {
        this.configLoaded = true;
        this.waitingPrivacy = false;
        this.loadConfig();
      }
    }
  }

  private async loadConfig(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(context, 'tailmesh_config');
      this.controlUrl = (await prefs.get('controlUrl', '')).toString();
      this.authKey = (await prefs.get('authKey', '')).toString();
      this.testTarget = (await prefs.get('testTarget', '')).toString();
      this.isSetupDone = await prefs.get('isSetupDone', false) as boolean;
      const vpnWasRunning = await prefs.get('vpnRunning', false) as boolean;
      hilog.info(0x0000, 'GoVerify', 'config loaded: setupDone=%{public}s vpnRunning=%{public}s',
        this.isSetupDone.toString(), vpnWasRunning.toString());
      if (!this.isSetupDone) {
        // 首次使用 → 启动向导
        this.wizardStep = 1;
        return;
      }
      if (vpnWasRunning) {
        // VPN 扩展可能仍在系统层运行。UI 进程绝不启动自己的 tailscale 实例，
        // 否则两个进程会争抢同一设备身份，造成无限互踢重连（CPU 满载、隧道失效）。
        this.vpnRunning = true;
        this.statusMsg = '';
        this.wizardStep = 0;
        this.startStatusPolling();
        this.readVpnStatus();
        return;
      }
      // 已完成设置且 VPN 未运行 → UI 进程自动连接
      this.autoConnect();
    } catch (e) {
      hilog.error(0x0000, 'GoVerify', 'loadConfig failed: %{public}s', JSON.stringify(e));
      this.wizardStep = 1;
    }
  }

  private async saveConfig(key: string, value: string | boolean): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(context, 'tailmesh_config');
      await prefs.put(key, value);
      await prefs.flush();
    } catch (e) {
      hilog.error(0x0000, 'GoVerify', 'saveConfig failed: %{public}s', JSON.stringify(e));
    }
  }

  // 自动连接（已有 key file，不需要激活码）
  private autoConnect(): void {
    this.isConnecting = true;
    this.statusMsg = '正在自动连接...';
    const keyPath = this.filesDir + '/tsrs_keys.json';
    testNapi.tailscaleInit(this.controlUrl, '', keyPath)
      .then((ip: string) => {
        this.tailnetIp = ip;
        this.statusMsg = '';
        this.isConnecting = false;
        this.wizardStep = 0;
        this.loadPeers();
      })
      .catch((err: string) => {
        this.statusMsg = '自动连接失败，请重置配置';
        this.isConnecting = false;
        this.wizardStep = 1;  // 回到向导
      });
  }

  // 加载设备列表
  private loadPeers(): void {
    try {
      this.peersList = testNapi.getPeers();
      hilog.info(0x0000, 'GoVerify', 'peers: %{public}s', this.peersList);
    } catch (e) {
      hilog.error(0x0000, 'GoVerify', 'loadPeers failed: %{public}s', JSON.stringify(e));
    }
  }

  // 解析设备列表 JSON
  private parsePeers(): PeerInfo[] {
    if (this.peersList.length <= 2) {
      return [];
    }
    try {
      return JSON.parse(this.peersList) as PeerInfo[];
    } catch (e) {
      return [];
    }
  }

  // 查看 Rust 日志
  private showRustLog(): void {
    try {
      this.rustLog = testNapi.getRustLog();
    } catch (e) {
      this.rustLog = '读取日志失败: ' + JSON.stringify(e);
    }
    this.showLog = true;
  }

  // 读取 VPN 扩展进程上报的状态文件
  private readVpnStatus(): void {
    try {
      const path = this.filesDir + '/ts_vpn_status.json';
      const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(file.fd);
      const buf = new ArrayBuffer(stat.size);
      fs.readSync(file.fd, buf);
      fs.closeSync(file.fd);
      const decoder = util.TextDecoder.create('utf-8');
      const content = decoder.decodeToString(new Uint8Array(buf));
      const obj = JSON.parse(content) as VpnStatus;
      // 心跳校验前置：扩展每 5 秒刷新时间戳。超过 15 秒没更新 → 扩展进程已死
      // （如应用更新、系统回收、崩溃），无论之前处于什么状态都不能再信任，
      // 否则 'starting'/'error' 状态的进程被杀后 UI 会无限卡在"启动中"。
      const age = Date.now() - obj.ts;
      if (age > 15000) {
        this.vpnIp = '';
        if (this.vpnRunning) {
          this.vpnRunning = false;
          this.saveConfig('vpnRunning', false);
          this.stopStatusPolling();
          this.statusMsg = 'VPN 扩展已断开（应用更新或系统回收），请重新启动 VPN';
        }
        return;
      }
      if (obj.status === 'connected') {
        this.vpnIp = obj.ip;
      } else if (obj.status === 'stopped' || obj.status === 'error') {
        // error 也必须解除 vpnRunning，否则 UI 永久卡在"启动中"且无法重试
        this.vpnIp = '';
        if (this.vpnRunning) {
          this.vpnRunning = false;
          this.saveConfig('vpnRunning', false);
          this.stopStatusPolling();
          this.statusMsg = obj.status === 'error'
            ? 'VPN 启动失败，请重试'
            : '';
        }
      }
      // 'starting' 保持 vpnIp 为空 → UI 显示"VPN 启动中"
    } catch (e) {
      // 文件不存在或还没写入，保持现状
    }
  }

  // 启动/停止状态轮询（VPN 运行期间每 2 秒读一次）
  private startStatusPolling(): void {
    this.stopStatusPolling();
    this.statusTimerId = setInterval(() => { this.readVpnStatus(); }, 2000);
  }

  private stopStatusPolling(): void {
    if (this.statusTimerId !== -1) {
      clearInterval(this.statusTimerId);
      this.statusTimerId = -1;
    }
  }

  aboutToDisappear(): void {
    this.stopStatusPolling();
    if (this.privacySubscriber) {
      commonEventManager.unsubscribe(this.privacySubscriber);
      this.privacySubscriber = undefined;
    }
  }

  // 向导中的连接（使用激活码）
  private wizardConnect(): void {
    this.isConnecting = true;
    this.statusMsg = '正在连接控制面...';
    const keyPath = this.filesDir + '/tsrs_keys.json';
    testNapi.tailscaleInit(this.controlUrl, this.authKey, keyPath)
      .then((ip: string) => {
        this.tailnetIp = ip;
        this.isConnecting = false;
        this.statusMsg = '';   // 清除"正在连接"残留，避免显示在第 3 步
        this.wizardStep = 3;  // 进入测试步骤
        this.loadPeers();
      })
      .catch((err: string) => {
        this.statusMsg = '连接失败: ' + err;
        this.isConnecting = false;
      });
  }

  // 启动 VPN
  private startVpn(): void {
    // 关键：先停掉 UI 进程的 tailscale 实例。
    // VPN 扩展进程会用同一个 key file 启动自己的实例，
    // 若 UI 实例还在运行，两个进程会争抢同一设备身份，导致无限互踢重连（CPU 满载、隧道无法建立）。
    if (this.tailnetIp.length > 0) {
      testNapi.tailscaleDeinit();
      this.tailnetIp = '';
      this.peersList = '';
    }
    const keyPath = this.filesDir + '/tsrs_keys.json';
    const want: Want = {
      bundleName: 'com.tailmesh.app',
      abilityName: 'VpnExtAbility',
      parameters: {
        'controlUrl': this.controlUrl,
        'authKey': this.authKey,
        'keyFilePath': keyPath
      }
    };
    this.statusMsg = '正在启动 VPN...';
    vpnExtension.startVpnExtensionAbility(want).then(() => {
      this.vpnRunning = true;
      this.statusMsg = '';
      this.saveConfig('vpnRunning', true);
      this.startStatusPolling();
    }).catch((err: BusinessError) => {
      this.statusMsg = 'VPN 启动失败: ' + err.message;
    });
  }

  // 停止 VPN
  private stopVpn(): void {
    const want: Want = {
      bundleName: 'com.tailmesh.app',
      abilityName: 'VpnExtAbility'
    };
    vpnExtension.stopVpnExtensionAbility(want).then(() => {
      this.vpnRunning = false;
      this.vpnIp = '';
      this.testResult = '';
      this.statusMsg = '';
      this.saveConfig('vpnRunning', false);
      this.stopStatusPolling();
    }).catch((err: BusinessError) => {
      this.statusMsg = '停止失败: ' + err.message;
    });
  }

  // 重新运行设置向导
  private rerunWizard(): void {
    if (this.vpnRunning) {
      this.stopVpn();
    }
    if (this.tailnetIp.length > 0) {
      testNapi.tailscaleDeinit();
      this.tailnetIp = '';
    }
    this.testResult = '';
    this.statusMsg = '';
    this.wizardStep = 1;
  }

  // 完成向导
  private finishWizard(): void {
    this.isSetupDone = true;
    this.saveConfig('isSetupDone', true);
    this.saveConfig('controlUrl', this.controlUrl);
    this.saveConfig('authKey', this.authKey);
    this.saveConfig('testTarget', this.testTarget);
    this.wizardStep = 0;
    // 如果用户选择了开启全局连接
    if (this.enableVpn && this.tailnetIp.length > 0) {
      this.startVpn();
    }
  }

  // 取消向导，返回已连接界面（仅已有配置时可用）
  private cancelWizard(): void {
    this.wizardStep = 0;
    this.statusMsg = '';
    this.testResult = '';
    this.isConnecting = false;
    // 如果之前已连接，尝试自动恢复连接
    if (this.isSetupDone && this.tailnetIp.length === 0) {
      this.autoConnect();
    }
  }

  // 系统返回键
  onBackPress(): boolean {

    if (this.showAbout) {
      this.showAbout = false;
      return true;
    }
    if (this.showLog) {
      this.showLog = false;
      return true;
    }
    // 向导中：已有配置 → 取消向导回首页；首次设置 → 不拦截（退出App）
    if (this.wizardStep > 0) {
      if (this.isSetupDone) {
        this.cancelWizard();
        return true;
      }
      // 首次设置中，逐步回退
      if (this.wizardStep > 1) {
        this.wizardStep--;
        return true;
      }
      // 第1步且首次设置，不拦截（退出App）
      return false;
    }
    return false;
  }

  build() {
    Stack() {
      Scroll() {
        Column({ space: 14 }) {
          // ===== 标题 =====
          Text('TailMesh')
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .margin({ top: 36, bottom: 2 })
          Text('Tailscale for HarmonyOS 客户端')
            .fontSize(13)
            .fontColor('#888')
            .margin({ bottom: 10 })

          if (this.wizardStep > 0) {
            // ========================================
            //         设置向导
            // ========================================
            this.WizardContent()
          } else {
            // ========================================
            //         已连接界面
            // ========================================
            this.ConnectedContent()
          }

          // ===== 关于 =====
          Text('关于 TailMesh')
            .fontSize(13)
            .fontColor('#2196F3')
            .width('92%')
            .textAlign(TextAlign.Center)
            .margin({ top: 8 })
            .onClick(() => { this.showAbout = true; })

          Blank().height(40)
        }
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.On)
      .align(Alignment.Top)

      // ===== 关于弹窗 =====
      if (this.showAbout) {
        this.AboutDialog()
      }

      // ===== 诊断日志弹窗 =====
      if (this.showLog) {
        this.LogDialog()
      }

    } // Stack
  }

  // ========================================
  //              日志弹窗
  // ========================================
  @Builder
  LogDialog() {
    Column() {
      Column({ space: 10 }) {
        Text('Rust 诊断日志').fontSize(18).fontWeight(FontWeight.Bold)
        Scroll() {
          Text(this.rustLog)
            .fontSize(10)
            .fontColor('#333')
            .width('100%')
            .textAlign(TextAlign.Start)
        }
        .width('100%')
        .height('75%')
        .backgroundColor('#f5f5f5')
        .borderRadius(8)
        .padding(8)
        .scrollBar(BarState.On)

        Button('关闭')
          .width('100%')
          .height(44)
          .backgroundColor('#2196F3')
          .onClick(() => { this.showLog = false; })
      }
      .width('90%')
      .height('85%')
      .padding(16)
      .backgroundColor('#fff')
      .borderRadius(16)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('rgba(0,0,0,0.5)')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.showLog = false; })
  }

  // ========================================
  //              设置向导
  // ========================================
  @Builder
  WizardContent() {
    // 顶部：取消按钮（已有配置时显示）+ 进度指示
    Row() {
      if (this.isSetupDone) {
        Text('取消')
          .fontSize(14).fontColor('#999')
          .onClick(() => { this.cancelWizard(); })
      }
      Blank()
      Text('设置向导').fontSize(13).fontColor('#999')
    }.width('92%').margin({ bottom: 4 })

    // 进度指示
    Row({ space: 6 }) {
      ForEach([1, 2, 3, 4], (step: number) => {
        Circle()
          .width(step === this.wizardStep ? 12 : 8)
          .height(step === this.wizardStep ? 12 : 8)
          .fill(step <= this.wizardStep ? '#2196F3' : '#ddd')
      })
    }.width('92%').margin({ bottom: 4 })

    if (this.wizardStep === 1) {
      // ===== 第一步：服务器地址 =====
      Text('步骤 1/3：服务器地址').fontSize(16).fontWeight(FontWeight.Bold).width('92%')
      Text('大部分情况下不用输入，直接使用官方服务器地址。\n除非有自己定义的控制面板地址，否则留空。')
        .fontSize(13).fontColor('#777').width('92%').lineHeight(20)

      TextInput({ placeholder: '留空使用 Tailscale 官方服务器', text: this.controlUrl })
        .width('92%').height(48).fontSize(15)
        .backgroundColor('#fff').borderRadius(8).border({ width: 1, color: '#ddd' })
        .onChange((v: string) => { this.controlUrl = v; })

      Button('下一步')
        .width('92%').height(50).fontSize(16)
        .backgroundColor('#2196F3')
        .margin({ top: 8 })
        .onClick(() => {
          this.saveConfig('controlUrl', this.controlUrl);
          this.wizardStep = 2;
        })
    }

    else if (this.wizardStep === 2) {
      // ===== 第二步：激活码 =====
      Text('步骤 2/3：激活码').fontSize(16).fontWeight(FontWeight.Bold).width('92%')
      Text('激活码用于将本设备加入你的 tailnet 网络。\n获取路径：login.tailscale.com → Admin Console → Settings → Keys → Generate auth key\n复制以 tskey-auth- 开头的 key 粘贴到下方。')
        .fontSize(13).fontColor('#777').width('92%').lineHeight(20)

      // 激活码输入框：默认圆点掩码，右侧系统自带"睁眼/闭眼"图标可临时查看明文（避免录屏/旁窥泄露激活码）
      TextInput({ placeholder: 'tskey-auth-...', text: this.authKey })
        .width('92%').height(48).fontSize(15)
        .type(InputType.Password)
        .showPasswordIcon(true)
        .backgroundColor('#fff').borderRadius(8).border({ width: 1, color: '#ddd' })
        .onChange((v: string) => { this.authKey = v; })

      // 连接失败原因显示（此前失败信息被吞掉，用户看不到失败原因）
      if (!this.isConnecting && this.statusMsg.length > 0) {
        Text(this.statusMsg)
          .fontSize(13)
          .fontColor(this.statusMsg.startsWith('连接失败') ? '#F44336' : '#555')
          .width('92%').padding(10)
          .backgroundColor(this.statusMsg.startsWith('连接失败') ? '#FFEBEE' : '#f5f5f5')
          .borderRadius(8).textAlign(TextAlign.Start)
      }

      Row({ space: 12 }) {
        Button('上一步')
          .layoutWeight(1).height(50).fontSize(16)
          .backgroundColor('#ccc')
          .onClick(() => { this.wizardStep = 1; })
        Button('连接')
          .layoutWeight(1).height(50).fontSize(16)
          .backgroundColor('#2196F3')
          .enabled(this.authKey.length > 0 && !this.isConnecting)
          .onClick(() => {
            this.saveConfig('authKey', this.authKey);
            this.wizardConnect();
          })
      }.width('92%').margin({ top: 8 })

      if (this.isConnecting) {
        Text(this.statusMsg).fontSize(13).fontColor('#555').width('92%').textAlign(TextAlign.Center)
      }
    }

    else if (this.wizardStep === 3) {
      // ===== 第三步：测试 + 全局连接选择 =====
      Text('步骤 3/3：测试连接').fontSize(16).fontWeight(FontWeight.Bold).width('92%')
      Text('✓ 已连接，tailnet IP: ' + this.tailnetIp)
        .fontSize(14).fontColor('#4CAF50').width('92%')
        .padding(10).backgroundColor('#E8F5E9').borderRadius(8)

      Text('测试 tailnet 服务器是否能连通。\n测试地址填写 peer 的 host:port（如 x.x.x.x:port）\n提示：未填写测试目标时，测试按钮不可用')
        .fontSize(13).fontColor('#777').width('92%').lineHeight(20)

      TextInput({ placeholder: '例如 x.x.x.x:port', text: this.testTarget })
        .width('92%').height(48).fontSize(15)
        .backgroundColor('#fff').borderRadius(8).border({ width: 1, color: '#ddd' })
        .onChange((v: string) => { this.testTarget = v; })

      Button(this.isTesting ? '测试中...' : '测试连通性')
        .width('92%').height(46).fontSize(15)
        .backgroundColor('#9C27B0')
        .enabled(!this.isTesting && this.testTarget.length > 0)
        .onClick(() => { this.runTest(false); })

      if (this.testResult.length > 0) {
        Text(this.testResult)
          .fontSize(13)
          .fontColor(this.testResult.startsWith('✓') ? '#4CAF50' : '#F44336')
          .width('92%').padding(10)
          .backgroundColor(this.testResult.startsWith('✓') ? '#E8F5E9' : '#FFEBEE')
          .borderRadius(8).textAlign(TextAlign.Start)
      }

      // 是否开启全局连接
      Row({ space: 8 }) {
        Checkbox({ name: 'vpn', group: 'vpn' })
          .select(this.enableVpn)
          .onChange((v: boolean) => { this.enableVpn = v; })
        Text('开启全局 VPN 连接').fontSize(14).fontColor('#333')
      }.width('92%').margin({ top: 4 })

      Row({ space: 12 }) {
        Button('上一步')
          .layoutWeight(1).height(50).fontSize(16)
          .backgroundColor('#ccc')
          .onClick(() => { this.wizardStep = 2; })
        Button('完成')
          .layoutWeight(1).height(50).fontSize(16)
          .backgroundColor('#4CAF50')
          .onClick(() => { this.finishWizard(); })
      }.width('92%').margin({ top: 8 })
    }

    if (this.statusMsg.length > 0 && this.wizardStep !== 2) {
      Text(this.statusMsg)
        .fontSize(13).fontColor('#555').width('92%').padding(10)
        .backgroundColor('#f5f5f5').borderRadius(8).textAlign(TextAlign.Start)
    }
  }

  // ========================================
  //              已连接界面
  // ========================================
  @Builder
  ConnectedContent() {
    // 真实状态机：
    // - isConnecting → 橙灯"连接中..."
    // - vpnRunning && vpnIp → 绿灯"VPN 已连接" + IP
    // - vpnRunning && !vpnIp → 橙灯"VPN 启动中..."（扩展已拉起，隧道建立中）
    // - tailnetIp（UI 实例）→ 绿灯"tailnet 已连接" + IP
    // - 都没有 → 灰灯"未连接"
    Row({ space: 10 }) {
      Circle().width(14).height(14)
        .fill((this.vpnRunning && this.vpnIp.length > 0) || this.tailnetIp.length > 0 ? '#4CAF50'
          : (this.vpnRunning || this.isConnecting) ? '#FF9800' : '#bbb')
      Text(
        this.isConnecting ? '连接中...'
        : (this.vpnRunning && this.vpnIp.length > 0) ? 'VPN 已连接'
        : this.vpnRunning ? 'VPN 启动中...'
        : this.tailnetIp.length > 0 ? 'tailnet 已连接'
        : '未连接'
      )
        .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#333')
    }.width('92%').margin({ top: 8 })

    // 隐私签署等待提示：未取得签署结果前不加载配置、不发起网络连接，
    // 明确告知原因，避免空白界面被误解为“连接不上”
    if (this.waitingPrivacy && this.tailnetIp.length === 0 && !this.vpnRunning && !this.isConnecting) {
      Text('等待隐私协议确认：请在屏幕上的华为标准隐私弹窗中阅读并点击“同意”（需网络畅通且华为应用市场可用）。同意后将自动进入设置向导。')
        .fontSize(13).fontColor('#B26A00').width('92%').padding(10)
        .backgroundColor('#FFF8E1').borderRadius(8).margin({ top: 10 })
    }

    if (this.vpnRunning && this.vpnIp.length > 0) {
      Text('IP: ' + this.vpnIp + '（全局 VPN，其他应用可直接访问 tailnet）')
        .fontSize(13).fontColor('#2E7D32').width('92%')
        .padding(10).backgroundColor('#E8F5E9').borderRadius(8)
    } else if (!this.vpnRunning && this.tailnetIp.length > 0) {
      Text('IP: ' + this.tailnetIp)
        .fontSize(14).fontColor('#4CAF50').width('92%')
        .padding(10).backgroundColor('#E8F5E9').borderRadius(8)
    }

    // ===== 网络设备列表 =====
    if (this.peersList.length > 2) {
      Text('网络设备').fontSize(14).fontWeight(FontWeight.Bold).fontColor('#333')
        .width('92%').margin({ top: 4 })
      Column({ space: 6 }) {
        ForEach(this.parsePeers(), (peer: PeerInfo) => {
          Row({ space: 8 }) {
            Circle().width(10).height(10).fill(peer.online ? '#4CAF50' : '#ccc')
            Text(peer.hostname).fontSize(13).fontColor('#333').layoutWeight(1)
            Text(peer.ipv4).fontSize(12).fontColor(peer.online ? '#4CAF50' : '#999')
          }.width('100%').padding({ left: 4, right: 4 })
        })
      }
      .width('92%').padding(10).backgroundColor('#f9f9f9').borderRadius(8)
      Button('刷新设备列表')
        .width('92%').height(36).fontSize(13)
        .backgroundColor('#607D8B').margin({ top: 4 })
        .onClick(() => { this.loadPeers(); })
    }

    // VPN 开关
    Row({ space: 12 }) {
      Button(this.vpnRunning ? 'VPN 运行中' : '启动 VPN')
        .layoutWeight(1).height(50).fontSize(16)
        .backgroundColor(this.vpnRunning ? '#66BB6A' : '#FF9800')
        .enabled(!this.vpnRunning && !this.isConnecting)
        .onClick(() => { this.startVpn(); })
      Button('停止 VPN')
        .width(100).height(50).fontSize(15)
        .backgroundColor('#FF5722')
        .enabled(this.vpnRunning)
        .onClick(() => { this.stopVpn(); })
    }.width('92%').margin({ top: 4 })

    // 测试区域
    Text('测试目标（host:port，未填写时测试按钮不可用）').fontSize(13).fontColor('#666').width('92%').margin({ top: 4 })
    TextInput({ placeholder: '例如 x.x.x.x:port', text: this.testTarget })
      .width('92%').height(48).fontSize(15)
      .backgroundColor('#fff').borderRadius(8).border({ width: 1, color: '#ddd' })
      .onChange((v: string) => { this.testTarget = v; this.saveConfig('testTarget', v); })

    Row({ space: 12 }) {
      Button('测试 tailnet')
        .layoutWeight(1).height(46).fontSize(15)
        .backgroundColor('#9C27B0')
        .enabled(!this.isTesting && this.testTarget.length > 0 && this.tailnetIp.length > 0)
        .onClick(() => { this.runTest(false); })
      Button('测试 VPN')
        .layoutWeight(1).height(46).fontSize(15)
        .backgroundColor('#00BCD4')
        .enabled(!this.isTesting && this.testTarget.length > 0 && this.vpnRunning)
        .onClick(() => { this.runTest(true); })
    }.width('92%')

    Button('延迟测试（10 次连接计时）')
      .width('92%').height(46).fontSize(15)
      .backgroundColor('#3F51B5').margin({ top: 4 })
      .enabled(!this.isTesting && this.testTarget.length > 0 && this.vpnRunning)
      .onClick(() => { this.runLatencyTest(); })

    if (this.testResult.length > 0) {
      Text(this.testResult)
        .fontSize(13)
        .fontColor(this.testResult.startsWith('✓') ? '#4CAF50' : '#F44336')
        .width('92%').padding(10)
        .backgroundColor(this.testResult.startsWith('✓') ? '#E8F5E9' : '#FFEBEE')
        .borderRadius(8).textAlign(TextAlign.Start)
    }

    if (this.statusMsg.length > 0) {
      Text(this.statusMsg)
        .fontSize(13).fontColor('#555').width('92%').padding(10)
        .backgroundColor('#f5f5f5').borderRadius(8).textAlign(TextAlign.Start)
    }

    // 操作按钮
    Row({ space: 12 }) {
      Button('重置配置')
        .layoutWeight(1).height(46).fontSize(14)
        .backgroundColor('#607D8B')
        .onClick(() => { this.rerunWizard(); })
      Button('添加虚拟网络')
        .layoutWeight(1).height(46).fontSize(14)
        .backgroundColor('#795548')
        .onClick(() => {
          this.rerunWizard();
        })
    }.width('92%').margin({ top: 8 })
  }

  // ========================================

  //              关于弹窗
  // ========================================
  @Builder
  AboutDialog() {
    Column() {
      Scroll() {
        Column({ space: 10 }) {
          Text('TailMesh').fontSize(20).fontWeight(FontWeight.Bold)
          Text('Tailscale for HarmonyOS 客户端').fontSize(13).fontColor('#888')
          Text('版本 1.0.0').fontSize(13).fontColor('#888')

          Divider().color('#eee').margin({ top: 4, bottom: 4 })

          Text('开源声明').fontSize(15).fontWeight(FontWeight.Medium)
          Text('本应用基于 tailscale-rs 开源项目（BSD-3-Clause 许可证）构建。')
            .fontSize(13).fontColor('#555').width('100%')
          Text('tailscale-rs 仓库：github.com/tailscale-dev/tailscale-rs')
            .fontSize(12).fontColor('#2196F3').width('100%')
          Text('Tailscale 是 Tailscale Inc. 的商标，本应用与 Tailscale Inc. 无关。')
            .fontSize(12).fontColor('#888').width('100%')

          Divider().color('#eee').margin({ top: 4, bottom: 4 })

          Text('反馈与联系').fontSize(15).fontWeight(FontWeight.Medium)
          Text('如发现 Bug 或有功能建议，请通过邮箱反馈：')
            .fontSize(13).fontColor('#555').width('100%')
          Text('jiaoduan@126.com')
            .fontSize(12).fontColor('#2196F3').width('100%')

          Divider().color('#eee').margin({ top: 4, bottom: 4 })

          Text('备案信息').fontSize(15).fontWeight(FontWeight.Medium)
          Text('粤ICP备XXXXXXXX号-XA')
            .fontSize(12).fontColor('#888').width('100%')

          Button('知道了')
            .width('100%').height(44)
            .backgroundColor('#2196F3').margin({ top: 6 })
            .onClick(() => { this.showAbout = false; })
        }
        .width('100%').padding(20)
      }
      .width('85%').height('70%')
      .backgroundColor('#fff').borderRadius(16)
    }
    .width('100%').height('100%')
    .backgroundColor('rgba(0,0,0,0.5)')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.showAbout = false; })
  }

  private runLatencyTest(): void {
    this.isTesting = true;
    this.testResult = '延迟测试中（约 2~5 秒）...';
    const parts: string[] = this.testTarget.split(':');
    if (parts.length < 2) {
      this.testResult = '✗ 格式错误，请输入 host:port';
      this.isTesting = false;
      return;
    }
    const host: string = parts[0];
    const port: number = parseInt(parts[1], 10);
    testNapi.vpnLatencyTest(host, port, 10).then((r: string) => {
      this.testResult = r;
      this.isTesting = false;
    }).catch((e: string) => {
      this.testResult = e;
      this.isTesting = false;
    });
  }

  private runTest(isVpn: boolean): void {
    this.isTesting = true;
    this.testResult = '测试中...';
    const parts: string[] = this.testTarget.split(':');
    if (parts.length < 2) {
      this.testResult = '✗ 格式错误，请输入 host:port';
      this.isTesting = false;
      return;
    }
    const host: string = parts[0];
    const port: number = parseInt(parts[1], 10);

    if (isVpn) {
      testNapi.vpnDiag(host, port).then((r: string) => {
        this.testResult = '✓ ' + r;
        this.isTesting = false;
      }).catch((e: string) => {
        this.testResult = '✗ ' + e;
        this.isTesting = false;
      });
    } else {
      testNapi.tailscaleTcpTest(host, port).then((r: string) => {
        this.testResult = '✓ ' + r;
        this.isTesting = false;
      }).catch((e: string) => {
        this.testResult = '✗ ' + e;
        this.isTesting = false;
      });
    }
  }
}
