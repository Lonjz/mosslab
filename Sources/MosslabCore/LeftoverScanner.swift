import Foundation

public struct LeftoverScanner: Sendable {
  private let locations: [SearchLocation]

  public init(locations: [SearchLocation] = SearchLocation.standard()) {
    self.locations = locations
  }

  public func scan(_ app: InstalledApp, installed: [InstalledApp]) -> ScanResult {
    let rules = MatchRules(app: app, installed: installed)
    var leftovers: [Leftover] = []
    var blocked: [URL] = []

    for location in locations where !isSymlink(location.url) {
      for url in readable(location.url, blocked: &blocked) {
        let matches = matches(for: url, in: location, rules: rules, blocked: &blocked)
        leftovers += matches.map { url, match in
          Leftover(
            url: url,
            match: match,
            size: DiskUsage.size(of: url),
            mayContainUserFiles: location.mayContainUserFiles
          )
        }
      }
    }

    return ScanResult(
      app: app,
      appSize: DiskUsage.size(of: app.url),
      leftovers: leftovers,
      blockedLocations: blocked
    )
  }

  private func matches(
    for url: URL,
    in location: SearchLocation,
    rules: MatchRules,
    blocked: inout [URL]
  ) -> [(URL, Match)] {
    if let match = match(url, kind: location.kind, rules: rules) { return [(url, match)] }
    guard location.kind == .named else { return [] }
    return nestedMatches(in: url, rules: rules, blocked: &blocked)
  }

  private func match(_ url: URL, kind: SearchLocation.Kind, rules: MatchRules) -> Match? {
    let name = url.lastPathComponent
    if let match = rules.matchIdentifier(name) { return match }

    switch kind {
    case .identified:
      return nil
    case .groups:
      return rules.matchGroup(name)
    case .launchItems:
      guard !MatchRules.isApple(name) else { return nil }
      return PropertyList.dictionary(at: url).flatMap(rules.matchLaunchProgram)
    case .named:
      guard let match = rules.matchName(name) else { return nil }
      let children = ((try? contents(of: url)) ?? []).map(\.lastPathComponent)
      return rules.holdsOtherApps(children, in: name) ? nil : match
    }
  }

  private func nestedMatches(
    in folder: URL,
    rules: MatchRules,
    blocked: inout [URL]
  ) -> [(URL, Match)] {
    let parent = folder.lastPathComponent
    guard isDirectory(folder), !MatchRules.isApple(parent), !rules.belongsToOther(parent) else {
      return []
    }
    return readable(folder, blocked: &blocked).compactMap { url in
      let name = url.lastPathComponent
      guard isDirectory(url) else { return nil }
      let match = rules.matchIdentifier(name) ?? rules.matchName(name, parent: parent)
      return match.map { (url, $0) }
    }
  }

  private func readable(_ directory: URL, blocked: inout [URL]) -> [URL] {
    do {
      return try contents(of: directory)
    } catch CocoaError.fileReadNoSuchFile {
      return []
    } catch {
      blocked.append(directory)
      return []
    }
  }

  private func contents(of directory: URL) throws -> [URL] {
    try FileManager.default.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: [.isSymbolicLinkKey, .isDirectoryKey]
    )
    .filter { !isSymlink($0) }
    .sorted { $0.lastPathComponent < $1.lastPathComponent }
  }

  private func isSymlink(_ url: URL) -> Bool {
    (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true
  }

  private func isDirectory(_ url: URL) -> Bool {
    (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
  }
}
