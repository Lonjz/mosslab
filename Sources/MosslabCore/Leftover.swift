import Foundation

public enum Confidence: String, Sendable, Codable {
  case strong
  case possible
}

public enum MatchReason: Sendable, Hashable {
  case bundleID
  case bundleIDPrefix
  case helperID
  case appGroup
  case launchProgram
  case name

  public var text: String {
    switch self {
    case .bundleID: "matches the bundle ID"
    case .bundleIDPrefix: "starts with the bundle ID"
    case .helperID: "belongs to a helper inside the app"
    case .appGroup: "group container listed in the app's signature"
    case .launchProgram: "starts a program inside the app"
    case .name: "has the same name as the app"
    }
  }
}

public struct Match: Sendable, Hashable {
  public let reason: MatchReason
  public let sharedWith: [String]

  public var confidence: Confidence {
    reason == .name || !sharedWith.isEmpty ? .possible : .strong
  }
}

public struct Leftover: Sendable, Hashable, Identifiable {
  public let url: URL
  public let match: Match
  public let size: DiskSize
  public let mayContainUserFiles: Bool

  public var id: String { url.path }
}

public struct ScanResult: Sendable {
  public let app: InstalledApp
  public let appSize: DiskSize
  public let leftovers: [Leftover]
  public let blockedLocations: [URL]

  public var strong: [Leftover] { leftovers.filter { $0.match.confidence == .strong } }
  public var possible: [Leftover] { leftovers.filter { $0.match.confidence == .possible } }
}
