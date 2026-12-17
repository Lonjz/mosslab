import Foundation

public struct MatchRules: Sendable {
  private let app: InstalledApp
  private let others: [InstalledApp]

  private static let suffixes = [
    ".plist.lockfile", ".plist", ".savedstate", ".binarycookies",
  ]

  public init(app: InstalledApp, installed: [InstalledApp]) {
    self.app = app
    self.others = installed.filter { $0.url.path != app.url.path }
  }

  public static func isApple(_ identifier: String) -> Bool {
    ".\(identifier.lowercased()).".contains(".com.apple.")
  }

  static func identifier(from fileName: String) -> String {
    var name = fileName.lowercased()
    if let suffix = suffixes.first(where: name.hasSuffix) {
      name.removeLast(suffix.count)
    }
    let parts = name.split(separator: ".")
    guard let last = parts.last, UUID(uuidString: String(last)) != nil else { return name }
    return parts.dropLast().joined(separator: ".")
  }

  static func normalized(_ name: String) -> String {
    String(name.lowercased().unicodeScalars.filter(CharacterSet.alphanumerics.contains))
  }

  func matchIdentifier(_ fileName: String) -> Match? {
    let identifier = Self.identifier(from: fileName)
    guard !Self.isApple(identifier),
      let (reason, length) = claim(on: identifier, by: app)
    else { return nil }

    let rivals = others.compactMap { other in
      claim(on: identifier, by: other).map { (app: other, length: $0.length) }
    }
    guard !rivals.contains(where: { $0.length > length }) else { return nil }
    let sharing = rivals.filter { $0.length == length }.map(\.app)
    return Match(reason: reason, sharedWith: names(sharing))
  }

  func matchGroup(_ fileName: String) -> Match? {
    let name = fileName.lowercased()
    let owns = { (app: InstalledApp) in app.groupIDs.contains { $0.lowercased() == name } }
    guard !Self.isApple(name), owns(app) else { return nil }
    return Match(reason: .appGroup, sharedWith: names(others.filter(owns)))
  }

  func matchName(_ fileName: String, parent: String? = nil) -> Match? {
    guard !Self.isApple(fileName), hasName(app, fileName, parent: parent) else { return nil }
    let sharing = others.filter { hasName($0, fileName, parent: parent) }
    return Match(reason: .name, sharedWith: names(sharing))
  }

  func matchLaunchProgram(_ plist: [String: Any]) -> Match? {
    let arguments = plist["ProgramArguments"] as? [String] ?? []
    guard let program = plist["Program"] as? String ?? arguments.first else { return nil }
    let path = URL(filePath: program).standardizedFileURL.path
    guard path.hasPrefix(app.url.path + "/") else { return nil }
    return Match(reason: .launchProgram, sharedWith: [])
  }

  func belongsToOther(_ fileName: String) -> Bool {
    let identifier = Self.identifier(from: fileName)
    return others.contains {
      claim(on: identifier, by: $0) != nil || hasName($0, fileName, parent: nil)
    }
  }

  func holdsOtherApps(_ children: [String], in folder: String) -> Bool {
    children.contains { child in
      others.contains { hasName($0, child, parent: folder) }
    }
  }

  private func claim(
    on identifier: String,
    by app: InstalledApp
  ) -> (reason: MatchReason, length: Int)? {
    let bundleID = app.bundleID.lowercased()
    if identifier == bundleID { return (.bundleID, identifier.count) }
    if app.helperIDs.contains(where: { $0.lowercased() == identifier }) {
      return (.helperID, identifier.count)
    }
    guard bundleID.split(separator: ".").count >= 3, identifier.hasPrefix(bundleID + ".") else {
      return nil
    }
    return (.bundleIDPrefix, bundleID.count)
  }

  private func hasName(_ app: InstalledApp, _ fileName: String, parent: String?) -> Bool {
    let name = Self.normalized(fileName)
    guard name.count >= 3 else { return false }
    let appNames = app.names.map(Self.normalized)
    if appNames.contains(name) { return true }
    guard let parent else { return false }
    return appNames.contains(Self.normalized(parent) + name)
  }

  private func names(_ apps: [InstalledApp]) -> [String] {
    Array(Set(apps.map(\.name))).sorted()
  }
}
