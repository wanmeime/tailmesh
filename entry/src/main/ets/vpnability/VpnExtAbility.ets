import VpnExtensionAbility from '@ohos.app.ability.VpnExtensionAbility';
import { vpnExtension } from '@kit.NetworkKit';
import { connection } from '@kit.NetworkKit';
import type Want from '@ohos.app.ability.Want';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import testNapi from 'libentry.so';

const TAG: string = 'VpnExtAbility';
const DOMAIN: number = 0x0000;

export default class VpnExtAbility extends VpnExtensionAbility {
  private vpnConn: vpnExtension.VpnConnection | null = null;
  private heartbeatTimer: number = -1;
  private connectedIp: string = '';

  // 把 VPN 连接状态写到共享文件，供 UI 进程轮询读取
  private writeVpnStatus(status: string, ip: string): void {
    try {
      const path = this.context.filesDir + '/ts_vpn_status.json';
      const content = JSON.stringify({ status: status, ip: ip, ts: Date.now() });
      const file = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, content);
      fs.closeSync(file.fd);
      hilog.info(DOMAIN, TAG, 'vpnStatus written: %{public}s', content);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'writeVpnStatus failed: %{public}s', JSON.stringify(e));
    }
  }

  // 心跳：每 5 秒刷新状态文件时间戳。若进程被杀（SIGKILL）心跳停止，
  // UI 检测到时间戳过期即可判定扩展已死，避免显示虚假的"已连接"。
  private startHeartbeat(): void {
    this.stopHeartbeat();
    this.heartbeatTimer = setInterval(() => {
      this.writeVpnStatus('connected', this.connectedIp);
    }, 5000);
  }

  private stopHeartbeat(): void {
    if (this.heartbeatTimer !== -1) {
      clearInterval(this.heartbeatTimer);
      this.heartbeatTimer = -1;
    }
  }

  onCreate(want: Want): void {
    hilog.info(DOMAIN, TAG, 'onCreate called');

    // 从 want 参数获取 controlUrl、authKey、keyFilePath
    const params = want.parameters as Record<string, string>;
    const controlUrl: string = params?.controlUrl ?? '';
    const authKey: string = params?.authKey ?? '';
    const keyFilePath: string = params?.keyFilePath ?? '';
    hilog.info(DOMAIN, TAG, 'controlUrl=%{public}s keyFilePath=%{public}s', controlUrl, keyFilePath);

    // 设置 filesDir
    const filesDir = this.context.filesDir;
    testNapi.setFilesDir(filesDir);
    hilog.info(DOMAIN, TAG, 'filesDir=%{public}s', filesDir);

    // 报告"启动中"状态
    this.writeVpnStatus('starting', '');

    // 在 VPN 扩展进程中初始化 Tailscale
    const effectiveKeyPath = keyFilePath.length > 0 ? keyFilePath : filesDir + '/tsrs_keys.json';
    hilog.info(DOMAIN, TAG, 'Initializing Tailscale with keyPath=%{public}s', effectiveKeyPath);

    testNapi.tailscaleInit(controlUrl, authKey, effectiveKeyPath).then((ip: string) => {
      hilog.info(DOMAIN, TAG, 'Tailscale connected! tailnet IP = %{public}s', ip);
      this.connectedIp = ip;
      this.writeVpnStatus('connected', ip);
      // 注意：心跳在 TUN 桥接成功后才启动（见 createVpnAndBridge），
      // 否则 TUN 创建失败时心跳仍在刷新 connected 状态，UI 显示虚假的"已连接"。
      this.createVpnAndBridge(ip);
    }).catch((err: string) => {
      hilog.error(DOMAIN, TAG, 'Tailscale init FAILED: %{public}s', err);
      // 上报 error 后 UI 侧会解除 vpnRunning 死锁；扩展进程生命周期由系统管理
      this.writeVpnStatus('error', '');
      this.stopHeartbeat();
    });
  }

  // 统一的失败处理：停心跳 + 上报 error + 销毁 VPN 连接
  private failVpn(msg: string): void {
    hilog.error(DOMAIN, TAG, '%{public}s', msg);
    this.stopHeartbeat();
    this.writeVpnStatus('error', '');
    if (this.vpnConn) {
      this.vpnConn.destroy().catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'VPN destroy failed in failVpn: %{public}s', JSON.stringify(err));
      });
    }
  }

  private createVpnAndBridge(tailnetIp: string): void {
    hilog.info(DOMAIN, TAG, 'createVpnAndBridge: tailnetIp=%{public}s', tailnetIp);

    this.vpnConn = vpnExtension.createVpnConnection(this.context);

    // VPN 接口地址
    const vpnAddress: connection.NetAddress = {
      address: tailnetIp,
      family: 1,
      port: 0
    };
    const vpnLinkAddress: connection.LinkAddress = {
      address: vpnAddress,
      prefixLength: 32
    };

    // 路由：100.0.0.0/8 → VPN
    const destAddress: connection.NetAddress = {
      address: '100.0.0.0',
      family: 1,
      port: 0
    };
    const destLinkAddress: connection.LinkAddress = {
      address: destAddress,
      prefixLength: 8
    };
    const gateway: connection.NetAddress = {
      address: tailnetIp,
      family: 1,
      port: 0
    };
    const route: connection.RouteInfo = {
      interface: '',
      destination: destLinkAddress,
      gateway: gateway,
      hasGateway: true,
      isDefaultRoute: false
    };

    const config: vpnExtension.VpnConfig = {
      addresses: [vpnLinkAddress],
      routes: [route],
      dnsAddresses: ['100.100.100.100'],
      mtu: 1280,
      isIPv4Accepted: true,
      isBlocking: true
    };

    hilog.info(DOMAIN, TAG, 'Calling vpnConn.create()...');

    this.vpnConn.create(config).then((fd: number) => {
      hilog.info(DOMAIN, TAG, 'VPN CREATED! TUN fd = %{public}d', fd);
      hilog.info(DOMAIN, TAG, 'Calling vpnBridge(fd)...');

      testNapi.vpnBridge(fd).then((result: number) => {
        hilog.info(DOMAIN, TAG, 'vpnBridge result = %{public}d', result);
        if (result !== 0) {
          this.failVpn('VPN bridge FAILED, destroying VPN');
          return;
        }
        // TUN 桥接成功，才开始心跳上报"已连接"
        this.startHeartbeat();
      }).catch((err: BusinessError) => {
        this.failVpn('vpnBridge exception: ' + JSON.stringify(err));
      });
    }).catch((err: BusinessError) => {
      this.failVpn('VPN create FAILED: code=' + err.code + ' msg=' + err.message);
    });
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onDestroy called');
    this.stopHeartbeat();
    this.writeVpnStatus('stopped', '');
    if (this.vpnConn) {
      this.vpnConn.destroy().then(() => {
        hilog.info(DOMAIN, TAG, 'VPN destroyed OK');
        testNapi.tailscaleDeinit();
      }).catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'VPN destroy failed: %{public}s', JSON.stringify(err));
      });
    } else {
      testNapi.tailscaleDeinit();
    }
  }
}
