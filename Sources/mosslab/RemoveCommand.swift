import ArgumentParser
import Foundation
import MosslabCore

struct RemoveCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "remove",
    abstract: "Move an app and its leftover files to the Trash."
  )

  @Argument(help: "App name, path or bundle ID.")
  var app: String

  @Flag(help: "Also remove possible matches, except files shared with other apps.")
  var includePossible = false

  @Flag(help: "Skip the confirmation question.")
  var yes = false

  func run() throws {
    let apps = AppFinder.standard.installedApps()
    let scan = LeftoverScanner().scan(try findApp(app, in: apps), installed: apps)
    ScanPrinter(result: scan).printAll()

    let possible = includePossible ? scan.possible.filter(\.match.sharedWith.isEmpty) : []
    let selected = scan.strong + possible
    guard yes || confirm(selected, in: scan) else {
      print("Nothing was removed.")
      throw ExitCode.failure
    }

    let report = try Remover().remove(scan, selected: selected, installed: apps)
    printReport(report)
    guard report.failed.isEmpty else { throw ExitCode.failure }
  }

  private func confirm(_ selected: [Leftover], in scan: ScanResult) -> Bool {
    let size = selected.reduce(scan.appSize) { $0 + $1.size }
    let count = countText(selected.count + 1)
    print("\nMove \(count) (\(format(size))) to the Trash? [y/N] ", terminator: "")
    fflush(stdout)
    return ["y", "yes"].contains(readLine()?.lowercased())
  }

  private func printReport(_ report: RemovalReport) {
    print("\nMoved \(countText(report.removed.count)) to the Trash.")
    if !report.failed.isEmpty {
      print("\nCould not remove:")
      for failure in report.failed { print("  \(shorten(failure.url))\n    \(failure.message)") }
    }
    if !report.untouched.isEmpty {
      print("\nThe app is still there, so its other files were left alone.")
    }
    if !report.leftBehind.isEmpty {
      print("\nThese appeared after the scan. Check them yourself:")
      for url in report.leftBehind { print("  \(shorten(url))") }
    }
    if report.removed.contains(where: { $0.path.hasPrefix("/Library/LaunchDaemons/") }) {
      print("\nA background service may keep running until you restart your Mac.")
    }
  }
}
