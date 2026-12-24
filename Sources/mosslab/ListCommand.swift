import ArgumentParser
import MosslabCore

struct ListCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "list",
    abstract: "List installed apps."
  )

  @Flag(help: "Print JSON.")
  var json = false

  private struct Row: Encodable {
    let name: String
    let bundleID: String
    let path: String
  }

  func run() throws {
    let apps = AppFinder.standard.installedApps().filter { !$0.isApple }
    if json {
      try printJSON(apps.map { Row(name: $0.name, bundleID: $0.bundleID, path: $0.url.path) })
      return
    }
    let width = apps.map(\.name.count).max() ?? 0
    for app in apps {
      print(app.name.padding(toLength: width + 2, withPad: " ", startingAt: 0) + app.bundleID)
    }
  }
}
