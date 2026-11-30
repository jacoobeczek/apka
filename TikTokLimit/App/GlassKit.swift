import SwiftUI
import Foundation

// MARK: - Paleta

enum Palette {
    static let midnight = Color(hex: 0x070B1F)   // tło
    static let deepSea  = Color(hex: 0x0B3556)
    static let lagoon   = Color(hex: 0x19C6B7)   // „ciecz” i stan: wszystko OK
    static let violet   = Color(hex: 0x6A5BFF)   // akcent
    static let coral    = Color(hex: 0xFF6B7A)   // limit osiągnięty
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - Tło

/// Spokojne, nieruchome tło. Szkło potrzebuje za sobą kolorów, żeby było je widać.
/// Po przekroczeniu limitu delikatnie ociepla się (turkus → koral).
struct AuroraBackground: View {
    var warm: Bool

    private static let points: [SIMD2<Float>] = [
        [0.0, 0.0], [0.5, 0.0], [1.0, 0.0],
        [0.0, 0.5], [0.55, 0.42], [1.0, 0.5],
        [0.0, 1.0], [0.5, 1.0], [1.0, 1.0]
    ]

    private static let colors: [Color] = [
        Palette.midnight, Color(hex: 0x0E1B4D), Palette.deepSea,
        Color(hex: 0x0A2F52), Color(hex: 0x127C86), Color(hex: 0x2E2A8F),
        Palette.midnight, Color(hex: 0x12306B), Color(hex: 0x4A2A86)
    ]

    var body: some View {
        ZStack {
            MeshGradient(width: 3, height: 3, points: Self.points, colors: Self.colors)
            RadialGradient(
                colors: [(warm ? Palette.coral : Palette.lagoon).opacity(0.30), .clear],
                center: UnitPoint(x: 0.5, y: 0.30),
                startRadius: 10,
                endRadius: 380
            )
            .animation(.smooth(duration: 1.2), value: warm)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Kula z „cieczą”

/// Fala rysowana od linii wody w dół.
struct WaveShape: Shape {
    var phase: Double
    var amplitude: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let baseline = amplitude * 2
        let steps = 48
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + baseline))
        for i in 0...steps {
            let progress = Double(i) / Double(steps)
            let x = rect.minX + rect.width * CGFloat(progress)
            let angle = progress * 2 * Double.pi + phase
            let y = rect.minY + baseline + amplitude * CGFloat(sin(angle))
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct AnimatedWave: View {
    var speed: Double
    var shift: Double
    var amplitude: CGFloat
    var colors: [Color]
    var paused: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            WaveShape(phase: t * speed + shift, amplitude: amplitude)
                .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
        }
    }
}

/// Główny element aplikacji: szklana kula, w której opada „ciecz” w miarę upływu limitu.
/// To jedyny ruch na ekranie. Przy włączonej opcji „Redukuj ruch” fala stoi w miejscu.
struct LiquidOrb: View {
    /// Ile „cieczy” zostało: 0 (pusta) … 1 (pełna).
    var level: Double
    var warm: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rimColors: [Color] {
        let accent: Color = warm ? Palette.coral : Palette.lagoon
        return [Color.white.opacity(0.6), Color.white.opacity(0.04), accent.opacity(0.5)]
    }

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let amp = size * 0.028
            let clamped = CGFloat(max(0, min(level, 1)))
            let offsetY = (size + amp * 2) * (1 - clamped) - amp * 2

            ZStack {
                ZStack(alignment: .top) {
                    AnimatedWave(
                        speed: 1.2, shift: 0, amplitude: amp,
                        colors: [Palette.lagoon.opacity(0.55), Palette.violet.opacity(0.45)],
                        paused: reduceMotion
                    )
                    .frame(width: size, height: size + amp * 4)
                    .offset(y: offsetY + amp)

                    AnimatedWave(
                        speed: 0.9, shift: 2.2, amplitude: amp * 1.2,
                        colors: [Palette.lagoon.opacity(0.95), Palette.violet.opacity(0.85)],
                        paused: reduceMotion
                    )
                    .frame(width: size, height: size + amp * 4)
                    .offset(y: offsetY)
                }
                .frame(width: size, height: size, alignment: .top)
                .clipShape(Circle())
                .animation(.smooth(duration: 1.4), value: offsetY)

                // Soczewka Liquid Glass nad cieczą
                Circle()
                    .fill(Color.clear)
                    .glassEffect(.clear, in: Circle())

                // Cienka krawędź
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: rimColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            }
            .frame(width: size, height: size)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Drobne elementy szklane

/// Szklana „pigułka” ze stanem.
struct Chip: View {
    let text: String
    var dot: Color?

    var body: some View {
        HStack(spacing: 8) {
            if let dot {
                Circle().fill(dot).frame(width: 8, height: 8)
            }
            Text(text)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .glassEffect(.regular, in: Capsule())
    }
}

/// Okrągły szklany przycisk (+ / −).
struct StepperButton: View {
    let systemName: String
    let label: String
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 26, height: 26)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .disabled(disabled)
        .accessibilityLabel(label)
    }
}
