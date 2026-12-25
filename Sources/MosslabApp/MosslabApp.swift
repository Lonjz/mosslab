import SwiftUI

@main
struct MosslabApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  @StateObject private var model = AppModel()
  @StateObject private var settings = SettingsModel()

  var body: some Scene {
    Window("mosslab", id: "main") {
      ContentView(model: model)
    }
    .windowStyle(.hiddenTitleBar)
    .defaultSize(width: 900, height: 600)
    .commands {
      CommandGroup(after: .toolbar) {
        AppearancePicker()
        Button("Reload Apps") { Task { await model.reload() } }
          .keyboardShortcut("r")
      }
    }

    Settings {
      SettingsView(model: settings)
    }
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.regular)
    NSApp.activate()
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    true
  }
}
