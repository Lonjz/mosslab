import Foundation
import Testing

@testable import MosslabCore

struct AppFinderTests {
  let sandbox: Sandbox
  let finder: AppFinder

  init() throws {
    sandbox = try Sandbox()
    finder = AppFinder(directories: [sandbox.applications])
  }

  @Test func findsAppsAndTheirHelpers() throws {
    try sandbox.bundle("Applications/Docker.app", id: "com.docker.docker", name: "Docker")
    try sandbox.bundle(
      "Applications/Docker.app/Contents/MacOS/Docker Desktop.app", id: "com.electron.dockerdesktop")
    try sandbox.bundle("Applications/TeX/TeXShop.app", id: "TeXShop")
    try sandbox.folder("Applications/Not An App")

    let apps = finder.installedApps()

    #expect(apps.map(\.name) == ["Docker", "TeXShop"])
    #expect(apps.first?.helperIDs == ["com.electron.dockerdesktop"])
  }

  @Test func looksUpByNameIDAndPath() throws {
    try sandbox.bundle("Applications/Affinity Photo.app", id: "com.seriflabs.affinityphoto")
    try sandbox.bundle("Applications/Affinity Photo 2.app", id: "com.seriflabs.affinityphoto2")
    let apps = finder.installedApps()
    let path = sandbox.applications.appending(path: "Affinity Photo 2.app").path

    #expect(found("affinity photo", apps) == "com.seriflabs.affinityphoto")
    #expect(found("com.seriflabs.AffinityPhoto2", apps) == "com.seriflabs.affinityphoto2")
    #expect(found(path, apps) == "com.seriflabs.affinityphoto2")
    #expect(found("photo 2", apps) == "com.seriflabs.affinityphoto2")
    #expect(found("nothing", apps) == nil)
    guard case .ambiguous(let choices) = finder.lookUp("affinity", in: apps) else {
      Issue.record("expected an ambiguous result")
      return
    }
    #expect(choices.count == 2)
  }

  private func found(_ query: String, _ apps: [InstalledApp]) -> String? {
    guard case .found(let app) = finder.lookUp(query, in: apps) else { return nil }
    return app.bundleID
  }
}
