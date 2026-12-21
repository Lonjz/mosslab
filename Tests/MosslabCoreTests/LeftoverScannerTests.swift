import Foundation
import Testing

@testable import MosslabCore

struct LeftoverScannerTests {
  let sandbox: Sandbox

  init() throws {
    sandbox = try Sandbox()
  }

  @Test func findsFilesNamedAfterTheBundleID() throws {
    try sandbox.folder("Library/Caches/com.hnc.Discord")
    try sandbox.folder("Library/Caches/com.hnc.Discord.ShipIt")
    try sandbox.folder("Library/Saved Application State/com.hnc.Discord.savedState")
    try sandbox.plist("Library/Preferences/com.hnc.Discord.plist")
    try sandbox.plist(
      "Library/Preferences/ByHost/com.hnc.Discord.7D1F0B0A-8C6E-4A53-9A5C-0F3C1B0E2D11.plist")
    try sandbox.folder("Library/Caches/com.hnc.Discordant")

    let result = sandbox.scan(sandbox.app("Discord", "com.hnc.Discord"))

    #expect(
      sandbox.paths(result.strong) == [
        "Library/Caches/com.hnc.Discord",
        "Library/Caches/com.hnc.Discord.ShipIt",
        "Library/Saved Application State/com.hnc.Discord.savedState",
        "Library/Preferences/com.hnc.Discord.plist",
        "Library/Preferences/ByHost/com.hnc.Discord.7D1F0B0A-8C6E-4A53-9A5C-0F3C1B0E2D11.plist",
      ])
    #expect(result.possible.isEmpty)
    #expect(result.strong.allSatisfy { $0.size.bytes > 0 && $0.size.isComplete })
  }

  @Test func keepsSimilarBundleIDsApart() throws {
    try sandbox.plist("Library/Preferences/com.seriflabs.affinityphoto.plist")
    try sandbox.plist("Library/Preferences/com.seriflabs.affinityphoto2.plist")

    let first = sandbox.app("Affinity Photo", "com.seriflabs.affinityphoto")
    let second = sandbox.app("Affinity Photo 2", "com.seriflabs.affinityphoto2")

    #expect(
      sandbox.paths(sandbox.scan(first, others: [second]).leftovers)
        == ["Library/Preferences/com.seriflabs.affinityphoto.plist"])
    #expect(
      sandbox.paths(sandbox.scan(second, others: [first]).leftovers)
        == ["Library/Preferences/com.seriflabs.affinityphoto2.plist"])
  }

  @Test func leavesFilesToACloserMatch() throws {
    try sandbox.folder("Library/Caches/com.google.Chrome")
    try sandbox.folder("Library/Caches/com.google.Chrome.canary")
    try sandbox.folder("Library/Caches/com.google.Chrome.canary.helper")

    let chrome = sandbox.app("Google Chrome", "com.google.Chrome")
    let canary = sandbox.app("Google Chrome Canary", "com.google.Chrome.canary")

    #expect(
      sandbox.paths(sandbox.scan(chrome, others: [canary]).leftovers)
        == ["Library/Caches/com.google.Chrome"])
  }

  @Test func sharedGroupContainersAreOnlyPossible() throws {
    try sandbox.folder("Library/Group Containers/UBF8T346G9.Office")
    try sandbox.folder("Library/Group Containers/UBF8T346G9.OfficeWordWidget")
    try sandbox.folder("Library/Group Containers/UBF8T346G9.ms")

    let word = sandbox.app(
      "Microsoft Word", "com.microsoft.Word",
      groups: ["UBF8T346G9.Office", "UBF8T346G9.OfficeWordWidget"])
    let outlook = sandbox.app(
      "Microsoft Outlook", "com.microsoft.Outlook", groups: ["UBF8T346G9.Office"])
    let result = sandbox.scan(word, others: [outlook])

    #expect(
      sandbox.paths(result.strong) == ["Library/Group Containers/UBF8T346G9.OfficeWordWidget"])
    #expect(sandbox.paths(result.possible) == ["Library/Group Containers/UBF8T346G9.Office"])
    #expect(result.possible.first?.match.sharedWith == ["Microsoft Outlook"])
    #expect(result.possible.first?.mayContainUserFiles == true)
  }

  @Test func looksInsideVendorFoldersWithoutTakingThem() throws {
    try sandbox.folder("Library/Application Support/Google/Chrome")
    try sandbox.folder("Library/Application Support/Google/Drive")
    try sandbox.folder("Library/Application Support/BraveSoftware/Brave-Browser")

    let chrome = sandbox.app("Google Chrome", "com.google.Chrome")
    let brave = sandbox.app("Brave Browser", "com.brave.Browser")
    let result = sandbox.scan(chrome, others: [brave])

    #expect(result.strong.isEmpty)
    #expect(sandbox.paths(result.possible) == ["Library/Application Support/Google/Chrome"])
    #expect(
      sandbox.paths(sandbox.scan(brave, others: [chrome]).possible)
        == ["Library/Application Support/BraveSoftware/Brave-Browser"])
  }

  @Test func skipsANamedFolderHoldingAnotherApp() throws {
    try sandbox.folder("Library/Application Support/Google/Chrome")

    let google = sandbox.app("Google", "com.google.app")
    let chrome = sandbox.app("Google Chrome", "com.google.Chrome")

    #expect(sandbox.scan(google, others: [chrome]).leftovers.isEmpty)
  }

  @Test func doesNotLookInsideAnotherAppsFolder() throws {
    try sandbox.folder("Library/Application Support/Steam/Notes")

    let notes = sandbox.app("Notes", "com.example.notes")
    let steam = sandbox.app("Steam", "com.valvesoftware.steam")

    #expect(sandbox.scan(notes, others: [steam]).leftovers.isEmpty)
  }

  @Test func matchesHelpersUnlessShared() throws {
    try sandbox.plist("Library/Preferences/com.electron.dockerdesktop.plist")
    try sandbox.folder("Library/Caches/org.sparkle-project.Updater")
    try sandbox.folder("SystemLibrary/PrivilegedHelperTools/com.docker.vmnetd")

    let docker = sandbox.app(
      "Docker", "com.docker.docker",
      helpers: [
        "com.electron.dockerdesktop", "org.sparkle-project.Updater", "com.docker.vmnetd",
      ])
    let other = sandbox.app("UTM", "com.utmapp.UTM", helpers: ["org.sparkle-project.Updater"])
    let result = sandbox.scan(docker, others: [other])

    #expect(
      sandbox.paths(result.strong) == [
        "Library/Preferences/com.electron.dockerdesktop.plist",
        "SystemLibrary/PrivilegedHelperTools/com.docker.vmnetd",
      ])
    #expect(sandbox.paths(result.possible) == ["Library/Caches/org.sparkle-project.Updater"])
  }

  @Test func findsLaunchAgentsThatRunTheApp() throws {
    let app = sandbox.app("Tool", "com.example.tool")
    let inside = app.url.appending(path: "Contents/MacOS/agent").path
    try sandbox.plist("Library/LaunchAgents/updater.plist", ["ProgramArguments": [inside]])
    try sandbox.plist("Library/LaunchAgents/other.plist", ["Program": "/usr/bin/true"])
    try sandbox.plist("Library/LaunchAgents/com.apple.fake.plist", ["Program": inside])

    let result = sandbox.scan(app)

    #expect(sandbox.paths(result.strong) == ["Library/LaunchAgents/updater.plist"])
  }

  @Test func ignoresSymlinks() throws {
    try sandbox.folder("Elsewhere")
    try sandbox.folder("Library/Caches/other")
    try FileManager.default.createSymbolicLink(
      at: sandbox.library.appending(path: "Caches/com.example.tool"),
      withDestinationURL: sandbox.root.appending(path: "Elsewhere"))

    #expect(sandbox.scan(sandbox.app("Tool", "com.example.tool")).leftovers.isEmpty)
  }

  @Test func neverMatchesAppleFiles() throws {
    try sandbox.folder("Library/Caches/com.apple.Safari")
    try sandbox.folder("Library/Group Containers/group.com.apple.notes")

    let app = sandbox.app("Safari", "com.apple.Safari", groups: ["group.com.apple.notes"])

    #expect(app.isApple)
    #expect(sandbox.scan(app).leftovers.isEmpty)
  }

  @Test func reportsBlockedFolders() throws {
    let blocked = ["Library/Containers", "Library/Application Support/Vendor"]
    for path in blocked {
      try sandbox.folder(path)
      try sandbox.setPermissions(0, path)
    }
    defer { for path in blocked { try? sandbox.setPermissions(0o755, path) } }

    let result = sandbox.scan(sandbox.app("Tool", "com.example.tool"))

    #expect(
      Set(result.blockedLocations.map(\.lastPathComponent)) == ["Containers", "Vendor"])
  }

  @Test func marksUnreadableSizesAsIncomplete() throws {
    let path = "Library/Application Support/Tool"
    try sandbox.folder(path)
    try sandbox.setPermissions(0, path)
    defer { try? sandbox.setPermissions(0o755, path) }

    let result = sandbox.scan(sandbox.app("Tool", "com.example.tool"))

    #expect(sandbox.paths(result.possible) == [path])
    #expect(result.possible.first?.size.isComplete == false)
  }
}
