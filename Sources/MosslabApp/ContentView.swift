import MosslabCore
import SwiftUI

struct ContentView: View {
  @ObservedObject var model: AppModel
  @AppStorage("appearance") private var appearance = Appearance.system
  @Environment(\.colorScheme) private var scheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var palette: Palette { .matching(scheme) }

  private var isAlerting: Binding<Bool> {
    Binding(get: { model.alert != nil }, set: { if !$0 { model.alert = nil } })
  }

  var body: some View {
    HStack(spacing: 0) {
      AppListView(model: model, palette: palette)
        .frame(width: MossView.sidebar.width)
      detail
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.background)
    }
    .frame(minWidth: 760, minHeight: 480)
    .foregroundStyle(palette.text)
    .tint(palette.moss)
    .animation(reduceMotion ? nil : .easeOut(duration: 1.2), value: model.growth)
    .dropDestination(for: URL.self) { urls, _ in
      guard let url = urls.first else { return false }
      Task { await model.open(url) }
      return true
    } isTargeted: {
      model.isDropTarget = $0
    }
    .alert(model.alert ?? "", isPresented: isAlerting) {}
    .onChange(of: appearance, initial: true) { appearance.apply() }
    .task { await model.reload() }
  }

  @ViewBuilder private var detail: some View {
    switch model.screen {
    case .welcome:
      WelcomeView(growth: model.growth, isDropTarget: model.isDropTarget, palette: palette)
    case .scanning(let app):
      ProgressView("Looking for files from \(app.name)")
    case .results(let result):
      ResultsView(model: model, result: result, palette: palette)
    case .removing(let app):
      ProgressView("Moving \(app.name) to the Trash")
    case .finished(let outcome):
      FinishedView(outcome: outcome, growth: model.growth, palette: palette) { model.finish() }
    }
  }
}

struct WelcomeView: View {
  let growth: Double
  let isDropTarget: Bool
  let palette: Palette

  var body: some View {
    VStack(spacing: 8) {
      Spacer()
      Text(isDropTarget ? "Let go to scan it" : "Pick an app to uninstall")
        .font(.system(size: 26, weight: .medium, design: .serif))
      Text("Choose one from the list, or drop it here. You'll see every file before it goes.")
        .foregroundStyle(palette.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 340)
      Spacer()
      MossView(growth: growth, palette: palette, origin: MossView.sidebar.width)
        .frame(height: 190)
    }
    .ignoresSafeArea(edges: .bottom)
  }
}
