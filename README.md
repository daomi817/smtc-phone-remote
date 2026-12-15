# SMTC Phone Remote · 音乐遥控器

用手机遥控 Windows 电脑上的 **酷狗音乐、QQ 音乐和网易云音乐**，支持播放/暂停、上一首、下一首。

电脑端使用 Python 与 Windows SMTC（系统媒体传输控制），手机端提供原生 Flutter Android App 和浏览器页面。项目不依赖 WebView，不需要安装 Node.js。

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Android-7.0%2B-brightgreen.svg)](#android-安装)

## 功能

- 按设备名自动发现电脑，App 不展示、也不要求输入电脑 IP。
- 6 位配对码配对，后续请求使用随机 Bearer Token。
- 显示歌曲、歌手、播放器和播放状态，可切换控制目标。
- 深色、浅色、跟随系统三种主题，选择会保存在手机本地。
- 适配系统状态栏、导航栏、小屏、横屏、大屏和字体缩放。
- SMTC 不可用时，可手动切换到 Windows 媒体键兜底模式。
- 双击 `start.bat` 启动，不包含开机自启。

> 当前手机安装包**仅支持 Android 7.0 及以上**。手机和电脑需处于同一可互通的局域网；当前版本不提供公网中继。

## Android 安装

1. 下载 [Android APK](https://github.com/daomi817/smtc-phone-remote/releases/latest/download/smtc-remote-1.3.0.apk)。
2. 在手机上允许浏览器或文件管理器“安装未知应用”，然后安装 APK。
3. 也可用手机扫描下方二维码打开同一个下载地址。

![Android 下载二维码](docs/images/android-download-qr.png)

这是侧载 APK，不经过应用商店。Android 可能显示安装来源提示；请只从本项目 GitHub Release 下载。应用 ID 为 `com.daomi817.smtcremote`。

## 快速开始

### 1. 启动电脑端

要求：Windows 10 1809 或更新版本、Python 3.11–3.13。

```powershell
git clone https://github.com/daomi817/smtc-phone-remote.git
cd smtc-phone-remote
```

双击 `start.bat`。首次运行会创建 `.venv` 并安装 `requirements.txt` 中的依赖，之后保持控制台窗口开启。

也可以手动执行：

```powershell
py -3 -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements.txt
.venv\Scripts\python.exe server.py
```

### 2. 开启播放器 SMTC

先在酷狗、QQ 音乐或网易云音乐中实际播放一首歌，并在播放器设置中开启“系统媒体控制 / SMTC”。可先运行以下命令检查：

```powershell
.venv\Scripts\python.exe server.py --check
```

### 3. 配对手机

1. 让手机与电脑连接同一个可互通的 Wi-Fi。
2. 打开 App，等待页面显示电脑设备名；发现多台电脑时可点选设备名。
3. 输入电脑控制台显示的 6 位配对码，点击“连接电脑”。
4. 配对成功后即可切换播放器和控制播放。

忘记配对码时可运行：

```powershell
.venv\Scripts\python.exe server.py --print-credentials
```

浏览器用户可打开电脑控制台显示的地址并输入同一配对码。

## 构建 Android App

要求：Flutter 3.50.1 / Dart 3.14、Android SDK、JDK 17 或兼容版本。

```powershell
cd flutter_app
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

构建产物位于 `flutter_app/build/app/outputs/flutter-apk/app-release.apk`。项目默认配置适合个人侧载和测试；上架应用商店前请配置自己的发布签名。

电脑端测试：

```powershell
# 在项目根目录执行
.venv\Scripts\python.exe -m unittest discover -s tests -v
```

## 项目结构

```text
smtc-phone-remote/
├─ server.py                  # HTTP API、配对、Token、静态资源
├─ discovery.py               # UDP 45454 设备名发现
├─ media_control.py           # SMTC 与媒体键控制
├─ start.bat                  # 手动启动入口
├─ requirements.txt
├─ web/                       # 原生 HTML/CSS/JavaScript 浏览器客户端
├─ tests/                     # Python 服务、发现和媒体控制测试
├─ docs/images/               # 文档图片与下载二维码
└─ flutter_app/
   ├─ lib/main.dart           # 配对、遥控、响应式界面
   ├─ lib/app_theme.dart      # 双主题与系统栏样式
   ├─ lib/lan_discovery.dart  # Android 局域网发现
   ├─ test/                   # 协议、主题、状态栏和多尺寸测试
   └─ android/                # Android 原生宿主工程
```

## 网络与安全

- HTTP 默认端口为 `8765`，UDP 发现端口为 `45454`。
- 发现响应只提供服务端口和设备名，不返回配对码或 Token。
- 配对接口限制每个 IP 每分钟最多尝试 5 次，控制接口也有限流。
- 配对凭据保存在 `%LOCALAPPDATA%\MusicRemote\credentials.json`，不进入源码仓库。
- App 为可信局域网 HTTP 通信允许明文流量。**不要将服务直接映射到公网**。
- 公司或酒店 Wi-Fi 可能启用 AP 隔离，导致无法发现或连接电脑。

## 依赖与许可证

| 依赖 | 用途 | 来源与许可证 |
|---|---|---|
| PyWinRT / `winrt-Windows.Media.Control` | Windows SMTC | [PyWinRT](https://github.com/pywinrt/pywinrt)，MIT |
| Flutter / Dart | Android 原生界面 | [Flutter](https://github.com/flutter/flutter)，BSD-3-Clause |
| `material_ui` | Material 组件（当前 Flutter 工具链的推荐导入） | [pub.dev](https://pub.dev/packages/material_ui)，BSD-3-Clause |
| `http` | HTTP API | [pub.dev](https://pub.dev/packages/http)，BSD-3-Clause |
| `shared_preferences` | 保存主题和配对状态 | [pub.dev](https://pub.dev/packages/shared_preferences)，BSD-3-Clause |
| `flutter_launcher_icons` | 开发期图标生成 | [pub.dev](https://pub.dev/packages/flutter_launcher_icons)，MIT |

项目业务代码和界面采用 [MIT License](LICENSE)。酷狗音乐、QQ 音乐、网易云音乐的名称与图标归各自权利人所有，仅用于标识兼容的播放器，MIT 许可证不授予这些第三方商标或图标的权利。

## 范围说明

当前不提供 iOS 安装包、音量调节、进度拖动、歌词、歌单、封面缓存或云端跨网中继。欢迎通过 Issue 和 Pull Request 参与改进。
