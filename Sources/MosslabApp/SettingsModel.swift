import AppKit
import MosslabCore

enum FinderAccess: Sendable {
  case allowed
  case denied
  case notAsked
}

struct SystemChecks: Sendable {
  let hasFullDiskAccess: @Sendable () -> Bool
  let finderAccess: @Sendable (_ asking: Bool) -> FinderAccess
  let hasCommandLineTool: @Sendable () -> Bool
  let recordCount: @Sendable () -> Int

  static let live = SystemChecks(
    hasFullDiskAccess: {
      let protected = "/Library/Application Support/com.apple.TCC/TCC.db"
      guard let file = FileHandle(forReadingAtPath: protected) else { return false }
      try? file.close()
      return true
    },
    finderAccess: { asking in
      let finder = NSAppleEventDescriptor(bundleIdentifier: "com.apple.finder")
      let status = AEDeterminePermissionToAutomateTarget(
        finder.aeDesc, typeWildCard, typeWildCard, asking)
      switch Int(status) {
      case Int(noErr): return .allowed
      case errAEEventNotPermitted: return .denied
      default: return .notAsked
      }
    },
    hasCommandLineTool: {
      FileManager.default.isExecutableFile(atPath: CommandLineTool.link)
    },
    recordCount: { ReceiptStore.standard.count }
  )
}

enum CommandLineTool {
  static let link = "/usr/local/bin/mosslab"

  static var bundled: URL? {
    let tool = Bundle.main.bundleURL.appending(path: "Contents/Helpers/mosslab")
    return FileManager.default.isExecutableFile(atPath: tool.path) ? tool : nil
  }

  static func installCommand(for tool: URL) -> String {
    let path = tool.path.replacingOccurrences(of: "'", with: "'\\''")
    return "sudo mkdir -p /usr/local/bin && sudo ln -sf '\(path)' \(link)"
  }
}

@MainActor
final class SettingsModel: ObservableObject {
  @Published private(set) var hasFullDiskAccess = false
  @Published private(set) var finderAccess = FinderAccess.notAsked
  @Published private(set) var hasCommandLineTool = false
  @Published private(set) var recordCount = 0
  @Published private(set) var isAskingFinder = false
  @Published private(set) var didCopy = false

  private let checks: SystemChecks

  init(checks: SystemChecks = .live) {
    self.checks = checks
  }

  func refresh() {
    hasFullDiskAccess = checks.hasFullDiskAccess()
    finderAccess = checks.finderAccess(false)
    hasCommandLineTool = checks.hasCommandLineTool()
    recordCount = checks.recordCount()
  }

  func askForFinder() async {
    guard !isAskingFinder else { return }
    isAskingFinder = true
    let checks = checks
    finderAccess = await Task.detached { checks.finderAccess(true) }.value
    isAskingFinder = false
  }

  func copyInstallCommand(for tool: URL) {
    NSPasteboard.general.clearContents()
    didCopy = NSPasteboard.general.setString(
      CommandLineTool.installCommand(for: tool), forType: .string)
  }
}
