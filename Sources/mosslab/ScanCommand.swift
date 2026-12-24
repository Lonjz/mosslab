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
    print("\n\(countText(result.strong.count + 1)), \(total.text)")

    if !result.blockedLocations.isEmpty {
      let blocked = countText(result.blockedLocations.count, "folder")
      print("\nmacOS blocked \(blocked), so there may be more.")
      print("Give your terminal Full Disk Access in System Settings > Privacy & Security.")
      print("Use --json to see which folders were blocked.")
    }
  }

  private func printLeftover(_ leftover: Leftover) {
    let warning = leftover.mayContainUserFiles ? "; may contain your files" : ""
    printRow(size: leftover.size, url: leftover.url, note: leftover.match.text + warning)
  }

  private func printRow(size: DiskSize, url: URL, note: String) {
    let label = size.text
    let padding = String(repeating: " ", count: max(0, 10 - label.count))
    print("\(padding)\(label)  \(url.shortPath)")
    print("            \(note)")
  }
}
