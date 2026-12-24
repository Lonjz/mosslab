import Foundation

@testable import MosslabCore

final class FakeSystem: @unchecked Sendable {
  let trashFolder: URL
  var quits = true
  var denied: Set<String> = []
  var finderWorks = true
  var onQuit: () throws -> Void = {}
  private(set) var events: [String] = []

  init(trashFolder: URL) throws {
    self.trashFolder = trashFolder
    try FileManager.default.createDirectory(at: trashFolder, withIntermediateDirectories: true)
  }

  var system: RemovalSystem {
    RemovalSystem(
      quit: { [self] _ in
        events.append("quit")
        try? onQuit()
        return quits
      },
      unload: { [self] in events.append("unload \($0.lastPathComponent)") },
      trash: { [self] url in
        if denied.contains(url.lastPathComponent) { throw CocoaError(.fileWriteNoPermission) }
        events.append("trash \(url.lastPathComponent)")
        return try move(url)
      },
      askFinder: { [self] urls in
        events.append("finder \(urls.map(\.lastPathComponent).joined(separator: " "))")
        guard finderWorks else { return FinderResult(trashed: [:], message: "cancelled") }
        let moved = urls.compactMap { url in (try? move(url)).map { (url, $0) } }
        return FinderResult(trashed: Dictionary(uniqueKeysWithValues: moved), message: nil)
      }
    )
  }

  private func move(_ url: URL) throws -> URL {
    let destination = trashFolder.appending(path: "\(UUID().uuidString)-\(url.lastPathComponent)")
    try FileManager.default.moveItem(at: url, to: destination)
    return destination
  }
}
