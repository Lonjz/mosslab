import Foundation

public struct Receipt: Codable, Sendable {
  public struct Item: Codable, Sendable {
    public let original: String
    public let trashed: String?
  }

  public let app: String
  public let bundleID: String
  public let date: Date
  public internal(set) var items: [Item] = []
}

public struct ReceiptStore: Sendable {
  public let directory: URL

  public static let standard = ReceiptStore(
    directory: FileManager.default.homeDirectoryForCurrentUser
      .appending(path: "Library/Application Support/mosslab/receipts")
  )

  public init(directory: URL) {
    self.directory = directory
  }

  public var count: Int {
    let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path)
    return files?.filter { $0.hasSuffix(".json") }.count ?? 0
  }

  func url(for receipt: Receipt) -> URL {
    let time = Int(receipt.date.timeIntervalSince1970)
    return directory.appending(path: "\(time)-\(MatchRules.normalized(receipt.bundleID)).json")
  }

  func save(_ receipt: Receipt) throws {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try encoder.encode(receipt).write(to: url(for: receipt), options: .atomic)
  }

  func discardIfEmpty(_ receipt: Receipt) {
    guard receipt.items.isEmpty else { return }
    try? FileManager.default.removeItem(at: url(for: receipt))
  }
}
