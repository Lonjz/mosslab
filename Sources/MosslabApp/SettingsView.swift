import MosslabCore
import SwiftUI

struct SettingsView: View {
  @ObservedObject var model: SettingsModel
  var tool = CommandLineTool.bundled
  @Environment(\.colorScheme) private var scheme

  private var palette: Palette { .matching(scheme) }

  var body: some View {
    VStack(alignment: .leading, spacing: 22) {
      section("Permissions") {
        fullDiskAccess
        Divider()
        finder
      }
      section("General") {
        row("Appearance") {
          AppearancePicker()
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
        Divider()
        commandLineTool
        Divider()
        records
      }
    }
    .padding(24)
    .frame(width: 540)
    .foregroundStyle(palette.text)
    .tint(palette.moss)
    .background(palette.background)
    .onAppear { model.refresh() }
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      model.refresh()
    }
  }

  private var fullDiskAccess: some View {
    row(
      "Full Disk Access",
      note: model.hasFullDiskAccess
        ? "Can see protected folders"
        : "Needed to see every file and size. Reopen mosslab after allowing.",
      isOn: model.hasFullDiskAccess
    ) {
      if !model.hasFullDiskAccess {
        Button("Open System Settings") { SystemPlaces.openFullDiskAccess() }
      }
    }
  }

  private var finder: some View {
    row("Finder", note: finderNote, isOn: model.finderAccess == .allowed) {
      switch model.finderAccess {
      case .allowed:
        EmptyView()
      case .denied:
        Button("Open System Settings") { SystemPlaces.openAutomation() }
      case .notAsked:
        Button("Allow") { Task { await model.askForFinder() } }
          .disabled(model.isAskingFinder)
      }
    }
  }

  private var finderNote: String {
    switch model.finderAccess {
    case .allowed: "Can move files that need your password"
    case .denied: "Can't move files that need your password"
    case .notAsked: "Needed to move files that need your password"
    }
  }

  private var commandLineTool: some View {
    row("Command line tool", note: toolNote) {
      if !model.hasCommandLineTool, let tool {
        Button(model.didCopy ? "Copied" : "Copy Install Command") {
          model.copyInstallCommand(for: tool)
        }
      }
    }
  }

  private var toolNote: String {
    if model.hasCommandLineTool { return "Installed" }
    if tool == nil { return "Only in the packaged app" }
    return model.didCopy ? "Paste the command into Terminal" : "Not installed"
  }

  private var records: some View {
    row(
      "Removal records",
      note: model.recordCount == 0 ? "None yet" : "\(model.recordCount) saved"
    ) {
      if model.recordCount > 0 {
        Button("Show in Finder") { SystemPlaces.openRecords() }
      }
    }
  }

  private func section(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(title).font(.system(size: 17, weight: .medium, design: .serif))
      VStack(alignment: .leading, spacing: 12) { rows() }
        .padding(14)
        .background(palette.raised, in: .rect(cornerRadius: 10))
    }
  }

  private func row(
    _ title: String,
    note: String? = nil,
    isOn: Bool? = nil,
    @ViewBuilder control: () -> some View
  ) -> some View {
    HStack(spacing: 12) {
      if let isOn {
        Image(systemName: isOn ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
          .font(.title3)
          .foregroundStyle(isOn ? palette.moss : palette.warning)
          .accessibilityLabel(isOn ? "On" : "Off")
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
        if let note {
          Text(note)
            .font(.callout)
            .foregroundStyle(palette.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: 12)
      control()
    }
  }
}
