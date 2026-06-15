import AppKit
import SimKit

// sim-metal — the M13-native Metal viewer (docs/21 M13).
//
// Opens an NSWindow that renders a booted simulator's framebuffer IOSurface
// straight to a Metal layer (SimulatorScreenView, from SimKit) — NO codec, no
// H.264, no WebSocket. The simulator's pixels hit the GPU at the display refresh
// rate and mouse/keyboard/scroll forward back over the native HID pipeline. This
// is the zero-latency, glitch-impossible reference path the review-os browser
// canvas (the baguette codec transport) is measured against.
//
// Usage: sim-metal --udid <UDID> [--title "<window title>"]
//
// Spawned by review-os's IosNativeSession (the 'ios-native' live transport): the
// dropdown picks it, the server launches this window beside the browser so the
// two paths sit side-by-side on the same sim.

func arg(_ name: String) -> String? {
  let args = CommandLine.arguments
  guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
  return args[i + 1]
}

guard let udid = arg("--udid") else {
  FileHandle.standardError.write(Data("usage: sim-metal --udid <UDID> [--title <t>]\n".utf8))
  exit(2)
}
let title = arg("--title") ?? "iOS (native Metal — no codec)"

let app = NSApplication.shared
app.setActivationPolicy(.regular)

final class AppController: NSObject, NSApplicationDelegate, NSWindowDelegate {
  let udid: String
  let title: String
  var window: NSWindow?
  var screenView: SimulatorScreenView?

  init(udid: String, title: String) {
    self.udid = udid
    self.title = title
  }

  func applicationDidFinishLaunching(_: Notification) {
    // Start with a phone-ish portrait window; we snap to the true device aspect
    // the moment the first IOSurface reports its size.
    let initial = NSRect(x: 0, y: 0, width: 320, height: 693)
    let window = NSWindow(
      contentRect: initial,
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false
    )
    window.title = title
    window.delegate = self
    window.backgroundColor = .black
    window.isReleasedWhenClosed = false

    let view = SimulatorScreenView(frame: initial)
    // Aspect-lock the window to the device screen once we learn its size, and keep
    // the content sharp by matching the window's aspect ratio to the surface.
    view.onImageSizeChange = { [weak window] size in
      guard let window, size.width > 0, size.height > 0 else { return }
      let aspect = NSSize(width: size.width, height: size.height)
      window.contentAspectRatio = aspect
      // Resize to a comfortable on-screen height preserving aspect.
      let targetH: CGFloat = 760
      let targetW = targetH * (size.width / size.height)
      window.setContentSize(NSSize(width: targetW, height: targetH))
      window.center()
    }

    do {
      try view.attach(deviceUDID: udid)
    } catch {
      FileHandle.standardError.write(Data("attach failed: \(error)\n".utf8))
      NSApp.terminate(nil)
      return
    }

    window.contentView = view
    window.makeFirstResponder(view)
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    self.window = window
    self.screenView = view
  }

  func windowWillClose(_: Notification) {
    screenView?.detach()
    NSApp.terminate(nil)
  }

  func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool { true }
}

let controller = AppController(udid: udid, title: title)
app.delegate = controller
app.run()
