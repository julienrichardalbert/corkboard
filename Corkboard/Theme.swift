import SwiftUI

/// Fixed colours and fonts so the board looks the same in light and dark mode.
enum Theme {
    static let cork = Color(red: 0.78, green: 0.61, blue: 0.42)
    static let corkDark = Color(red: 0.50, green: 0.35, blue: 0.20)
    static let corkLight = Color(red: 0.90, green: 0.76, blue: 0.56)
    static let ink = Color(red: 0.15, green: 0.12, blue: 0.10)
    static let headerInk = Color(red: 0.27, green: 0.18, blue: 0.10)

    // MARK: Ageing paper

    /// Fresh paper, and paper that has sat untouched for a long time.
    private static let freshPaper = (r: 1.00, g: 0.990, b: 0.960)
    private static let agedPaper = (r: 0.95, g: 0.870, b: 0.640)
    /// Paper stays fresh for this many days, then yellows...
    static let ageingStartsAfterDays = 7.0
    /// ...until it is fully aged at this many days.
    static let fullyAgedAfterDays = 60.0

    /// Paper colour for a card: yellowing the longer an open card sits in its column,
    /// and optionally tinted with its project's colour.
    static func paper(for card: Card, tint: ProjectColor? = nil) -> Color {
        var amount = 0.0
        if card.status.isOpen {
            let span = fullyAgedAfterDays - ageingStartsAfterDays
            amount = min(max((card.daysInColumn - ageingStartsAfterDays) / span, 0), 1)
        }
        return paperColor(amount, tint: tint)
    }

    private static func paperColor(_ amount: Double, tint: ProjectColor?) -> Color {
        var r = freshPaper.r + (agedPaper.r - freshPaper.r) * amount
        var g = freshPaper.g + (agedPaper.g - freshPaper.g) * amount
        var b = freshPaper.b + (agedPaper.b - freshPaper.b) * amount
        if let tint {
            let strength = 0.28
            r += (tint.rgb.r - r) * strength
            g += (tint.rgb.g - g) * strength
            b += (tint.rgb.b - b) * strength
        }
        return Color(red: r, green: g, blue: b)
    }
}

/// Cork texture: a warm base, two sizes of darker and lighter granules, and a soft vignette.
struct CorkBackground: View {
    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(Path(rect), with: .color(Theme.cork))

            var rng = SeededRandom(seed: 42)
            let area = size.width * size.height
            // Fine grain.
            for _ in 0..<Int(area / 90) {
                let x = rng.next() * size.width
                let y = rng.next() * size.height
                let r = 0.5 + rng.next() * 1.3
                let dark = rng.next() < 0.6
                let color = dark ? Theme.corkDark : Theme.corkLight
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r * (0.6 + rng.next() * 0.8))),
                    with: .color(color.opacity(0.15 + rng.next() * 0.3))
                )
            }
            // Larger, softer granules.
            for _ in 0..<Int(area / 2500) {
                let x = rng.next() * size.width
                let y = rng.next() * size.height
                let r = 2.5 + rng.next() * 4
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r * (0.5 + rng.next() * 0.7))),
                    with: .color(Theme.corkDark.opacity(0.08 + rng.next() * 0.12))
                )
            }
            // Vignette.
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            context.fill(
                Path(rect),
                with: .radialGradient(
                    Gradient(colors: [.clear, .black.opacity(0.22)]),
                    center: center,
                    startRadius: min(size.width, size.height) * 0.35,
                    endRadius: max(size.width, size.height) * 0.8
                )
            )
        }
        .ignoresSafeArea()
    }
}

/// Small deterministic generator so random-looking patterns don't flicker on redraw.
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(state >> 11) / CGFloat(1 << 53)
    }
}
