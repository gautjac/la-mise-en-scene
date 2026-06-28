import SwiftUI

// MARK: - StageVisualization
//
// The simulated light board: a velvet stage with a spotlight per light. Each
// spot glows in its light's live colour & brightness, so a cue or spectacle is
// fully demoable with no bulbs at all. It also doubles as a live monitor when
// real HomeKit lights are connected.
struct StageVisualization: View {
    @ObservedObject var board: LightBoard
    var compact: Bool = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Velvet back wall + floor.
                LinearGradient(colors: [Stage.velvet, Stage.deskBlack],
                               startPoint: .top, endPoint: .bottom)
                // Floor sheen.
                Ellipse()
                    .fill(RadialGradient(colors: [Color.white.opacity(0.05), .clear],
                                         center: .center, startRadius: 4, endRadius: geo.size.width * 0.7))
                    .frame(height: geo.size.height * 0.5)
                    .offset(y: geo.size.height * 0.34)

                // Spotlights.
                let cols = max(1, min(4, board.lights.count))
                let spacing = geo.size.width / CGFloat(cols + 1)
                ForEach(Array(board.lights.enumerated()), id: \.element.id) { idx, light in
                    let col = idx % cols
                    let row = idx / cols
                    let x = spacing * CGFloat(col + 1)
                    let rows = Int(ceil(Double(board.lights.count) / Double(cols)))
                    let yStep = geo.size.height / CGFloat(rows + 1)
                    let y = yStep * CGFloat(row + 1)
                    Spotlight(light: light, beamHeight: geo.size.height)
                        .position(x: x, y: y)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: compact ? 18 : 26, style: .continuous))
        }
        .frame(height: compact ? 180 : 300)
    }
}

private struct Spotlight: View {
    @ObservedObject var light: StageLight
    let beamHeight: CGFloat

    var body: some View {
        let c = light.displayColor
        let lit = light.isOn && light.brightness > 0.01
        ZStack {
            // Light cone / beam.
            if lit {
                Triangle()
                    .fill(LinearGradient(colors: [c.opacity(0.45 * light.brightness), .clear],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 70, height: min(150, beamHeight * 0.5))
                    .blur(radius: 10)
                    .offset(y: min(150, beamHeight * 0.5) / 2)
            }
            // The lamp head + halo.
            Circle()
                .fill(c)
                .frame(width: 26, height: 26)
                .shadow(color: lit ? c.opacity(0.9) : .clear, radius: lit ? 18 : 0)
                .overlay(
                    Circle().stroke(Color.white.opacity(lit ? 0.5 : 0.12), lineWidth: 1.5)
                )
            // Fixture body.
            Circle()
                .stroke(Stage.brassDim, lineWidth: 2)
                .frame(width: 34, height: 34)
            if !light.isReachable {
                Image(systemName: "wifi.slash")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.red.opacity(0.8))
                    .offset(x: 16, y: -16)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: light.brightness)
        .animation(.easeInOut(duration: 0.25), value: light.hue)
        .animation(.easeInOut(duration: 0.25), value: light.isOn)
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
