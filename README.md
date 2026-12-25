# TraceDeck

[简体中文](README.zh-CN.md) · [Swift Package Manager](#swift-package-manager) · [CocoaPods](#cocoapods) · [Demo](Examples/DemoApp) · [MIT](LICENSE)

Inspect HTTP requests and analytics events on the iPhone where you reproduce a bug. Add a WebSocket log when your app uses real-time communication. Tap the floating **SDK** button to inspect records, filter failures and slow requests, copy details, or export JSON and JSONL for a teammate.

![TraceDeck filters failed HTTP requests, reveals error 10023 in a 200 response, checks the summary_failed event and isolates a WebSocket timeout.](assets/demo.gif)

19-second iPhone simulator walkthrough with [sample data](Examples/DemoApp/Fixtures.swift).

**iOS 15+ · Swift 5.9+ · zero third-party dependencies**. The panel UI is in Simplified Chinese. Your app supplies records through explicit calls. TraceDeck doesn't intercept traffic or upload logs.

> [!WARNING]
> Use only in trusted development builds. IDs, headers, tokens and user content are displayed, cached, copied and exported as supplied, without redaction. Check the contents before sharing. Keep TraceDeck out of your production target.

## Try it on a simulator

```sh
git clone --branch 0.1.0 https://github.com/lmmzzh/TraceDeck.git
cd TraceDeck
open Examples/DemoApp/DemoApp.xcodeproj
```

Choose **DemoApp**, select an iPhone simulator and run. Tap **SDK** to see synthetic HTTP and analytics records. Add `-ws` under **Run → Arguments Passed On Launch** and relaunch to see the optional WebSocket page. Run the tests with **⌘U**.

## Install

Pick **one** method for each app target. Both use tag `0.1.0` and expose the same `TraceDeck` module.

### Swift Package Manager

In Xcode, choose **File → Add Package Dependencies**, enter the URL below, select **Exact Version** `0.1.0`, and add the **TraceDeck** product to your development app target.

```text
https://github.com/lmmzzh/TraceDeck.git
```

For a Swift package, add the dependency to your package and its product to the development target.

```swift
// Package.dependencies
.package(url: "https://github.com/lmmzzh/TraceDeck.git", exact: "0.1.0")

// Target.dependencies
.product(name: "TraceDeck", package: "TraceDeck")
```

An Xcode scheme alone doesn't isolate a product attached to a shared app target. For strict separation, link the package only to a dedicated development target. Guard imports and calls with `#if DEBUG` and verify your Release build.

### CocoaPods

Add this line inside your app's existing `target` block in the Podfile. CocoaPods fetches the tag directly from GitHub.

```ruby
pod 'TraceDeck', :git => 'https://github.com/lmmzzh/TraceDeck.git', :tag => '0.1.0', :configurations => ['Debug']
```

Run `pod install` and open the generated `.xcworkspace`. If your debug configuration has a custom name, use that name in the Podfile.

## Show the panel

Add the guarded import at file scope. In your scene delegate, after the app window is visible, attach the panel to its `UIWindowScene`. Detach it when the scene disconnects.

```swift
#if DEBUG
import TraceDeck
#endif

// In scene(_:willConnectTo:options:)
#if DEBUG
if let windowScene = scene as? UIWindowScene {
    TraceDeck.start(in: windowScene)
}
#endif

// In sceneDidDisconnect(_:)
#if DEBUG
if let windowScene = scene as? UIWindowScene {
    TraceDeck.detach(from: windowScene)
}
#endif
```

For WebSocket logs, use `TraceDeck.start(in: windowScene, webSocketEnabled: true)` on the first start. The setting applies to the process. To show SDK status, call `TraceDeck.registerStatus("Example") { "Ready" }` before starting.

## Send records

Connect your existing HTTP completion, analytics callback and optional socket handler. These sample values are synthetic. See the [demo fixtures](Examples/DemoApp/Fixtures.swift) for retry and error examples.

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

- Record each HTTP attempt using the actual duration in seconds. Pass `failure` for business errors even when HTTP status is 200. Use `gateway: true` or `retry: true` where appropriate.
- Keep analytics request IDs and properties tied to the matching attempt. Use `payload` for the complete request body. Report success only when confirmed by the provider.
- For audio streams, log counters instead of raw binary packets. The WebSocket page is off by default.

## Share a reproduction

Clear the relevant category, reproduce the bug and locate the request by time or ID. A single HTTP export contains one JSON record. A list export includes **every retained entry in that category**, including rows outside the current filter.

Long bodies use an 8,192-character preview and a shared 50 MiB session cache. Details and exports read the full body while available. Evicted bodies keep only the preview. Clipboard items are local to the device and expire after two minutes. Before distributing an app, inspect its Release dependencies, linked binary and resources and confirm the floating button is absent at runtime.
