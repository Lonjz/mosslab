import AppKit

public struct FinderResult: Sendable {
  let trashed: [URL: URL]
  let message: String?
}

public struct RemovalSystem: Sendable {
  let quit: @Sendable (InstalledApp) -> Bool
  let unload: @Sendable (URL) -> Void
  let trash: @Sendable (URL) throws -> URL?
  let askFinder: @Sendable ([URL]) -> FinderResult

  public static let standard = RemovalSystem(
    quit: quitApp,
    unload: unloadAgent,
    trash: moveToTrash,
    askFinder: moveWithFinder
  )

  private static let quitTimeout: TimeInterval = 15

  private static let finderScript = """
    on run paths
      set targets to {}
      repeat with target in paths
        set end of targets to (POSIX file target) as alias
      end repeat
      tell application "Finder" to set moved to delete targets
      if class of moved is not list then set moved to {moved}
      set output to ""
      repeat with entry in moved
        set output to output & POSIX path of (entry as alias) & linefeed
      end repeat
      return output
    end run
    """

  private static func quitApp(_ app: InstalledApp) -> Bool {
    let running = NSWorkspace.shared.runningApplications.filter { process in
      guard let path = process.bundleURL?.resolvingSymlinksInPath().path else { return false }
      return path == app.url.path || path.hasPrefix(app.url.path + "/")
    }
    for process in running { process.terminate() }

    let deadline = Date.now.addingTimeInterval(quitTimeout)
    while running.contains(where: { isAlive($0.processIdentifier) }) {
      guard Date.now < deadline else { return false }
      Thread.sleep(forTimeInterval: 0.2)
    }
    return true
  }

  private static func isAlive(_ pid: pid_t) -> Bool {
    kill(pid, 0) == 0 || errno == EPERM
  }

  private static func unloadAgent(_ plist: URL) {
    _ = run("/bin/launchctl", ["bootout", "gui/\(getuid())", plist.path])
  }

  private static func moveToTrash(_ url: URL) throws -> URL? {
    var trashed: NSURL?
    try FileManager.default.trashItem(at: url, resultingItemURL: &trashed)
    return trashed as URL?
  }

  private static func moveWithFinder(_ urls: [URL]) -> FinderResult {
    let result = run("/usr/bin/osascript", ["-e", finderScript] + urls.map(\.path))
    guard result.status == 0 else {
      return FinderResult(trashed: [:], message: finderMessage(for: result.error))
    }
    let paths = result.output.split(separator: "\n").map { URL(filePath: String($0)) }
    guard paths.count == urls.count else { return FinderResult(trashed: [:], message: nil) }
    return FinderResult(
      trashed: Dictionary(zip(urls, paths)) { first, _ in first },
      message: nil
    )
  }

  private static func finderMessage(for error: String) -> String {
    if error.contains("-128") { return "cancelled at the password prompt" }
    if error.contains("-1743") {
      return "needs permission to control Finder, in Privacy & Security > Automation"
    }
    return error.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func run(
    _ tool: String,
    _ arguments: [String]
  ) -> (status: Int32, output: String, error: String) {
    let process = Process()
    let output = Pipe()
    let error = Pipe()
    process.executableURL = URL(filePath: tool)
    process.arguments = arguments
    process.standardOutput = output
    process.standardError = error
    do {
      try process.run()
    } catch {
      return (-1, "", error.localizedDescription)
    }
    let outputData = output.fileHandleForReading.readDataToEndOfFile()
    let errorData = error.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (
      process.terminationStatus,
      String(decoding: outputData, as: UTF8.self),
      String(decoding: errorData, as: UTF8.self)
    )
  }
}
