import Foundation

@testable import MosslabCore

final class Sandbox {
  let root: URL
  var library: URL { root.appending(path: "Library") }
  var systemLibrary: URL { root.appending(path: "SystemLibrary") }
  var applications: URL { root.appending(path: "Applications") }
  var scanner: LeftoverScanner {
    LeftoverScanner(
      locations: SearchLocation.standard(userLibrary: library, systemLibrary: systemLibrary)
    )
  }

  init() throws {
    root = FileManager.default.temporaryDirectory
      .resolvingSymlinksInPath()
      .appending(path: "mosslab-tests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  }

  deinit {
    try? FileManager.default.removeItem(at: root)
  }

  func folder(_ path: String) throws {
    let url = root.appending(path: path)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    try Data(repeating: 1, count: 5000).write(to: url.appending(path: "data"))
  }

  func setPermissions(_ permissions: Int, _ path: String) throws {
    try FileManager.default.setAttributes(
      [.posixPermissions: permissions],
      ofItemAtPath: root.appending(path: path).path
    )
  }

  func plist(_ path: String, _ contents: [String: Any] = [:]) throws {
    let url = root.appending(path: path)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    try PropertyListSerialization.data(fromPropertyList: contents, format: .xml, options: 0)
      .write(to: url)
  }

  func bundle(_ path: String, id: String, name: String? = nil) throws {
    var info = ["CFBundleIdentifier": id]
    info["CFBundleName"] = name
    try plist("\(path)/Contents/Info.plist", info)
  }

  func app(
    _ name: String,
    _ bundleID: String,
    helpers: Set<String> = [],
    groups: Set<String> = []
  ) -> InstalledApp {
    InstalledApp(
      url: applications.appending(path: "\(name).app"),
      bundleID: bundleID,
      names: [name],
      helperIDs: helpers,
      groupIDs: groups
    )
  }

  func scan(_ app: InstalledApp, others: [InstalledApp] = []) -> ScanResult {
    scanner.scan(app, installed: [app] + others)
  }

  func paths(_ leftovers: [Leftover]) -> Set<String> {
    paths(leftovers.map(\.url))
  }

  func paths(_ urls: [URL]) -> Set<String> {
    let prefix = "\(root.lastPathComponent)/"
    return Set(urls.compactMap { $0.path.components(separatedBy: prefix).last })
  }
}
