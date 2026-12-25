import Foundation
import Testing

@testable import MosslabApp
@testable import MosslabCore

@MainActor
struct AppModelTests {
  let tool = app("Tool", "com.example.tool")
  let other = app("Other", "com.example.other")

  @Test func ticksOnlyStrongMatches() async {
    let model = model()
    await model.reload()
    await model.select(tool)

    #expect(model.ticked == ["/fake/strong"])
    guard case .results(let result) = model.screen else {
      Issue.record("expected results")
      return
    }
    #expect(result.app == tool)
  }

  @Test func filtersAppsAndHidesApple() async {
    let model = model()
    await model.reload()

    #expect(model.apps == [tool, other])
    model.query = " oth "
    #expect(model.apps == [other])
    model.query = "COM.EXAMPLE.TOOL"
    #expect(model.apps == [tool])
  }

  @Test func ignoresAScanThatWasReplaced() async {
    let model = model(scanDelay: ["Tool": 0.3])
    async let slow: Void = model.select(tool)
    try? await Task.sleep(for: .milliseconds(50))
    await model.select(other)
    await slow

    guard case .results(let result) = model.screen else {
      Issue.record("expected results")
      return
    }
    #expect(result.app == other)
  }

  @Test func removesOnlyTickedFiles() async {
    let model = model { scan, selected in
      RemovalReport(removed: [scan.app.url] + selected.map(\.url))
    }
    await model.select(tool)
    model.ticked = ["/fake/possible"]
    let before = model.growth
    await model.remove()

    guard case .finished(let outcome) = model.screen else {
      Issue.record("expected a finished removal")
      return
    }
    #expect(outcome.report.removed.map(\.path) == [tool.url.path, "/fake/possible"])
    #expect(outcome.size.bytes == 110)
    #expect(outcome.removedApp)
    #expect(model.growth > before)
  }

  @Test func returnsToResultsWhenRemovalIsRefused() async {
    let model = model { scan, _ in throw RemovalError.stillRunning(scan.app.name) }
    await model.select(tool)
    let before = model.growth
    await model.remove()

    guard case .results = model.screen else {
      Issue.record("expected results")
      return
    }
    #expect(model.alert?.contains("still running") == true)
    #expect(model.growth == before)
  }

  @Test func reportsAnAppThatStayed() async {
    let model = model { scan, selected in
      RemovalReport(
        failed: [.init(url: scan.app.url, message: "cancelled")], untouched: selected.map(\.url))
    }
    await model.select(tool)
    await model.remove()

    guard case .finished(let outcome) = model.screen else {
      Issue.record("expected a finished removal")
      return
    }
    #expect(!outcome.removedApp)
    #expect(outcome.size == .zero)
  }

  @Test func refusesDropsThatAreNotRemovableApps() async {
    let model = model()
    await model.open(URL(filePath: "/tmp/photo.png"))
    #expect(model.alert == "photo.png isn't a Mac app.")
    await model.open(URL(filePath: "/Applications/Pages.app"))
    #expect(model.alert?.contains("made by Apple") == true)
    #expect(model.selectedID == nil)
  }

  private func model(
    scanDelay: [String: TimeInterval] = [:],
    remove: @escaping @Sendable (ScanResult, [Leftover]) throws -> RemovalReport = { _, _ in
      RemovalReport()
    }
  ) -> AppModel {
    let apple = app("Pages", "com.apple.Pages")
    let installed = [tool, other, apple]
    let engine = Engine(
      apps: { installed },
      load: { url in installed.first { $0.url.lastPathComponent == url.lastPathComponent } },
      scan: { app, _ in
        Thread.sleep(forTimeInterval: scanDelay[app.name] ?? 0)
        return scan(of: app)
      },
      remove: { scan, selected, _ in try remove(scan, selected) }
    )
    return AppModel(engine: engine, removals: 0, saveRemovals: { _ in })
  }
}

private func app(_ name: String, _ bundleID: String) -> InstalledApp {
  InstalledApp(
    url: URL(filePath: "/Applications/\(name).app"), bundleID: bundleID, names: [name])
}

private func scan(of app: InstalledApp) -> ScanResult {
  let leftovers = [("strong", MatchReason.bundleID), ("possible", .name)].map { name, reason in
    Leftover(
      url: URL(filePath: "/fake/\(name)"),
      match: Match(reason: reason, sharedWith: []),
      size: DiskSize(bytes: 10, isComplete: true),
      mayContainUserFiles: false
    )
  }
  return ScanResult(
    app: app,
    appSize: DiskSize(bytes: 100, isComplete: true),
    leftovers: leftovers,
    blockedLocations: []
  )
}
