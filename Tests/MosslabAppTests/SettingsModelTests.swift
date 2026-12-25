import Foundation
import Testing

@testable import MosslabApp

@MainActor
struct SettingsModelTests {
  @Test func refreshReadsEveryCheck() {
    let model = SettingsModel(checks: checks(finder: .denied))
    #expect(!model.hasFullDiskAccess)
    model.refresh()

    #expect(model.hasFullDiskAccess)
    #expect(model.finderAccess == .denied)
    #expect(model.hasCommandLineTool)
    #expect(model.recordCount == 4)
  }

  @Test func asksForFinderOnlyWhenTold() async {
    let model = SettingsModel(checks: checks(finder: .notAsked, afterAsking: .allowed))
    model.refresh()
    #expect(model.finderAccess == .notAsked)

    await model.askForFinder()
    #expect(model.finderAccess == .allowed)
    #expect(!model.isAskingFinder)
  }

  @Test func quotesTheInstallCommand() {
    let tool = URL(filePath: "/Applications/Leaf's Apps/mosslab.app/Contents/Helpers/mosslab")
    #expect(
      CommandLineTool.installCommand(for: tool)
        == "sudo mkdir -p /usr/local/bin && sudo ln -sf "
        + "'/Applications/Leaf'\\''s Apps/mosslab.app/Contents/Helpers/mosslab' "
        + "/usr/local/bin/mosslab")
  }

  private func checks(
    finder: FinderAccess,
    afterAsking: FinderAccess = .denied
  ) -> SystemChecks {
    SystemChecks(
      hasFullDiskAccess: { true },
      finderAccess: { $0 ? afterAsking : finder },
      hasCommandLineTool: { true },
      recordCount: { 4 }
    )
  }
}
