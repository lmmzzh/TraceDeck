// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TraceDeck",
    platforms: [.iOS(.v15), .macOS(.v13)],
    products: [.library(name: "TraceDeck", targets: ["TraceDeck"])],
    targets: [.target(name: "TraceDeck"),
              .testTarget(name: "TraceDeckTests", dependencies: ["TraceDeck"])]
)
