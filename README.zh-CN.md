# TraceDeck

[English](README.md) · [Swift Package Manager](#swift-package-manager) · [CocoaPods](#cocoapods) · [示例工程](Examples/DemoApp) · [MIT](LICENSE)

在 iPhone 上复现问题时，点 **SDK** 悬浮按钮即可查看接口请求、埋点和用户属性。实时通信项目可再开启 WebSocket 日志。支持搜索、筛选失败和慢请求、复制详情，以及导出 JSON 和 JSONL 文件。

![用 TraceDeck 筛选失败请求，从 HTTP 200 的响应中找到错误码 10023，核对 summary_failed 埋点并定位 WebSocket 超时。](assets/demo-zh.gif)

19 秒 iPhone 模拟器演示，使用 [Demo 示例数据](Examples/DemoApp/Fixtures.swift)。

**iOS 15+ · Swift 5.9+ · 零第三方依赖**。面板采用简体中文。由 App 主动写入记录，组件不拦截网络流量，不自动上传日志。

> [!WARNING]
> 仅在可信的开发测试环境中使用。ID、请求头、凭证和用户内容均按传入原值显示、缓存、复制和导出，不做脱敏。分享前请检查文件内容和接收人。请将 TraceDeck 排除在生产目标之外。

## 在模拟器上试用

```sh
git clone --branch 0.1.0 https://github.com/lmmzzh/TraceDeck.git
cd TraceDeck
open Examples/DemoApp/DemoApp.xcodeproj
```

选择 **DemoApp** 和一台 iPhone 模拟器，运行后点 **SDK** 查看示例接口和埋点日志。要体验 WebSocket 页面，在 Scheme 的 **Run → Arguments Passed On Launch** 中添加 `-ws` 后重启。示例使用合成数据，按 **⌘U** 可运行测试。

## 安装

同一个 App Target **任选一种方式**。两种方式均使用 `0.1.0` 标签，导入的模块都叫 `TraceDeck`。

### Swift Package Manager

在 Xcode 选择 **File → Add Package Dependencies**，输入下面的地址。选择 **Exact Version** 和版本 `0.1.0`，将 **TraceDeck** 产品添加到开发测试用的 App Target。

```text
https://github.com/lmmzzh/TraceDeck.git
```

如果通过 `Package.swift` 管理依赖，将下面两行分别加入包和开发目标的依赖列表。

```swift
// Package.dependencies
.package(url: "https://github.com/lmmzzh/TraceDeck.git", exact: "0.1.0")

// Target.dependencies
.product(name: "TraceDeck", package: "TraceDeck")
```

如果 Debug 和 Release 共用 App Target，单独切换 Scheme 不能保证生产包排除这个依赖。需要严格隔离时，请只给独立的开发 Target 链接 TraceDeck。导入和调用都用 `#if DEBUG` 保护，发布前检查 Release 产物。

### CocoaPods

在现有 Podfile 的 App Target 内加入这一行，直接从 GitHub 获取指定版本。

```ruby
pod 'TraceDeck', :git => 'https://github.com/lmmzzh/TraceDeck.git', :tag => '0.1.0', :configurations => ['Debug']
```

运行 `pod install` 后打开生成的 `.xcworkspace`。如果项目自定义了调试配置名称，请将 `Debug` 换成对应的名称。

## 显示面板

将导入语句放在文件顶部。在 SceneDelegate 中，等 App 窗口可见后绑定当前 `UIWindowScene`，场景断开时移除面板。

```swift
#if DEBUG
import TraceDeck
#endif

// 在 scene(_:willConnectTo:options:)
#if DEBUG
if let windowScene = scene as? UIWindowScene {
    TraceDeck.start(in: windowScene)
}
#endif

// 在 sceneDidDisconnect(_:)
#if DEBUG
if let windowScene = scene as? UIWindowScene {
    TraceDeck.detach(from: windowScene)
}
#endif
```

如需 WebSocket 日志，首次启动时改为 `TraceDeck.start(in: windowScene, webSocketEnabled: true)`。该开关在当前进程首次启动时确定。要展示第三方 SDK 状态，可在启动前调用 `TraceDeck.registerStatus("示例") { "已初始化" }`。

## 接入日志

分别在请求完成、埋点回调、实时通信消息处理中调用对应的方法。以下使用示例数据。重试和业务错误可参考 [Demo 示例](Examples/DemoApp/Fixtures.swift)。

```swift
#if DEBUG
TraceDeck.recordHTTP(
    method: "POST", url: "https://example.test/v1/notes",
    status: 201, seconds: 0.38, requestID: "demo-request",
    parameters: #"{"format":"short"}"#, response: #"{"id":"demo-note"}"#
)
TraceDeck.recordEvent(
    "note_created", stage: .succeeded,
    parameters: #"{"entrance":"home"}"#, requestID: "demo-event"
)
TraceDeck.recordWebSocket("ready", direction: .down, category: .event,
                          detail: #"{"session_id":"demo-session"}"#)
#endif
```

- 每次 HTTP 请求尝试单独记录，耗时单位为秒。即使 HTTP 状态为 200，也可以用 `failure` 记录业务错误。网关和重试分别传入 `gateway: true` 和 `retry: true`。
- 埋点请求 ID、属性与回调应对应同一次发送。用 `payload` 传入完整上报内容，只有服务方确认成功后才记录成功。
- WebSocket 默认关闭。建议对高频音频流汇总字节数，避免逐包记录二进制数据。

## 联调和测试交接

复现前清空对应类别的记录，复现后按时间或请求 ID 定位。单条 HTTP 详情可导出 JSON。列表导出 JSONL 时包含**该类别全部保留记录**，也会包含被当前筛选条件排除的记录。

长正文保留 8192 个字符的预览，完整正文使用本次运行共享的 50 MiB 缓存。详情与导出会读取仍在缓存中的正文，缓存回收后只剩预览。复制内容限本机使用，两分钟后过期。正式发版前请检查 Release 的依赖、链接产物、资源，并确认实际启动后没有悬浮按钮。
