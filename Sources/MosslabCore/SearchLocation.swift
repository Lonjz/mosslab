import Foundation

public struct SearchLocation: Sendable, Hashable {
  public enum Kind: Sendable {
    case named
    case identified
    case groups
    case launchItems
  }

  public let url: URL
  public let kind: Kind
  public let mayContainUserFiles: Bool

  public static func standard(
    userLibrary: URL = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library"),
    systemLibrary: URL = URL(filePath: "/Library")
  ) -> [SearchLocation] {
    let user: [(String, Kind, Bool)] = [
      ("Application Support", .named, true),
      ("Caches", .named, false),
      ("Logs", .named, false),
      ("WebKit", .named, false),
      ("Preferences", .identified, false),
      ("Preferences/ByHost", .identified, false),
      ("HTTPStorages", .identified, false),
      ("Cookies", .identified, false),
      ("Saved Application State", .identified, false),
      ("Containers", .identified, true),
      ("Group Containers", .groups, true),
      ("Application Scripts", .groups, false),
      ("LaunchAgents", .launchItems, false),
    ]
    let system: [(String, Kind, Bool)] = [
      ("Application Support", .named, true),
      ("Caches", .named, false),
      ("Logs", .named, false),
      ("Preferences", .identified, false),
      ("LaunchAgents", .launchItems, false),
      ("LaunchDaemons", .launchItems, false),
      ("PrivilegedHelperTools", .identified, false),
    ]
    return user.map { location($0, in: userLibrary) }
      + system.map { location($0, in: systemLibrary) }
  }

  private static func location(_ entry: (String, Kind, Bool), in library: URL) -> SearchLocation {
    SearchLocation(
      url: library.appending(path: entry.0),
      kind: entry.1,
      mayContainUserFiles: entry.2
    )
  }
}
