import Foundation
import Security

public enum AppLookup: Sendable {
  case found(InstalledApp)
  case ambiguous([InstalledApp])
  case missing
}

public struct AppFinder: Sendable {
  public let directories: [URL]

  public static let standard = AppFinder(directories: [
    URL(filePath: "/Applications"),
    FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications"),
  ])

  private static let helperExtensions: Set<String> = ["app", "appex", "xpc", "systemextension"]
  private static let skippedExtensions: Set<String> = ["lproj", "asar", "nib", "bundle"]
  private static let skippedNames: Set<String> = ["_CodeSignature", "node_modules"]

  public init(directories: [URL]) {
    self.directories = directories
  }

  public func installedApps() -> [InstalledApp] {
    directories
      .flatMap { appURLs(in: $0, depth: 1) }
      .compactMap(load)
      .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
  }

  public func load(_ url: URL) -> InstalledApp? {
    let url = url.resolvingSymlinksInPath().standardizedFileURL
    guard url.pathExtension == "app",
      let info = infoPlist(of: url),
      let bundleID = info["CFBundleIdentifier"] as? String,
      !bundleID.isEmpty
    else { return nil }

    let helpers = helperBundles(in: url)
    let privileged = info["SMPrivilegedExecutables"] as? [String: Any] ?? [:]
    let launchServices = url.appending(path: "Contents/Library/LaunchServices")
    let services = (try? FileManager.default.contentsOfDirectory(atPath: launchServices.path)) ?? []
    let helperIDs = Set(helpers.compactMap { infoPlist(of: $0)?["CFBundleIdentifier"] as? String })
      .union(privileged.keys)
      .union(services.filter { $0.contains(".") && !$0.hasPrefix(".") })
      .subtracting([bundleID])

    return InstalledApp(
      url: url,
      bundleID: bundleID,
      names: names(of: url, info: info),
      helperIDs: helperIDs,
      groupIDs: ([url] + helpers).reduce(into: []) { $0.formUnion(applicationGroups(of: $1)) }
    )
  }

  public func lookUp(_ query: String, in apps: [InstalledApp]) -> AppLookup {
    if query.contains("/") {
      let path = NSString(string: query).expandingTildeInPath
      return load(URL(filePath: path)).map(AppLookup.found) ?? .missing
    }

    let wanted = query.lowercased()
    let name = wanted.hasSuffix(".app") ? String(wanted.dropLast(4)) : wanted
    let tests: [(InstalledApp) -> Bool] = [
      { $0.bundleID.lowercased() == wanted },
      { $0.names.contains { $0.lowercased() == name } },
      { $0.names.contains { $0.lowercased().contains(name) } },
    ]
    for test in tests {
      let matches = apps.filter(test)
      if matches.count == 1 { return .found(matches[0]) }
      if matches.count > 1 { return .ambiguous(matches) }
    }
    return .missing
  }

  private func appURLs(in directory: URL, depth: Int) -> [URL] {
    let contents = try? FileManager.default.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: [.isDirectoryKey],
      options: .skipsHiddenFiles
    )
    return (contents ?? []).flatMap { url -> [URL] in
      if url.pathExtension == "app" { return [url] }
      let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
      guard depth > 0, isDirectory else { return [] }
      return appURLs(in: url, depth: depth - 1)
    }
  }

  private func helperBundles(in app: URL) -> [URL] {
    guard
      let enumerator = FileManager.default.enumerator(
        at: app.appending(path: "Contents"),
        includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey]
      )
    else { return [] }

    var helpers: [URL] = []
    for case let url as URL in enumerator {
      let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
      guard values?.isDirectory == true, values?.isSymbolicLink != true else { continue }
      if Self.helperExtensions.contains(url.pathExtension) { helpers.append(url) }
      if Self.skippedExtensions.contains(url.pathExtension)
        || Self.skippedNames.contains(url.lastPathComponent)
      {
        enumerator.skipDescendants()
      }
    }
    return helpers
  }

  private func infoPlist(of bundle: URL) -> [String: Any]? {
    PropertyList.dictionary(at: bundle.appending(path: "Contents/Info.plist"))
  }

  private func names(of url: URL, info: [String: Any]) -> [String] {
    let candidates = [
      url.deletingPathExtension().lastPathComponent,
      info["CFBundleDisplayName"] as? String,
      info["CFBundleName"] as? String,
    ]
    return candidates.compactMap { $0 }.reduce(into: []) { names, name in
      guard !name.isEmpty, !names.contains(name) else { return }
      names.append(name)
    }
  }

  private func applicationGroups(of bundle: URL) -> Set<String> {
    var code: SecStaticCode?
    guard SecStaticCodeCreateWithPath(bundle as CFURL, [], &code) == errSecSuccess, let code else {
      return []
    }
    var information: CFDictionary?
    let flags = SecCSFlags(rawValue: kSecCSSigningInformation | kSecCSRequirementInformation)
    guard SecCodeCopySigningInformation(code, flags, &information) == errSecSuccess,
      let details = information as? [String: Any],
      let entitlements = details[kSecCodeInfoEntitlementsDict as String] as? [String: Any],
      let groups = entitlements["com.apple.security.application-groups"] as? [String]
    else { return [] }
    return Set(groups)
  }
}
