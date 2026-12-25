import Foundation
import Testing

@testable import MosslabCore

struct RemoverTests {
  let sandbox: Sandbox
  let fake: FakeSystem
  let app: InstalledApp
  let receipts: URL

  init() throws {
    sandbox = try Sandbox()
    fake = try FakeSystem(trashFolder: sandbox.root.appending(path: "Trash"))
    app = sandbox.app("Tool", "com.example.tool")
    receipts = sandbox.root.appending(path: "Receipts")
    try sandbox.bundle("Applications/Tool.app", id: "com.example.tool")
    try sandbox.folder("Library/Caches/com.example.tool")
    try sandbox.folder("Library/Application Support/Tool")
    try sandbox.plist("Library/LaunchAgents/com.example.tool.plist")
  }

  @Test func movesTheAppAndSelectedFilesOnly() throws {
    let report = try remove()

    #expect(report.removed.count == 3)
    #expect(report.failed.isEmpty && report.leftBehind.isEmpty)
    #expect(!exists("Applications/Tool.app"))
    #expect(!exists("Library/Caches/com.example.tool"))
    #expect(exists("Library/Application Support/Tool"))
    #expect(
      Array(fake.events.prefix(3)) == [
        "quit", "unload com.example.tool.plist", "trash Tool.app",
      ])
  }

  @Test func savesAReceipt() throws {
    _ = try remove()

    let file = try #require(FileManager.default.contentsOfDirectory(atPath: receipts.path).first)
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let data = try Data(contentsOf: receipts.appending(path: file))
    let receipt = try decoder.decode(Receipt.self, from: data)

    #expect(receipt.bundleID == "com.example.tool")
    #expect(receipt.items.count == 3)
    #expect(ReceiptStore(directory: receipts).count == 1)
    #expect(
      receipt.items.allSatisfy { FileManager.default.fileExists(atPath: $0.trashed ?? "") })
  }

  @Test func removesNothingWhileTheAppIsRunning() throws {
    fake.quits = false

    #expect(throws: RemovalError.stillRunning("Tool")) { try remove() }
    #expect(fake.events == ["quit"])
    #expect(exists("Applications/Tool.app"))
    #expect(try FileManager.default.contentsOfDirectory(atPath: receipts.path).isEmpty)
  }

  @Test func removesNothingWithoutAReceipt() throws {
    try Data().write(to: receipts)

    #expect(throws: (any Error).self) { try remove() }
    #expect(fake.events.isEmpty)
    #expect(exists("Applications/Tool.app"))
  }

  @Test func asksFinderOnceForProtectedFiles() throws {
    fake.denied = ["com.example.tool", "com.example.tool.plist"]

    let report = try remove()

    #expect(report.removed.count == 3)
    #expect(fake.events.filter { $0.hasPrefix("finder") }.count == 1)
  }

  @Test func leavesFilesAloneWhenTheAppStays() throws {
    fake.denied = ["Tool.app"]
    fake.finderWorks = false

    let report = try remove()

    #expect(report.removed.isEmpty)
    #expect(report.failed.map(\.message) == ["cancelled"])
    #expect(report.untouched.count == 2)
    #expect(exists("Library/Caches/com.example.tool"))
  }

  @Test func handlesFilesThatChangedAfterTheScan() throws {
    let cache = sandbox.library.appending(path: "Caches/com.example.tool")
    let agent = sandbox.library.appending(path: "LaunchAgents/com.example.tool.plist")
    fake.onQuit = { [sandbox] in
      try FileManager.default.removeItem(at: agent)
      try FileManager.default.removeItem(at: cache)
      try FileManager.default.createSymbolicLink(at: cache, withDestinationURL: sandbox.root)
      try sandbox.folder("Library/HTTPStorages/com.example.tool")
    }

    let report = try remove()

    #expect(report.removed == [app.url])
    #expect(sandbox.paths(report.alreadyGone) == ["Library/LaunchAgents/com.example.tool.plist"])
    #expect(sandbox.paths(report.failed.map(\.url)) == ["Library/Caches/com.example.tool"])
    #expect(report.leftBehind.map(\.lastPathComponent) == ["com.example.tool"])
    #expect(exists("Library"))
  }

  @Test func refusesAppleAndNestedApps() throws {
    let apple = sandbox.app("Pages", "com.apple.Pages")
    let nested = sandbox.app("Tool.app/Contents/Helper", "com.example.helper")

    #expect(throws: RemovalError.appleApp("Pages")) { try remove(apple) }
    #expect(throws: RemovalError.insideAnotherApp("Tool.app/Contents/Helper")) {
      try remove(nested)
    }
    #expect(fake.events.isEmpty)
  }

  private func remove(_ target: InstalledApp? = nil) throws -> RemovalReport {
    let scan = sandbox.scan(target ?? app)
    let remover = Remover(
      scanner: sandbox.scanner,
      system: fake.system,
      receipts: ReceiptStore(directory: receipts)
    )
    return try remover.remove(scan, selected: scan.strong, installed: [app])
  }

  private func exists(_ path: String) -> Bool {
    FileManager.default.fileExists(atPath: sandbox.root.appending(path: path).path)
  }
}
