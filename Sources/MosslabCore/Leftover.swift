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
    case .bundleID: "same bundle ID"
    case .bundleIDPrefix: "starts with bundle ID"
    case .helperID: "app helper"
    case .appGroup: "app group"
    case .launchProgram: "background agent"
    case .name: "same name"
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
