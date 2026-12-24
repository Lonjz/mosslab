import SwiftUI

struct Palette {
  let background: Color
  let sidebar: Color
  let raised: Color
  let text: Color
  let secondary: Color
  let moss: Color
  let onMoss: Color
  let warning: Color
  let mossLayers: [Color]
  let spore: Color

  static let light = Palette(
    background: Color(hex: 0xF1F4E8),
    sidebar: Color(hex: 0xE3EAD3),
    raised: Color(hex: 0xFAFBF5),
    text: Color(hex: 0x2B2A22),
    secondary: Color(hex: 0x5C604D),
    moss: Color(hex: 0x4F7032),
    onMoss: Color(hex: 0xFFFFFF),
    warning: Color(hex: 0x8A4B14),
    mossLayers: [Color(hex: 0xA9C07F), Color(hex: 0x7F9F53), Color(hex: 0x587A37)],
    spore: Color(hex: 0xA9642A)
  )

  static let dark = Palette(
    background: Color(hex: 0x141A12),
    sidebar: Color(hex: 0x1B2418),
    raised: Color(hex: 0x202A1C),
    text: Color(hex: 0xE4EAD6),
    secondary: Color(hex: 0xA3AD90),
    moss: Color(hex: 0x9DBF6B),
    onMoss: Color(hex: 0x141A12),
    warning: Color(hex: 0xE5AE6C),
    mossLayers: [Color(hex: 0x2F4326), Color(hex: 0x48662F), Color(hex: 0x6C9141)],
    spore: Color(hex: 0xD9995A)
  )

  static func matching(_ scheme: ColorScheme) -> Palette {
    scheme == .dark ? .dark : .light
  }
}

extension Color {
  init(hex: UInt32) {
    self.init(
      red: Double(hex >> 16 & 0xFF) / 255,
      green: Double(hex >> 8 & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255
    )
  }
}

enum Appearance: String, CaseIterable {
  case system
  case light
  case dark

  var title: String { rawValue.capitalized }

  @MainActor func apply() {
    switch self {
    case .system: NSApp.appearance = nil
    case .light: NSApp.appearance = NSAppearance(named: .aqua)
    case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
    }
  }
}

struct AppearancePicker: View {
  @AppStorage("appearance") private var appearance = Appearance.system

  var body: some View {
    Picker("Appearance", selection: $appearance) {
      ForEach(Appearance.allCases, id: \.self) { Text($0.title) }
    }
  }
}

struct MossCheckboxStyle: ToggleStyle {
  let palette: Palette

  func makeBody(configuration: Configuration) -> some View {
    Button {
      configuration.isOn.toggle()
    } label: {
      RoundedRectangle(cornerRadius: 4)
        .fill(configuration.isOn ? palette.moss : palette.raised)
        .strokeBorder(configuration.isOn ? palette.moss : palette.secondary)
        .frame(width: 16, height: 16)
        .overlay {
          if configuration.isOn {
            Image(systemName: "checkmark")
              .font(.system(size: 10, weight: .bold))
              .foregroundStyle(palette.onMoss)
          }
        }
    }
    .buttonStyle(.plain)
    .accessibilityRepresentation {
      Toggle(isOn: configuration.$isOn) { configuration.label }
    }
  }
}

struct MossButtonStyle: ButtonStyle {
  let palette: Palette

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .fontWeight(.semibold)
      .foregroundStyle(palette.onMoss)
      .padding(.horizontal, 16)
      .padding(.vertical, 8)
      .background(palette.moss, in: .rect(cornerRadius: 9))
      .opacity(configuration.isPressed ? 0.8 : 1)
  }
}
