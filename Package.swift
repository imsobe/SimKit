// swift-tools-version: 6.3
import PackageDescription

// SimulatorKit + CoreSimulator are deliberately NOT linked here. Nothing in Sources/
// does `import SimulatorKit` / `import CoreSimulator`. They are loaded via dlopen at
// runtime (see CoreSimulatorRuntime.swift). Linking them at build time would bake
// LC_LOAD_DYLIB entries that dyld must resolve before main(), which fails for users
// whose Xcode lives outside `/Applications/Xcode.app`.
let package = Package(
  name: "SimKit",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "SimKit", targets: ["SimKit"]),
    // The M13-native Metal viewer: opens an NSWindow rendering a sim's framebuffer
    // IOSurface straight to a Metal layer (NO codec) for the review-os 'ios-native'
    // transport. The zero-latency, glitch-impossible reference path.
    .executable(name: "sim-metal", targets: ["SimMetal"]),
  ],
  targets: [
    .target(
      name: "SimKit",
      path: "Sources",
      swiftSettings: [
        .swiftLanguageMode(.v6),
        // Approachable Concurrency — enables `@concurrent` and nonisolated-nonsending
        // semantics so I/O methods can opt into the cooperative pool explicitly.
        .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        .enableUpcomingFeature("InferIsolatedConformances"),
      ]
    ),
    .executableTarget(
      name: "SimMetal",
      dependencies: ["SimKit"],
      path: "SimMetal",
      swiftSettings: [
        .swiftLanguageMode(.v6),
        .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        .enableUpcomingFeature("InferIsolatedConformances"),
      ]
    ),
  ]
)
