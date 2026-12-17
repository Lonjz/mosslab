import Foundation

public struct InstalledApp: Sendable, Hashable, Identifiable {
  public let url: URL
  public let bundleID: String
  public let names: [String]
  public let helperIDs: Set<String>
  public let groupIDs: Set<String>

  public var id: String { url.path }
  public var name: String { names.first ?? bundleID }

  public var isApple: Bool {
    MatchRules.isApple(bundleID) || url.path.hasPrefix("/System/")
  }

  public init(
    url: URL,
    bundleID: String,
    names: [String],
    helperIDs: Set<String> = [],
    groupIDs: Set<String> = []
  ) {
    self.url = url
    self.bundleID = bundleID
    self.names = names
    self.helperIDs = helperIDs
    self.groupIDs = groupIDs
  }
}
