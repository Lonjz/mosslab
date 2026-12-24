import MosslabCore
import SwiftUI

struct Engine: Sendable {
  let apps: @Sendable () -> [InstalledApp]
  let load: @Sendable (URL) -> InstalledApp?
  let scan: @Sendable (InstalledApp, [InstalledApp]) -> ScanResult
  let remove: @Sendable (ScanResult, [Leftover], [InstalledApp]) throws -> RemovalReport

  static let live = Engine(
    apps: { AppFinder.standard.installedApps() },
    load: { AppFinder.standard.load($0) },
    scan: { LeftoverScanner().scan($0, installed: $1) },
    remove: { try Remover().remove($0, selected: $1, installed: $2) }
  )
}

struct Outcome {
  let app: InstalledApp
  let report: RemovalReport
  let size: DiskSize

  var removedApp: Bool { report.untouched.isEmpty && !report.failed.contains { $0.url == app.url } }
}

@MainActor
final class AppModel: ObservableObject {
  enum Screen {
    case welcome
    case scanning(InstalledApp)
    case results(ScanResult)
    case removing(InstalledApp)
    case finished(Outcome)
  }

  @Published private(set) var screen = Screen.welcome
  @Published private(set) var isLoading = true
  @Published private(set) var selectedID: InstalledApp.ID?
  @Published var query = ""
  @Published var ticked: Set<Leftover.ID> = []
  @Published var isConfirming = false
  @Published var isDropTarget = false
  @Published var alert: String?
  @Published private var installed: [InstalledApp] = []
  @Published private var removals: Int

  private let engine: Engine
  private let saveRemovals: (Int) -> Void

  init(
    engine: Engine = .live,
    removals: Int = UserDefaults.standard.integer(forKey: "removals"),
    saveRemovals: @escaping (Int) -> Void = { UserDefaults.standard.set($0, forKey: "removals") }
  ) {
    self.engine = engine
    self.removals = removals
    self.saveRemovals = saveRemovals
  }

  var apps: [InstalledApp] {
    let own = Bundle.main.bundleURL.path
    let query = query.trimmingCharacters(in: .whitespaces)
    return installed.filter { app in
      guard !app.isApple, app.url.path != own else { return false }
      guard !query.isEmpty else { return true }
      return (app.names + [app.bundleID]).contains { $0.localizedCaseInsensitiveContains(query) }
    }
  }

  var isRemoving: Bool {
    if case .removing = screen { return true }
    return false
  }

  var growth: Double {
    min(1, 0.4 + 0.06 * Double(removals) + (isDropTarget ? 0.2 : 0))
  }

  func reload() async {
    let engine = engine
    installed = await background { engine.apps() }
    isLoading = false
  }

  func select(_ app: InstalledApp) async {
    guard !isRemoving else { return }
    selectedID = app.id
    screen = .scanning(app)
    let (engine, installed) = (engine, installed)
    let result = await background { engine.scan(app, installed) }
    guard selectedID == app.id, case .scanning = screen else { return }
    ticked = Set(result.strong.map(\.id))
    screen = .results(result)
  }

  func open(_ url: URL) async {
    guard !isRemoving else { return }
    let engine = engine
    guard let app = await background({ engine.load(url) }) else {
      alert = "\(url.lastPathComponent) isn't a Mac app."
      return
    }
    guard !app.isApple else {
      alert = RemovalError.appleApp(app.name).description
      return
    }
    guard app.url.path != Bundle.main.bundleURL.path else {
      alert = "mosslab can't remove itself while it's open."
      return
    }
    await select(app)
  }

  func selected(in result: ScanResult) -> [Leftover] {
    result.leftovers.filter { ticked.contains($0.id) }
  }

  func remove() async {
    guard case .results(let scan) = screen else { return }
    let (engine, installed, selected) = (engine, installed, selected(in: scan))
    screen = .removing(scan.app)
    do {
      let report = try await background { try engine.remove(scan, selected, installed) }
      let removed = Set(report.removed)
      let size = selected.filter { removed.contains($0.url) }.map(\.size)
        .reduce(removed.contains(scan.app.url) ? scan.appSize : .zero, +)
      let outcome = Outcome(app: scan.app, report: report, size: size)
      if outcome.removedApp {
        removals += 1
        saveRemovals(removals)
      }
      screen = .finished(outcome)
      await reload()
    } catch {
      screen = .results(scan)
      alert = (error as? RemovalError)?.description ?? error.localizedDescription
    }
  }

  func finish() {
    selectedID = nil
    screen = .welcome
  }

  private nonisolated func background<Value: Sendable>(
    _ work: @Sendable () throws -> Value
  ) async rethrows -> Value {
    try work()
  }
}
