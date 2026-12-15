# Flutter Android 客户端

本目录是 SMTC Phone Remote 的原生 Android 客户端，Dart 包名为 `smtc_remote`，Android 应用 ID 为 `com.daomi817.smtcremote`。

## 功能

- UDP 自动发现电脑并显示设备名，不展示或输入 IP。
- 6 位配对码、Bearer Token 鉴权和本地配对状态保存。
- 播放器切换、歌曲状态、播放/暂停、上一首、下一首。
- 点击顶部图标直接切换深色、浅色主题，主题选择持久化，不提供跟随系统。
- 遥控页采用固定顶部、滚动状态、固定底部控制布局，正确避让系统手势区。
- 系统状态栏/导航栏安全区、多尺寸滚动布局和放大字体适配。

仅支持 Android 7.0（API 24）及以上，目标 SDK 36。手机与电脑需在同一可互通局域网，当前不支持公网中继。

## 构建

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

输出：`build/app/outputs/flutter-apk/app-release.apk`。

正式发布 APK 和扫码下载地址见项目根目录 `README.md`。默认构建配置用于个人侧载与测试，上架前请配置独立发布签名。

## 测试范围

- UDP 协议校验、重复响应去重、超时与 Socket 资源释放。
- 首次配对页、设备名展示、地址不显示。
- 双主题图标切换、系统栏图标、主题持久化与旧“跟随系统”偏好迁移。
- 320 宽小屏、横屏、平板尺寸、大字体与底部导航安全区。
- HTTP 协议交互使用可注入客户端与 `MockClient`，测试不依赖本机服务端口。

详细使用、安全说明和第三方许可证见根目录 `README.md` 与 `LICENSE`。
