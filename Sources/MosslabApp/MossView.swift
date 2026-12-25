import SwiftUI

struct MossView: View, Animatable {
  static let sidebar = CGSize(width: 250, height: 96)
  static let seed: UInt64 = 7

  nonisolated var growth: Double
  let palette: Palette
  var origin = 0.0

  nonisolated var animatableData: Double {
    get { growth }
    set { growth = newValue }
  }

  var body: some View {
    Canvas { context, size in
      for (layer, color) in palette.mossLayers.enumerated() {
        var random = SeededRandom(state: Self.seed &+ UInt64(layer) &* 101 &+ UInt64(origin))
        drawStalks(in: &context, size: size, layer: layer, random: &random)
        drawMound(in: &context, size: size, layer: layer, color: color, random: &random)
      }
    }
    .accessibilityHidden(true)
  }

  private func ridge(at x: Double, size: CGSize, layer: Int) -> Double {
    let position = origin + x
    let phase = Double(Self.seed) + Double(layer) * 2.1
    let wave = 0.62 + 0.22 * sin(position / 47 + phase) + 0.12 * sin(position / 19 + phase * 1.7)
    let depth = 1 - Double(layer) * 0.24
    let hills = hillHeight(at: position, tallest: size.height)
    return size.height - hills * wave * depth * (0.3 + 0.6 * growth)
  }

  private func hillHeight(at position: Double, tallest: Double) -> Double {
    let progress = min(1, max(0, (position - Self.sidebar.width) / 260))
    let eased = progress * progress * (3 - 2 * progress)
    return Self.sidebar.height + (tallest - Self.sidebar.height) * eased
  }

  private func drawMound(
    in context: inout GraphicsContext,
    size: CGSize,
    layer: Int,
    color: Color,
    random: inout SeededRandom
  ) {
    var mound = Path()
    mound.move(to: CGPoint(x: 0, y: size.height))
    for x in stride(from: 0, through: size.width + 4, by: 4) {
      mound.addLine(to: CGPoint(x: x, y: ridge(at: x, size: size, layer: layer)))
    }
    mound.addLine(to: CGPoint(x: size.width + 4, y: size.height))
    mound.closeSubpath()
    context.fill(mound, with: .color(color))

    var edge = Path()
    var light = Path()
    var shade = Path()
    for _ in 0..<Int(size.width * 1.6) {
      let x = random.next(in: 0...size.width)
      let depth = random.next(in: 0...1)
      let length = random.next(in: 3...6)
      let top = ridge(at: x, size: size, layer: layer)
      let base = CGPoint(x: x, y: top + 1 + depth * depth * (size.height - top))
      let tuft = tuft(at: base, length: length)
      if depth < 0.3 {
        edge.addPath(tuft)
      } else if random.next(in: 0...1) < 0.5 {
        light.addPath(tuft)
      } else {
        shade.addPath(tuft)
      }
    }
    let stroke = StrokeStyle(lineWidth: 1.3, lineCap: .round)
    context.stroke(shade, with: .color(.black.opacity(0.13)), style: stroke)
    context.stroke(light, with: .color(.white.opacity(0.13)), style: stroke)
    context.stroke(edge, with: .color(color), style: stroke)
  }

  private func tuft(at base: CGPoint, length: Double) -> Path {
    var path = Path()
    for angle in [-0.9, -0.3, 0.3, 0.9] {
      path.move(to: base)
      path.addLine(
        to: CGPoint(x: base.x + sin(angle) * length, y: base.y - cos(angle) * length)
      )
    }
    return path
  }

  private func drawStalks(
    in context: inout GraphicsContext,
    size: CGSize,
    layer: Int,
    random: inout SeededRandom
  ) {
    var stalks = Path()
    var tips = Path()
    for _ in 0..<Int(size.width / 34) {
      let x = random.next(in: 6...max(7, size.width - 6))
      let height = random.next(in: 9...20) * (0.4 + 0.8 * growth)
      let lean = random.next(in: -5...5)
      let base = CGPoint(x: x, y: ridge(at: x, size: size, layer: layer) + 3)
      let tip = CGPoint(x: x + lean, y: base.y - height)
      stalks.move(to: base)
      stalks.addQuadCurve(to: tip, control: CGPoint(x: x, y: tip.y + height * 0.3))
      tips.addEllipse(in: CGRect(x: tip.x - 1.6, y: tip.y - 3, width: 3.2, height: 5.5))
    }
    context.stroke(stalks, with: .color(palette.spore.opacity(0.7)), lineWidth: 0.9)
    context.fill(tips, with: .color(palette.spore))
  }
}

struct SeededRandom {
  var state: UInt64

  mutating func next(in range: ClosedRange<Double>) -> Double {
    state &+= 0x9E37_79B9_7F4A_7C15
    var value = state
    value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
    value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
    value ^= value >> 31
    let fraction = Double(value >> 11) / Double(1 << 53)
    return range.lowerBound + fraction * (range.upperBound - range.lowerBound)
  }
}
