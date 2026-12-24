import ArgumentParser
import Foundation
import MosslabCore

struct ScanCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "scan",
    abstract: "Show an app's leftover files without changing anything."
  )

  @Argument(help: "App name, path or bundle ID.")
  var app: String

  @Flag(help: "Print JSON.")
  var json = false

  func run() throws {
    let apps = AppFinder.standard.installedApps()
    let result = LeftoverScanner().scan(try findApp(app, in: apps), installed: apps)
    if json {
      try printJSON(ScanReport(result))
      return
    }
    ScanPrinter(result: result).printAll()
  }
}

struct ScanReport: Encodable {
  struct Item: Encodable {
    let path: String
    let confidence: Confidence
    let reason: String
    let sharedWith: [String]
    let bytes: Int64
    let sizeIsComplete: Bool
    let mayContainUserFiles: Bool
  }

  let name: String
  let bundleID: String
  let path: String
  let bytes: Int64
  let sizeIsComplete: Bool
  let leftovers: [Item]
  let blockedLocations: [String]

  init(_ result: ScanResult) {
    name = result.app.name
    bundleID = result.app.bundleID
    path = result.app.url.path
    bytes = result.appSize.bytes
    sizeIsComplete = result.appSize.isComplete
    blockedLocations = result.blockedLocations.map(\.path)
    leftovers = result.leftovers.map {
      Item(
        path: $0.url.path,
        confidence: $0.match.confidence,
        reason: $0.match.reason.text,
        sharedWith: $0.match.sharedWith,
        bytes: $0.size.bytes,
        sizeIsComplete: $0.size.isComplete,
        mayContainUserFiles: $0.mayContainUserFiles
      )
    }
  }
}

struct ScanPrinter {
  let result: ScanResult

  func printAll() {
    print("\(result.app.name)  \(result.app.bundleID)\n")
    printRow(size: result.appSize, url: result.app.url, note: "the app itself")
    result.strong.forEach(printLeftover)

    if !result.possible.isEmpty {
      print("\nPossible matches, check these yourself:\n")
      result.possible.forEach(printLeftover)
    }

    let total = result.strong.reduce(result.appSize) { $0 + $1.size }
    let count = result.strong.count + 1
    print("\n\(count) \(count == 1 ? "item" : "items"), \(format(total))")

    if !result.blockedLocations.isEmpty {
      let blocked = result.blockedLocations.count
      let folders = blocked == 1 ? "folder" : "folders"
      print("\nmacOS blocked \(blocked) \(folders), so there may be more.")
      print("Give your terminal Full Disk Access in System Settings > Privacy & Security.")
      print("Use --json to see which folders were blocked.")
    }
  }

  private func printLeftover(_ leftover: Leftover) {
    var notes = [leftover.match.reason.text]
    if !leftover.match.sharedWith.isEmpty {
      notes.append("also used by \(leftover.match.sharedWith.joined(separator: ", "))")
    }
    if leftover.mayContainUserFiles { notes.append("may contain your files") }
    printRow(size: leftover.size, url: leftover.url, note: notes.joined(separator: "; "))
  }

  private func printRow(size: DiskSize, url: URL, note: String) {
    let label = format(size)
    let padding = String(repeating: " ", count: max(0, 10 - label.count))
    print("\(padding)\(label)  \(shorten(url))")
    print("            \(note)")
  }

  private func format(_ size: DiskSize) -> String {
    if size.bytes == 0 { return size.isComplete ? "0 kB" : "unknown" }
    let text = size.bytes.formatted(.byteCount(style: .file))
    return size.isComplete ? text : "\(text)+"
  }

  private func shorten(_ url: URL) -> String {
    NSString(string: url.path).abbreviatingWithTildeInPath
  }
}
