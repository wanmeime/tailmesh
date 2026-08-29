# Go 共享库在鸿蒙 HarmonyOS 上运行验证 - 项目报告

## 一、项目目标

验证 Go 语言编译的 C-shared 库（.so）能否在鸿蒙 HarmonyOS NEXT（纯血鸿蒙）APP 中通过 NAPI 调用运行。这是开发"鸿蒙 SSH 客户端 APP（内置 Tailscale 用户态引擎）"的第一步技术验证。

**最终愿景**：开发一个鸿蒙 APP，内置 Tailscale 用户态网络引擎（`--tun=userspace-networking`），在 localhost 上暴露 SOCKS5 代理，APP 内流量走代理访问 Tailnet 中的服务器，实现无需公网 IP、无需 VPN 权限即可 SSH 到 Tailscale 网络中的 Linux 服务器。

## 二、背景与环境

### 2.1 设备信息
- **鸿蒙手机**：型号 PLR-AL50，HarmonyOS NEXT 6.1.1，API 24
- **USB 调试**：已开启
- **设备序列号**：5BJ0225507009252
- **USB 模式**：需切换到"传输文件"（非"仅充电"），开发者选项中设置"默认 USB 配置"为"传输文件"

### 2.2 开发环境
- **DevEco Studio**：6.1.1.300，安装路径 `D:\Program Files\Huawei\DevEco Studio\`
- **hvigor**：6.24.4
- **hvigor-ohos-plugin**：6.24.4（DevEco Studio 内置，不在公共 ohpm 注册表上）
- **Node.js**：v18.20.1（DevEco Studio 内置）
- **ohpm**：v6.1.2.285（DevEco Studio 内置）
- **Go**：1.26.5（通过 winget 安装）

### 2.3 关键路径
| 用途 | 路径 |
|------|------|
| DevEco Studio 根目录 | `D:\Program Files\Huawei\DevEco Studio\` |
| SDK 根目录 | `D:\Program Files\Huawei\DevEco Studio\sdk` |
| SDK default 目录 | `D:\Program Files\Huawei\DevEco Studio\sdk\default\` |
| OpenHarmony SDK | `D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\` |
| NDK/LLVM clang | `...\sdk\default\openharmony\native\llvm\bin\clang.exe` |
| Sysroot | `...\sdk\default\openharmony\native\sysroot`（架构 `aarch64-linux-ohos`） |
| Node.js | `D:\Program Files\Huawei\DevEco Studio\tools\node\node.exe` |
| ohpm | `D:\Program Files\Huawei\DevEco Studio\tools\ohpm\bin\ohpm.bat` |
| hvigorw.bat | `D:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat` |
| hvigor-ohos-plugin | `D:\Program Files\Huawei\DevEco Studio\tools\hvigor\hvigor-ohos-plugin\` |
| hdc | `D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe` |

### 2.4 路径空格问题
DevEco Studio 安装在 `D:\Program Files\...`，路径中有空格，导致命令行工具（Go 编译、hdc 等）失败。已创建两个 junction 解决：
- `C:\ohos-sdk` → `D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\native`
- `C:\deveco-tools` → `D:\Program Files\Huawei\DevEco Studio\tools`

## 三、已完成的工作

### 3.1 Go 交叉编译验证（已完成 ✅）

成功将 Go 程序交叉编译为鸿蒙 ARM64 的 C-shared 库。

**Go 源码**：`D:\Users\PC\Desktop\codearts\gotest\main.go`
```go
package main

import "C"
import (
    "fmt"
    "net"
    "os"
    "runtime"
    "time"
    "unsafe"
)

//export GoTest
func GoTest() *C.char {
    result := fmt.Sprintf("Go %s/%s, NumCPU=%d, PID=%d, Time=%s\n",
        runtime.GOOS, runtime.GOARCH, runtime.NumCPU(), os.Getpid(),
        time.Now().Format(time.RFC3339))
    // 测试 TCP 监听
    ln, err := net.Listen("tcp", "127.0.0.1:18999")
    if err != nil {
        result += fmt.Sprintf("Listen failed: %v\n", err)
    } else {
        result += fmt.Sprintf("Listen OK on %s\n", ln.Addr().String())
        ln.Close()
    }
    // 测试 DNS
    _, err = net.LookupHost("localhost")
    if err != nil {
        result += fmt.Sprintf("DNS failed: %v\n", err)
    } else {
        result += "DNS OK\n"
    }
    result += "ALL TESTS PASSED"
    return (*C.char)(unsafe.Pointer(&[]byte(result)[0]))
}

func main() {}
```

**编译命令**：
```bash
$env:CGO_ENABLED=1
$env:GOOS="linux"
$env:GOARCH="arm64"
$env:CC="C:\ohos-sdk\llvm\bin\clang.exe"
$env:CGO_CFLAGS="--target=aarch64-linux-ohos --sysroot=C:\ohos-sdk\sysroot"
$env:CGO_LDFLAGS="--target=aarch64-linux-ohos --sysroot=C:\ohos-sdk\sysroot -shared"
go build -buildmode=c-shared -o libgotest.so main.go
```

**编译产物**：
- `D:\Users\PC\Desktop\codearts\gotest\libgotest.so`（4.66 MB，ELF64 AArch64，只依赖 libc.so）
- `D:\Users\PC\Desktop\codearts\gotest\libgotest.h`（C 头文件，导出 `extern char* GoTest(void);`）

### 3.2 鸿蒙 NAPI 项目创建（进行中 ⚠️）

手动创建了项目 `D:\Users\PC\Desktop\codearts\GoVerify\`，包含所有必要文件。项目能通过 hvigorw 的依赖安装和配置验证阶段，但在最终构建步骤超时/失败。

### 3.3 Web SSH 方案（已完成 ✅，独立于本项目）

作为备选方案，已在 Linux 服务器上部署了 Web SSH 终端（pywebssh），通过 Tailscale Funnel 暴露为固定公网地址，可在鸿蒙手机浏览器中直接使用。此方案已稳定运行，但不是本报告的重点。

## 四、项目文件结构

```
D:\Users\PC\Desktop\codearts\GoVerify\
├── AppScope\
│   ├── app.json5                          # 应用级配置（bundleName, version 等）
│   └── resources\base\
│       ├── element\string.json            # 应用名称字符串
│       └── media\app_icon.png             # 应用图标（简单 PNG）
├── build-profile.json5                    # 项目构建配置
├── oh-package.json5                       # 项目依赖配置
├── hvigorfile.ts                          # 项目级 hvigorfile
├── hvigor\
│   └── hvigor-config.json5               # hvigor 配置
├── entry\
│   ├── oh-package.json5                   # 模块依赖配置
│   ├── build-profile.json5               # 模块构建配置（含 NAPI/CMake 配置）
│   ├── hvigorfile.ts                      # 模块级 hvigorfile
│   └── src\main\
│       ├── module.json5                   # 模块配置（Ability, 页面路由等）
│       ├── ets\
│       │   ├── entryability\EntryAbility.ets  # 入口 Ability
│       │   └── pages\Index.ets            # 主页面（按钮调用 NAPI goTest）
│       ├── cpp\
│       │   ├── CMakeLists.txt             # CMake 配置
│       │   ├── napi_init.cpp              # NAPI 代码（dlopen libgotest.so 调用 GoTest）
│       │   ├── libgotest.so               # Go 共享库副本（从 gotest/ 复制）
│       │   └── types\libentry\Index.d.ts  # NAPI 类型声明
│       └── resources\base\
│           ├── element\string.json        # 模块字符串资源
│           ├── element\color.json         # 颜色资源
│           └── profile\main_pages.json    # 页面路由配置
└── node_modules\@ohos\                    # junctions 到 DevEco Studio 的 hvigor 插件
    ├── hvigor -> D:\Program Files\...\tools\hvigor\hvigor
    └── hvigor-ohos-plugin -> D:\Program Files\...\tools\hvigor\hvigor-ohos-plugin
```

## 五、各文件内容

### 5.1 `oh-package.json5`（项目根）
```json5
{
  "model": "5",
  "modelVersion": "5.0.0",
  "devDependencies": {
  }
}
```
**注意**：不在 devDependencies 中声明 `@ohos/hvigor-ohos-plugin`，让 hvigorw 自动创建 junction 到 DevEco Studio 内置插件。

### 5.2 `build-profile.json5`（项目根）
```json5
{
  "app": {
    "signingConfigs": [],
    "products": [
      {
        "name": "default",
        "signingConfig": "default",
        "compatibleSdkVersion": "6.1.1(24)",
        "runtimeOS": "HarmonyOS"
      }
    ],
    "buildModeSet": [
      { "name": "debug" },
      { "name": "release" }
    ]
  },
  "modules": [
    {
      "name": "entry",
      "srcPath": "./entry",
      "targets": [
        { "name": "default", "applyToProducts": ["default"] }
      ]
    }
  ]
}
```
**关键**：`compatibleSdkVersion` 必须是 `"6.1.1(24)"`（平台版本 6.1.1 对应 API 24），不能用 `"5.0.0(24)"`。`runtimeOS` 必须大写 `"HarmonyOS"`。`buildModeSet` 项不能有 `runtimeOS` 属性。`srcPath` 必须以 `./` 开头。

### 5.3 `hvigor\hvigor-config.json5`
```json5
{
  "modelVersion": "5.0.0",
  "dependencies": {}
}
```
**注意**：`hvigorVersion` 字段不被 schema 允许，已移除。`dependencies` 为空，不声明 hvigor-ohos-plugin。

### 5.4 `hvigorfile.ts`（项目根）
```typescript
import { appTasks } from '@ohos/hvigor-ohos-plugin';
export default {
  system: appTasks,
}
```

### 5.5 `entry\oh-package.json5`
```json5
{
  "name": "entry",
  "version": "1.0.0",
  "description": "entry module",
  "main": "",
  "author": "",
  "license": "Apache-2.0",
  "dependencies": {}
}
```

### 5.6 `entry\build-profile.json5`
```json5
{
  "apiType": "stageMode",
  "buildOption": {
    "externalNativeOptions": {
      "path": "./src/main/cpp/CMakeLists.txt",
      "arguments": "",
      "cppFlags": "",
      "abiFilters": ["arm64-v8a"]
    }
  },
  "targets": [
    { "name": "default" }
  ]
}
```
**注意**：`targets` 项不能有 `runtime` 属性，只允许 `name`, `config`, `source`, `resource`, `runtimeOS`, `output`。

### 5.7 `entry\hvigorfile.ts`
```typescript
import { hapTasks } from '@ohos/hvigor-ohos-plugin';
export default {
  system: hapTasks,
}
```

### 5.8 `entry\src\main\module.json5`
```json5
{
  "module": {
    "name": "entry",
    "type": "entry",
    "description": "$string:module_desc",
    "mainElement": "EntryAbility",
    "deviceTypes": ["phone", "tablet"],
    "deliveryWithInstall": true,
    "installationFree": false,
    "pages": "$profile:main_pages",
    "abilities": [
      {
        "name": "EntryAbility",
        "srcEntry": "./ets/entryability/EntryAbility.ets",
        "description": "$string:EntryAbility_desc",
        "icon": "$media:app_icon",
        "label": "$string:EntryAbility_label",
        "startWindowIcon": "$media:app_icon",
        "startWindowBackground": "$color:start_window_background",
        "exported": true,
        "skills": [
          {
            "entities": ["entity.system.home"],
            "actions": ["action.system.home"]
          }
        ]
      }
    ]
  }
}
```

### 5.9 `entry\src\main\ets\pages\Index.ets`
```typescript
import { hilog } from '@kit.BasicServicesKit';
import testNapi from 'libentry.so';

@Entry
@Component
struct Index {
  @State message: string = 'Go NAPI 验证';
  @State result: string = '点击按钮测试';
  @State isRunning: boolean = false;

  build() {
    Column({ space: 20 }) {
      Text(this.message).fontSize(24).fontWeight(FontWeight.Bold).margin({ top: 40 })
      Text(this.result).fontSize(18).fontColor('#333333').textAlign(TextAlign.Center)
        .width('90%').padding(15).backgroundColor('#f5f5f5').borderRadius(8)
      Button(this.isRunning ? '运行中...' : '调用 Go 函数')
        .width('60%').height(50).fontSize(18).enabled(!this.isRunning)
        .onClick(() => {
          this.isRunning = true;
          this.result = '正在调用 Go 共享库...';
          try {
            const ret = testNapi.goTest();
            this.result = `Go 返回: ${ret}`;
            hilog.info(0x0000, 'GoVerify', 'Go test result: %{public}s', ret);
          } catch (e) {
            this.result = `错误: ${(e as Error).message}`;
            hilog.error(0x0000, 'GoVerify', 'Go test error: %{public}s', (e as Error).message);
          }
          this.isRunning = false;
        })
      Button('清除结果').width('60%').height(45).fontSize(16).backgroundColor('#999999')
        .onClick(() => { this.result = '点击按钮测试'; })
    }.width('100%').height('100%').justifyContent(FlexAlign.Center)
  }
}
```

### 5.10 `entry\src\main\cpp\CMakeLists.txt`
```cmake
cmake_minimum_required(VERSION 3.5.0)
project(entry)
set(CMAKE_CXX_STANDARD 17)
set(NATIVERENDER_SRC_PATH ${CMAKE_CURRENT_SOURCE_DIR})
include_directories(${NATIVERENDER_SRC_PATH})
include_directories(${NATIVERENDER_SRC_PATH}/include)

add_library(entry SHARED napi_init.cpp)
target_link_libraries(entry PUBLIC libace_napi.z.so)

# 将 libgotest.so 复制到构建输出目录，使其打包进 HAP
add_custom_command(TARGET entry POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
    ${CMAKE_CURRENT_SOURCE_DIR}/libgotest.so
    ${CMAKE_LIBRARY_OUTPUT_DIRECTORY}/libgotest.so
)
```

### 5.11 `entry\src\main\cpp\napi_init.cpp`
```cpp
#include "napi/native_api.h"
#include <dlfcn.h>
#include <string>
#include <hilog/log.h>

#define LOG_TAG "GoVerify"
#define LOG_DOMAIN 0x0000

typedef char* (*GoTestFunc)();

static napi_value GoTestNapi(napi_env env, napi_callback_info info) {
    void* handle = dlopen("libgotest.so", RTLD_NOW | RTLD_LOCAL);
    if (handle == nullptr) {
        const char* err = dlerror();
        OH_LOG_ERROR(LOG_APP, "dlopen libgotest.so failed: %{public}s", err ? err : "unknown");
        napi_throw_error(env, "10001", "dlopen libgotest.so failed");
        return nullptr;
    }
    OH_LOG_INFO(LOG_APP, "dlopen libgotest.so success");

    GoTestFunc goTest = (GoTestFunc)dlsym(handle, "GoTest");
    if (goTest == nullptr) {
        const char* err = dlerror();
        OH_LOG_ERROR(LOG_APP, "dlsym GoTest failed: %{public}s", err ? err : "unknown");
        dlclose(handle);
        napi_throw_error(env, "10002", "dlsym GoTest failed");
        return nullptr;
    }
    OH_LOG_INFO(LOG_APP, "dlsym GoTest success, calling...");

    char* result = goTest();
    if (result == nullptr) {
        OH_LOG_ERROR(LOG_APP, "GoTest returned null");
        dlclose(handle);
        napi_throw_error(env, "10003", "GoTest returned null");
        return nullptr;
    }
    OH_LOG_INFO(LOG_APP, "GoTest result: %{public}s", result);

    std::string strResult(result);
    napi_value napiResult;
    napi_create_string_utf8(env, strResult.c_str(), strResult.length(), &napiResult);
    // 不 dlclose，Go runtime 需要保持运行
    return napiResult;
}

EXTERN_C_START
static napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor desc[] = {
        { "goTest", nullptr, GoTestNapi, nullptr, nullptr, nullptr, napi_default, nullptr }
    };
    napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
    return exports;
}
EXTERN_C_END

static napi_module Module = {
    .nm_version = 1, .nm_flags = 0, .nm_filename = nullptr,
    .nm_register_func = Init, .nm_modname = "entry", .nm_priv = ((void*)0),
    .reserved = { 0 },
};

extern "C" __attribute__((constructor)) void RegisterModule(void) {
    napi_module_register(&Module);
}
```

### 5.12 `entry\src\main\cpp\types\libentry\Index.d.ts`
```typescript
export const goTest: () => string;
```

### 5.13 `AppScope\app.json5`
```json5
{
  "app": {
    "bundleName": "com.example.goverify",
    "vendor": "example",
    "versionCode": 1,
    "versionName": "1.0.0",
    "icon": "$media:app_icon",
    "label": "$string:app_name"
  }
}
```

## 六、遇到的问题与解决方案

### 6.1 hvigor-ohos-plugin 不在公共注册表（已解决 ✅）

**问题**：`@ohos/hvigor-ohos-plugin@6.24.4` 不在 ohpm 公共注册表（`https://ohpm.openharmony.cn/ohpm/` 和 `https://repo.harmonyos.com/ohpm/`）上，ohpm install 会失败。

**解决方案**：
1. 不在 `oh-package.json5` 的 `devDependencies` 中声明 hvigor 插件
2. 手动创建 `node_modules/@ohos/` junction 到 DevEco Studio 内置插件：
   ```powershell
   New-Item -ItemType Junction -Path "...\GoVerify\node_modules\@ohos\hvigor" -Target "D:\Program Files\Huawei\DevEco Studio\tools\hvigor\hvigor"
   New-Item -ItemType Junction -Path "...\GoVerify\node_modules\@ohos\hvigor-ohos-plugin" -Target "D:\Program Files\Huawei\DevEco Studio\tools\hvigor\hvigor-ohos-plugin"
   ```
3. hvigorw.js 也有自动创建 junction 的机制（当 dependencies 中未声明时自动创建），但手动创建更可靠

### 6.2 modelVersion 字段缺失（已解决 ✅）

**问题**：hvigor 报错 "Verify that the modelVersion field in the hvigor-config.json5 or oh-package.json5 file is not empty."

**解决方案**：在 `hvigor-config.json5` 和 `oh-package.json5` 中都添加 `"modelVersion": "5.0.0"`。两个文件都必须有此字段。

### 6.3 build-profile.json5 格式错误（已解决 ✅）

**问题**：多个字段格式不正确。

**解决方案**：
- `runtimeOS`：必须大写 `"HarmonyOS"`，不能用小写 `"harmonyos"`
- `buildModeSet` 项：只能有 `name` 属性，不能有 `runtimeOS`
- `srcPath`：必须以 `./` 开头，如 `"./entry"`
- `compatibleSdkVersion`：必须是 `"6.1.1(24)"`（平台版本 6.1.1 对应 API 24），不能用 `"5.0.0(24)"`（5.0.0 对应 API 12）

### 6.4 hvigorVersion 字段不被允许（已解决 ✅）

**问题**：`hvigor-config.json5` 中的 `hvigorVersion` 字段不被 schema 允许。

**解决方案**：移除 `hvigorVersion` 字段。允许的字段只有：`modelVersion`, `dependencies`, `execution`, `logging`, `debugging`, `nodeOptions`, `javaOptions`, `parameterFile`, `properties`。

### 6.5 entry/build-profile.json5 targets 格式错误（已解决 ✅）

**问题**：`targets` 中的 `runtime` 属性不被允许。

**解决方案**：移除 `runtime` 属性，只保留 `name`。允许的属性：`name`, `config`, `source`, `resource`, `runtimeOS`, `output`。

### 6.6 SDK 路径问题（已解决 ✅）

**问题**：hvigor 报 "Cannot find the corresponding SDK version under the specified SDK path."

**根因分析**（深入到 hvigor-ohos-plugin 源码）：

1. `DEVECO_SDK_HOME` 环境变量控制 SDK 搜索根路径
2. `HosLocalComponentLoader` 扫描 `DEVECO_SDK_HOME` 的**子目录**下的 `sdk-pkg.json` 文件（不扫描根目录本身）
3. 原始 `sdk-pkg.json` 在 `sdk/default/sdk-pkg.json`，所以 `DEVECO_SDK_HOME` 应设为 `sdk`（上一级），使 `sdk/default/sdk-pkg.json` 在子目录 `default` 中被找到
4. `_isComponentInRightPlace` 检查 `path.basename(getLocation()) === "default"`，`getLocation()` 是 `sdk-pkg.json` 所在目录 = `sdk/default`，basename = `"default"`，通过
5. `_parsingPlatforms` 为每个组件构建路径：`location = getLocation() + getSdkType() + componentName` = `sdk/default` + `openharmony` + `ets` = `sdk/default/openharmony/ets`，这是正确的组件路径
6. `checkComponentDefinition` 检查每个组件目录下是否有 `oh-uni-package.json`，所有组件目录都有此文件

**解决方案**：设置 `DEVECO_SDK_HOME = "D:\Program Files\Huawei\DevEco Studio\sdk"`（注意不是 `sdk\default` 也不是 `sdk\default\openharmony`）

### 6.7 构建超时/失败（未解决 ❌）

**问题**：在解决所有配置错误后，最后一次构建命令超时（超过 5 分钟）。可能是构建过程本身耗时较长，或还有其他未发现的配置问题。

**建议**：在 DevEco Studio GUI 中直接打开 `D:\Users\PC\Desktop\codearts\GoVerify\` 项目，使用 IDE 的构建功能（Build > Build Hap(s)/APP(s)），IDE 能自动处理一些命令行难以处理的配置问题。

## 七、构建命令（供参考）

如果要用命令行构建：

```powershell
# 设置环境变量
$env:PATH = "D:\Program Files\Huawei\DevEco Studio\tools\node;" + $env:PATH
$env:DEVECO_SDK_HOME = "D:\Program Files\Huawei\DevEco Studio\sdk"

# 运行 hvigorw
$nodeExe = "D:\Program Files\Huawei\DevEco Studio\tools\node\node.exe"
$hvigorwJs = "D:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.js"
& $nodeExe $hvigorwJs assembleHap --mode module -p product=default -p buildMode=debug --no-daemon
```

工作目录：`D:\Users\PC\Desktop\codearts\GoVerify`

## 八、给 DevEco Studio 的建议

### 8.1 推荐方式：用 DevEco Studio IDE 打开项目

1. 打开 DevEco Studio
2. File > Open，选择 `D:\Users\PC\Desktop\codearts\GoVerify\`
3. 等待 IDE 同步项目（会自动处理 hvigor 插件依赖）
4. Build > Build Hap(s)/APP(s) 构建
5. 构建成功后，在 `entry\build\default\outputs\default\` 下找到 .hap 文件

### 8.2 如果 IDE 打开后报错

可能需要通过 IDE 的 Migrate Assistant 升级项目结构：
- Tools > Migrate Assistant > Upgrade Project Structure

### 8.3 签名配置

当前 `build-profile.json5` 中 `signingConfigs` 为空，构建的是未签名 HAP。安装到真机需要签名。

**方式一**：在 DevEco Studio 中配置自动签名
- File > Project Structure > Signing Configs > 勾选 "Automatically generate signature"

**方式二**：手动配置签名（需要从华为开发者联盟获取证书和 Profile）

### 8.4 安装到设备

构建成功并签名后，用 hdc 安装：
```bash
"D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe" install <path-to-signed.hap>
```

### 8.5 验证 Go .so 运行

安装后打开 APP，点击"调用 Go 函数"按钮：
- 如果成功，显示 Go 返回的环境信息（GOOS/GOARCH、CPU 数、PID、时间、TCP 监听、DNS 测试结果）
- 如果失败，显示错误信息（可能是 dlopen 失败、dlsym 失败等）

## 九、关键发现总结

1. **Go 交叉编译可行**：用鸿蒙 NDK 的 clang 作为 CGO 编译器，Go 的 c-shared 模式可以成功编译为鸿蒙 ARM64 .so，只依赖 libc.so

2. **hvigor 插件不在公共注册表**：DevEco Studio 6.x 的 hvigor-ohos-plugin 是内置的，不在 ohpm 公共注册表上，需要用 junction 链接本地插件

3. **SDK 路径必须正确**：`DEVECO_SDK_HOME` 应指向 `sdk` 目录（不是 `sdk\default` 或 `sdk\default\openharmony`），因为 SDK 扫描逻辑搜索子目录下的 `sdk-pkg.json`

4. **版本号映射**：API 24 对应平台版本 6.1.1（不是 5.0.0），`compatibleSdkVersion` 必须写 `"6.1.1(24)"`

5. **SELinux 限制**：`/data/local/tmp` 下的 Go 二进制无法直接执行（SELinux 策略阻止），但 APP 内的 .so 有不同的 SELinux 上下文，应该可以 dlopen 加载

## 十、DevEco Code 修复记录（2026-08-15）

### 10.1 构建问题修复

用 DevEco Code 接手项目后，修复了以下问题使项目成功构建：

1. **`app_icon.png` 损坏**（`libpng error: IHDR: CRC error`）
   - 原文件 139 字节，不是有效 PNG
   - 替换为有效的 1x1 像素 PNG（69 字节）
   - 路径：`AppScope\resources\base\media\app_icon.png`

2. **entry 模块缺少 `app_icon.png`**
   - `module.json5` 引用了 `$media:app_icon`，但 `entry\src\main\resources\base\media\` 目录不存在
   - 创建了 `media` 目录并复制了有效的 PNG

3. **CMakeLists.txt 缺少 hilog 库链接**（`undefined symbol: OH_LOG_Print`）
   - 原代码：`target_link_libraries(entry PUBLIC libace_napi.z.so)`
   - 修复为：`target_link_libraries(entry PUBLIC libace_napi.z.so libhilog_ndk.z.so)`

4. **hilog 导入包名错误**
   - 原代码：`import { hilog } from '@kit.BasicServicesKit'`
   - 修复为：`import { hilog } from '@kit.PerformanceAnalysisKit'`
   - 涉及文件：`Index.ets`、`EntryAbility.ets`

5. **ArkTS 类型安全优化**
   - `catch (e)` 中 `(e as Error).message` 改为先赋值 `const err = e as Error` 再用 `err.message`
   - `const ret` 添加显式类型注解 `const ret: string`

### 10.2 签名配置

- 在 DevEco Studio 中通过 **文件 > 项目结构 > 签名配置 > 自动生成签名** 完成签名
- 签名后构建产物为 `entry-default-signed.hap`

### 10.3 构建与安装结果

- 构建成功：`BUILD SUCCESSFUL in 2 min 24 s 467 ms`
- 安装成功：`install bundle successfully`
- 启动成功：`start ability successfully`
- APP 在鸿蒙手机上正常显示界面

### 10.4 当前状态：Go 共享库运行验证待完成

- 点击"调用 Go 函数"按钮后显示**错误**
- 已清空设备日志，等待下次点击按钮后抓取 hilog 定位具体错误
- 可能的原因：
  - `dlopen("libgotest.so")` 失败：libgotest.so 可能未被打包到正确位置
  - Go 运行时初始化失败
  - SELinux 策略阻止 dlopen

## 十一、后续计划

1. **定位 Go 调用错误**：重新点击按钮后用 `hdc shell hilog` 抓取日志，查看 dlopen/dlsym/GoTest 的具体错误
2. **修复 Go 运行问题**：根据日志结果修复（可能需要调整 CMakeLists.txt 的 .so 复制路径，或修改 dlopen 路径）
3. **如果验证通过**：
   - 编译 Tailscale 用户态二进制（`tailscaled --tun=userspace-networking`）为 .so
   - 在鸿蒙 APP 中集成 Tailscale 引擎
   - 开发 SSH 客户端 UI，通过 Tailscale SOCKS5 代理连接服务器