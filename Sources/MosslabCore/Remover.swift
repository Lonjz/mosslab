import Foundation

public enum RemovalError: Error, Equatable, CustomStringConvertible {
  case appleApp(String)
  case insideAnotherApp(String)
  case stillRunning(String)

  public var description: String {
    switch self {
    case .appleApp(let name):
      "\(name) is made by Apple, so mosslab leaves it alone."
    case .insideAnotherApp(let name):
      "\(name) is part of another app, so it can't be removed on its own."
    case .stillRunning(let name):
      "\(name) is still running. Save your work, quit it and try again. Nothing was removed."
    }
  }
}

public struct RemovalReport: Sendable {
  public struct Failure: Sendable {
    public let url: URL
    public let message: String
  }

  public internal(set) var removed: [URL] = []
  public internal(set) var alreadyGone: [URL] = []
  public internal(set) var failed: [Failure] = []
  public internal(set) var untouched: [URL] = []
  public internal(set) var leftBehind: [URL] = []
}

public struct Remover: Sendable {
  private let scanner: LeftoverScanner
  private let system: RemovalSystem
  private let receipts: ReceiptStore

  public init(
    scanner: LeftoverScanner = LeftoverScanner(),
    system: RemovalSystem = .standard,
    receipts: ReceiptStore = .standard
  ) {
    self.scanner = scanner
    self.system = system
    self.receipts = receipts
  }

  public func remove(
    _ scan: ScanResult,
    selected: [Leftover],
    installed: [InstalledApp]
  ) throws -> RemovalReport {
    let app = scan.app
    guard !app.isApple else { throw RemovalError.appleApp(app.name) }
    guard !app.url.deletingLastPathComponent().pathComponents.contains(where: isAppName) else {
      throw RemovalError.insideAnotherApp(app.name)
    }

    var receipt = Receipt(app: app.name, bundleID: app.bundleID, date: .now)
    try receipts.save(receipt)
    defer { receipts.discardIfEmpty(receipt) }

    guard system.quit(app) else { throw RemovalError.stillRunning(app.name) }

    let items = selected.map(\.url)
    var report = RemovalReport()
    for url in items where isLaunchAgent(url) && status(of: url) == .present { system.unload(url) }

    try move([app.url], report: &report, receipt: &receipt)
    guard report.failed.isEmpty else {
      report.untouched = items
      return report
    }
    try move(items, report: &report, receipt: &receipt)

    let known = Set(scan.leftovers.map(\.url)).subtracting(report.removed)
    report.leftBehind = scanner.scan(app, installed: installed).strong
      .map(\.url)
      .filter { !known.contains($0) }
    return report
  }

  private func move(
    _ urls: [URL],
    report: inout RemovalReport,
    receipt: inout Receipt
  ) throws {
    var denied: [URL] = []
    for url in urls {
      switch status(of: url) {
      case .missing:
        report.alreadyGone.append(url)
        continue
      case .symlink:
        report.failed.append(.init(url: url, message: "changed into a link since the scan"))
        continue
      case .present:
        break
      }

      do {
        let trashed = try system.trash(url)
        try record(url, trashed: trashed, report: &report, receipt: &receipt)
      } catch let error where isPermissionError(error) {
        denied.append(url)
      } catch {
        report.failed.append(.init(url: url, message: error.localizedDescription))
      }
    }

    guard !denied.isEmpty else { return }
    let result = system.askFinder(denied)
    for url in denied {
      guard status(of: url) == .missing else {
        let message = result.message ?? "macOS did not allow it"
        report.failed.append(.init(url: url, message: message))
        continue
      }
      try record(url, trashed: result.trashed[url], report: &report, receipt: &receipt)
    }
  }

  private func record(
    _ url: URL,
    trashed: URL?,
    report: inout RemovalReport,
    receipt: inout Receipt
  ) throws {
    report.removed.append(url)
    receipt.items.append(.init(original: url.path, trashed: trashed?.path))
    try receipts.save(receipt)
  }

  private enum Status {
    case present
    case symlink
    case missing
  }

  private func status(of url: URL) -> Status {
    var info = stat()
    guard lstat(url.path, &info) == 0 else { return errno == ENOENT ? .missing : .present }
    return info.st_mode & S_IFMT == S_IFLNK ? .symlink : .present
  }

  private func isAppName(_ component: String) -> Bool {
    component.lowercased().hasSuffix(".app")
  }

  private func isLaunchAgent(_ url: URL) -> Bool {
    url.deletingLastPathComponent().lastPathComponent == "LaunchAgents"
  }

  private func isPermissionError(_ error: Error) -> Bool {
    let error = error as NSError
    let cocoa: [CocoaError.Code] = [.fileWriteNoPermission, .fileReadNoPermission]
    let posix = [Int(EPERM), Int(EACCES)]
    if error.domain == NSCocoaErrorDomain, cocoa.map(\.rawValue).contains(error.code) {
      return true
    }
    if error.domain == NSPOSIXErrorDomain, posix.contains(error.code) { return true }
    return (error.userInfo[NSUnderlyingErrorKey] as? Error).map(isPermissionError) ?? false
  }
}
