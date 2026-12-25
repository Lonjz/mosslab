import MosslabCore
import SwiftUI

struct AppListView: View {
  @ObservedObject var model: AppModel
  let palette: Palette

  private var selection: Binding<InstalledApp.ID?> {
    Binding(
      get: { model.selectedID },
      set: { id in
        guard id != model.selectedID, let app = model.apps.first(where: { $0.id == id }) else {
          return
        }
        Task { await model.select(app) }
      }
    )
  }

  var body: some View {
    VStack(spacing: 0) {
      header
      list
      MossView(growth: model.growth, palette: palette)
        .frame(height: MossView.sidebar.height)
    }
    .background(palette.sidebar)
    .ignoresSafeArea(edges: .bottom)
    .disabled(model.isRemoving)
  }

  private var header: some View {
    HStack(spacing: 8) {
      HStack(spacing: 6) {
        Image(systemName: "magnifyingglass")
          .foregroundStyle(palette.secondary)
          .accessibilityHidden(true)
        TextField("Search apps", text: $model.query)
          .textFieldStyle(.plain)
      }
      .padding(.horizontal, 9)
      .padding(.vertical, 6)
      .background(palette.raised, in: .rect(cornerRadius: 8))

      Menu {
        AppearancePicker().pickerStyle(.inline)
      } label: {
        Image(systemName: "circle.lefthalf.filled")
      }
      .menuStyle(.button)
      .buttonStyle(.plain)
      .menuIndicator(.hidden)
      .fixedSize()
      .help("Appearance")
      .accessibilityLabel("Appearance")

      SettingsLink { Image(systemName: "gearshape") }
        .buttonStyle(.plain)
        .help("Settings")
        .accessibilityLabel("Settings")
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
  }

  private var list: some View {
    List(model.apps, selection: selection) { app in
      AppRow(app: app, isSelected: app.id == model.selectedID, palette: palette)
        .listRowSeparator(.hidden)
        .listRowBackground(
          app.id == model.selectedID ? palette.moss : palette.sidebar
        )
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .safeAreaInset(edge: .bottom, spacing: 0) {
      LinearGradient(
        colors: [palette.sidebar.opacity(0), palette.sidebar],
        startPoint: .top,
        endPoint: .bottom
      )
      .frame(height: 28)
      .allowsHitTesting(false)
    }
    .overlay { placeholder }
  }

  @ViewBuilder private var placeholder: some View {
    if model.isLoading {
      ProgressView()
    } else if model.apps.isEmpty {
      Text("No apps found").foregroundStyle(palette.secondary)
    }
  }
}

private struct AppRow: View {
  let app: InstalledApp
  let isSelected: Bool
  let palette: Palette

  var body: some View {
    HStack(spacing: 9) {
      AppIcon(app: app, size: 24)
      Text(app.name).lineLimit(1)
      Spacer(minLength: 0)
    }
    .foregroundStyle(isSelected ? palette.onMoss : palette.text)
    .padding(.vertical, 3)
    .padding(.horizontal, 6)
  }
}

struct AppIcon: View {
  let app: InstalledApp
  let size: CGFloat

  var body: some View {
    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
      .resizable()
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}
