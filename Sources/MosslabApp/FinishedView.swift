import MosslabCore
import SwiftUI

struct FinishedView: View {
  let outcome: Outcome
  let growth: Double
  let palette: Palette
  let done: () -> Void

  private var report: RemovalReport { outcome.report }

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          VStack(alignment: .leading, spacing: 4) {
            Text(title)
              .font(.system(size: 26, weight: .medium, design: .serif))
            Text(summary).foregroundStyle(palette.secondary)
          }
          if !report.failed.isEmpty {
            section("Couldn't be moved") {
              ForEach(report.failed, id: \.url) { file($0.url, note: $0.message) }
            }
          }
          if !report.leftBehind.isEmpty {
            section("Appeared after the scan") {
              ForEach(report.leftBehind, id: \.self) { file($0, note: "Check this one yourself") }
            }
          }
          HStack(spacing: 12) {
            Button("Done", action: done)
              .buttonStyle(MossButtonStyle(palette: palette))
              .keyboardShortcut(.defaultAction)
            if !report.removed.isEmpty {
              Button("Open Trash") { SystemPlaces.openTrash() }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 32)
        .padding(.top, 24)
      }
      MossView(growth: growth, palette: palette, origin: MossView.sidebar.width)
        .frame(height: 190)
    }
    .ignoresSafeArea(edges: .bottom)
  }

  private var title: String {
    "\(outcome.app.name) is \(outcome.removedApp ? "gone" : "still here")"
  }

  private var summary: String {
    guard outcome.removedApp else { return "Its other files were left alone." }
    let moved = "Moved \(countText(report.removed.count)) (\(outcome.size.text)) to the Trash."
    let hasDaemon = report.removed.contains { $0.path.hasPrefix("/Library/LaunchDaemons/") }
    return hasDaemon ? "\(moved) A background service may run until you restart." : moved
  }

  private func section(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title).font(.headline)
      rows()
    }
  }

  private func file(_ url: URL, note: String) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(url.shortPath).textSelection(.enabled)
      Text(note).font(.callout).foregroundStyle(palette.warning)
    }
  }
}

@MainActor
enum SystemPlaces {
  static func openTrash() {
    NSWorkspace.shared.open(
      FileManager.default.homeDirectoryForCurrentUser.appending(path: ".Trash")
    )
  }

  static func openFullDiskAccess() {
    let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
    guard let url = URL(string: pane) else { return }
    NSWorkspace.shared.open(url)
  }
}
