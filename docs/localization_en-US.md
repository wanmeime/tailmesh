# TailMesh - English Localization (en-US)

## App Name
TailMesh

## One-line Description
Tailscale-compatible client for HarmonyOS — connect your device to your tailnet

## Full Description

TailMesh is a HarmonyOS-native Tailscale protocol-compatible client.

- **Tailscale Network Compatible**: Use your existing Tailscale account's auth key to connect your phone or tablet to your tailnet
- **WireGuard-based Secure Mesh**: End-to-end encrypted peer-to-peer networking; traffic never passes through third-party intermediaries
- **Wizard-based Setup**: Quick device onboarding — no command line required
- **Real-time Connection Status**: Online device list at a glance
- **Keys Stored Locally**: All authentication keys are securely stored on-device; no privacy data uploaded to developer servers
- **Network Diagnostics**: Built-in connectivity testing tool for troubleshooting

### What This Means

- Your HarmonyOS phone can directly access remote servers, NAS, Raspberry Pi, and office computers via tailnet IP (100.x.x.x)
- Cross-network, cross-platform secure connectivity — one connection, global coverage
- End-to-end encryption via WireGuard protocol; traffic never passes through third-party intermediaries

### Key Features

- **Global VPN Tunnel**: Creates a system-wide tunnel via HarmonyOS VPN Extension API; all apps can access your tailnet devices
- **Full Tailscale Protocol Compatibility**: Connects to official Tailscale control plane (login.tailscale.com); uses your existing Tailscale account and tailnet
- **Device List**: View all online devices in your tailnet with their IP addresses
- **Latency Test**: Real-time VPN tunnel latency measurement
- **Diagnostic Logs**: Built-in Rust engine log viewer for troubleshooting

### Prerequisites

**Before using this app, you must have:**
1. **A Tailscale account**: Register at https://tailscale.com (free)
2. **An existing tailnet**: You have already installed and logged into Tailscale on another device and have a running tailnet
3. **An Auth Key**: A device access key generated from Tailscale admin console

### How to Use

**Step 1: Generate an Auth Key**
1. Open Tailscale admin console: https://login.tailscale.com/admin/machines
2. Click "Generate auth key" in the top-right corner
3. Select "Reusable" (for repeated use) or one-time use
4. Click "Generate key" and copy the generated key (starts with tskey-)

**Step 2: Connect in TailMesh**
1. Open the TailMesh app
2. In the "Server Address" field, enter Tailscale control server address (default: login.tailscale.com)
3. In the "Auth Key" field, paste the key from Step 1
4. Tap "Connect"
5. Wait for connection established (typically 5-15 seconds)

**Step 3: Verify Connection**
1. After connection, view all online devices in your tailnet in the app's device list
2. In Tailscale admin console on another device, your HarmonyOS device will appear in the device list
3. Now you can access other devices via tailnet IP (100.x.x.x) from your HarmonyOS device

### Technical Notes

- **HarmonyOS Native**: ArkTS + Rust hybrid architecture; not an Android wrapper
- **Based on tailscale-rs**: Built from Tailscale's official Rust implementation; protocol compatibility guaranteed
- **System-level VPN Extension**: Implemented via HarmonyOS VPN ExtensionAbility; no root required
- **Open Source**: tailscale-rs (BSD-3-Clause license)

### Trademark & Copyright

- **"Tailscale"** is a registered trademark of Tailscale, Inc. This app is not affiliated with, endorsed by, or sponsored by Tailscale, Inc.
- TailMesh is an independently developed third-party client, built from Tailscale, Inc.'s open-source tailscale-rs project (BSD-3-Clause)
- TailMesh has no association with Tailscale official clients (Tailscale on iOS/Android/macOS/Windows/Linux)
- "WireGuard" is a registered trademark of Jason A. Donenfeld

### Target Users

- Users and developers building cross-platform interconnected networks with Tailscale
- Developers needing remote access to servers, NAS, and office intranets from HarmonyOS devices
- Technical users requiring secure VPN tunnels on HarmonyOS devices

### Notes

- Requires a valid Tailscale account and auth key (free registration at tailscale.com)
- Current version uses Tailscale's official DERP relay servers; latency depends on distance to the nearest DERP node
- Supports HarmonyOS 6.1.1 (API 24) and above

## Category
Tools > Network

## Keywords
Tailscale, VPN, HarmonyOS, WireGuard, tailnet, remote access, cross-platform, network security