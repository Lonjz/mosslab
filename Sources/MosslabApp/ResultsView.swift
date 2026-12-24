import MosslabCore
import SwiftUI

struct ResultsView: View {
  @ObservedObject var model: AppModel
  let result: ScanResult
  let palette: Palette

  private var selected: [Leftover] { model.selected(in: result) }
  private var selectedSize: DiskSize { selected.reduce(result.appSize) { $0 + $1.size } }
  private var count: String { countText(selected.count + 1) }

  var body: some View {
    VStack(spacing: 0) {
      header
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 2) {
          FileRow(
            url: result.app.url,
            note: "the app itself",
            size: result.appSize,
            mayContainUserFiles: false,
            isTicked: .constant(true),
            isLocked: true,
            palette: palette
          )
          ForEach(result.strong) { row($0) }

          if !result.possible.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
              Text("Possible matches").font(.headline)
              Text("These might belong to something else. Tick only the ones you recognize.")
                .foregroundStyle(palette.secondary)
            }
            .padding(.top, 20)
            .padding(.bottom, 6)
            ForEach(result.possible) { row($0) }
          }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
      }
      if !result.blockedLocations.isEmpty { blockedNotice }
      footer
    }
    .confirmationDialog(
      "Move \(result.app.name) and its files to the Trash?",
      isPresented: $model.isConfirming
    ) {
      Button("Move \(count) to Trash", role: .destructive) { Task { await model.remove() } }
    } message: {
      Text("\(result.app.name) will quit if it's open. You can get files back from the Trash.")
    }
  }

  private var header: some View {
    HStack(spacing: 14) {
      AppIcon(app: result.app, size: 48)
      VStack(alignment: .leading, spacing: 2) {
        Text(result.app.name)
          .font(.system(size: 24, weight: .medium, design: .serif))
          .lineLimit(1)
        Text(result.app.bundleID)
          .foregroundStyle(palette.secondary)
          .textSelection(.enabled)
      }
      Spacer()
    }
    .padding(.horizontal, 24)
    .padding(.top, 8)
    .padding(.bottom, 16)
  }

  private var blockedNotice: some View {
    HStack(spacing: 12) {
      Image(systemName: "lock.fill").foregroundStyle(palette.warning)
      Text(
        "macOS blocked \(countText(result.blockedLocations.count, "folder")), so there may be more. "
          + "Allow Full Disk Access, then reopen mosslab."
      )
      .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      Button("Open Settings") { SystemPlaces.openFullDiskAccess() }
    }
    .padding(12)
    .background(palette.raised, in: .rect(cornerRadius: 10))
    .padding(.horizontal, 24)
    .padding(.top, 8)
  }

  private var footer: some View {
    HStack {
      Text("\(count), \(selectedSize.text)")
        .monospacedDigit()
        .foregroundStyle(palette.secondary)
      Spacer()
      Button("Move to Trash") { model.isConfirming = true }
        .buttonStyle(MossButtonStyle(palette: palette))
        .keyboardShortcut(.defaultAction)
    }
    .padding(.horizontal, 24)
    .padding(.vertical, 14)
  }

  private func row(_ leftover: Leftover) -> some View {
    FileRow(
      url: leftover.url,
      note: leftover.match.text,
      size: leftover.size,
      mayContainUserFiles: leftover.mayContainUserFiles,
      isTicked: Binding(
        get: { model.ticked.contains(leftover.id) },
        set: { ticked in
          if ticked {
            model.ticked.insert(leftover.id)
          } else {
            model.ticked.remove(leftover.id)
          }
        }
      ),
      palette: palette
    )
  }
}

private struct FileRow: View {
  let url: URL
  let note: String
  let size: DiskSize
  let mayContainUserFiles: Bool
  @Binding var isTicked: Bool
  var isLocked = false
  let palette: Palette

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      Toggle(isOn: $isTicked) { Text(url.lastPathComponent) }
        .toggleStyle(MossCheckboxStyle(palette: palette))
        .disabled(isLocked)
      VStack(alignment: .leading, spacing: 1) {
        Text(url.lastPathComponent)
          .foregroundStyle(palette.text)
          .lineLimit(1)
          .truncationMode(.middle)
        Text("\(url.deletingLastPathComponent().shortPath), \(note)")
          .font(.callout)
          .foregroundStyle(palette.secondary)
          .fixedSize(horizontal: false, vertical: true)
        if mayContainUserFiles {
          Text("May contain your files")
            .font(.callout)
            .foregroundStyle(palette.warning)
        }
      }
      Spacer(minLength: 12)
      Text(size.text)
        .monospacedDigit()
        .foregroundStyle(palette.secondary)
      Button {
        NSWorkspace.shared.activateFileViewerSelecting([url])
      } label: {
        Image(systemName: "arrow.up.forward.square")
      }
      .buttonStyle(.plain)
      .foregroundStyle(palette.secondary)
      .help("Show in Finder")
      .accessibilityLabel("Show \(url.lastPathComponent) in Finder")
    }
    .padding(.vertical, 6)
  }
}
