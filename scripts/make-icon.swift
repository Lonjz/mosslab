import SwiftUI

struct AppIconView: View {
  static let side = 128.0

  var body: some View {
    MossBall()
      .frame(width: 103, height: 103)
      .background(.white)
      .clipShape(.rect(cornerRadius: 23, style: .continuous))
      .frame(width: Self.side, height: Self.side)
  }
}

struct MossBall: View {
  static let ball = CGRect(x: 21, y: 29, width: 61, height: 57)
  static let layers = [
    (rect: ball, color: Color(hex: 0xA9CF6E)),
    (rect: CGRect(x: 34, y: 43, width: 62, height: 60), color: Color(hex: 0x82AF4A)),
    (rect: CGRect(x: 8, y: 58, width: 66, height: 52), color: Color(hex: 0x5C8A35)),
  ]
  static let stalks = [(x: 36.0, tip: 21.0), (x: 49.0, tip: 14.0), (x: 64.0, tip: 23.0)]
  static let spore = Color(hex: 0xDE8F48)

  var body: some View {
    Canvas { context, _ in
      for stalk in Self.stalks {
        draw(stalk, in: &context)
      }
      context.clip(to: fuzzy(Self.ball))
      for layer in Self.layers {
        context.fill(fuzzy(layer.rect), with: .color(layer.color))
      }
    }
  }

  private func draw(_ stalk: (x: Double, tip: Double), in context: inout GraphicsContext) {
    let tip = CGPoint(x: stalk.x + 3, y: stalk.tip)
    var stem = Path()
    stem.move(to: CGPoint(x: stalk.x, y: 40))
    stem.addQuadCurve(to: tip, control: CGPoint(x: stalk.x, y: stalk.tip + 9))
    context.stroke(stem, with: .color(Self.spore), lineWidth: 2.2)
    let head = CGRect(x: tip.x - 3.2, y: tip.y - 5, width: 6.4, height: 10)
    context.fill(Path(ellipseIn: head), with: .color(Self.spore))
  }

  private func fuzzy(_ rect: CGRect) -> Path {
    var random = SeededRandom(state: 41)
    let spikes = 64
    var path = Path()
    for step in 0..<spikes * 2 {
      let angle = Double(step) / Double(spikes) * .pi
      let reach = step.isMultiple(of: 2) ? random.next(in: 0.4...2.8) : -0.8
      let point = CGPoint(
        x: rect.midX + cos(angle) * (rect.width / 2 + reach),
        y: rect.midY + sin(angle) * (rect.height / 2 + reach)
      )
      if step == 0 {
        path.move(to: point)
      } else {
        path.addLine(to: point)
      }
    }
    path.closeSubpath()
    return path
  }
}

@main
struct MakeIcon {
  @MainActor static func main() throws {
    let iconset = URL(filePath: CommandLine.arguments[1])
    for points in [16, 32, 128, 256, 512] {
      for scale in [1, 2] {
        let suffix = scale == 2 ? "@2x" : ""
        let file = iconset.appending(path: "icon_\(points)x\(points)\(suffix).png")
        try png(pixels: points * scale).write(to: file)
      }
    }
  }

  @MainActor static func png(pixels: Int) throws -> Data {
    let renderer = ImageRenderer(content: AppIconView())
    renderer.scale = Double(pixels) / AppIconView.side
    guard let image = renderer.cgImage,
      let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    return data
  }
}
