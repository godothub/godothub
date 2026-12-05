## GodotHub 发布流水线

在 **Actions → Build GodotHub → Run workflow** 中填写版本号，例如 `2.0.6`。流水线锁定启动时私有 `godothub/app` 的 `main` 提交，两个平台使用同一份源码，并按输入设置版本号。构建编号沿用客户端规则，`2.0.6` 对应 `20006`。

构建成功后，在运行页面的 **Artifacts** 下载产物。

- **macOS** 面向 Apple 芯片和 Intel 的 Universal DMG，已签名并通过 Apple 公证。
- **Android** 用于侧载的 arm64 Release APK，使用客户端的发布签名。

### 仓库 Secrets

在本仓库 **Settings → Secrets and variables → Actions** 配置以下值。

| 名称 | 内容 |
| --- | --- |
| `MY_KET` | 可读取 `godothub/app` 和 `abandoft/vaos` 的 GitHub 令牌。流水线也兼容已有的 `MY_KEY`。 |
| `MACOS_SIGNING_P12_BASE64` | Developer ID Application `.p12` 文件的 Base64 文本 |
| `MACOS_SIGNING_P12_PASSWORD` | 导出 `.p12` 时设置的密码 |
| `MACOS_NOTARY_APPLE_ID` | 用于公证的 Apple 账号 |
| `MACOS_NOTARY_APP_PASSWORD` | 用于公证的 Apple App 专用密码 |

Android 从私有客户端仓库读取已有签名配置。macOS 使用 GitHub 托管的 Xcode 27 runner 和临时钥匙串，团队 ID 为 `ZTKKUU3679`。

## Download  

<a href="https://apps.microsoft.com/detail/9pfnm10997dc?mode=direct">
	<img src="https://get.microsoft.com/images/en-us%20dark.svg" width="200"/>
</a>

## Screenshot  

### Create Project  

<p style="text-align: center;">
  <img src="./res/001.png" style="width: 80%;" />
</p>

### Search Plugins  

<p style="text-align: center;">
  <img src="./res/002.png" style="width: 80%;" />
</p>

### Install Engine  

<p style="text-align: center;">
  <img src="./res/003.png" style="width: 80%;" />
</p>
