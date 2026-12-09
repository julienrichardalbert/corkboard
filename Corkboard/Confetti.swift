import SwiftUI

/// A one-shot burst of paper confetti that starts at `origin` and falls with gravity.
struct ConfettiView: View {
    let start: Date
    let origin: CGPoint

    static let duration: Double = 2.4
    private let count = 110
    private let palette: [Color] = [
        Color(red: 0.95, green: 0.30, blue: 0.30),
        Color(red: 0.98, green: 0.75, blue: 0.15),
        Color(red: 0.25, green: 0.70, blue: 0.40),
        Color(red: 0.25, green: 0.55, blue: 0.95),
        Color(red: 0.75, green: 0.40, blue: 0.90),
        Color(red: 1.00, green: 0.55, blue: 0.75),
    ]

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            Canvas { context, _ in
                guard t >= 0, t < Self.duration else { return }
                var rng = SeededRandom(seed: UInt64(start.timeIntervalSince1970 * 1000))
                let fade = min(1, (Self.duration - t) / 0.6)

                for _ in 0..<count {
                    // Every particle draws the same number of random values so the
                    // sequence (and the particle) stays the same from frame to frame.
                    let angle = -Double.pi / 2 + (Double(rng.next()) - 0.5) * 2.4
                    let speed = 320 + Double(rng.next()) * 520
                    let spinRate = 3 + Double(rng.next()) * 9
                    let flutter = 4 + Double(rng.next()) * 6
                    let w = 5 + Double(rng.next()) * 4
                    let h = 8 + Double(rng.next()) * 6
                    let color = palette[Int(rng.next() * CGFloat(palette.count)) % palette.count]

                    // Air drag slows the initial burst; gravity pulls everything down.
                    let drag = 2.2
                    let travel = (1 - exp(-drag * t)) / drag
                    let x = Double(origin.x) + cos(angle) * speed * travel
                    let y = Double(origin.y) + sin(angle) * speed * travel + 260 * t * t

                    var piece = context
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: .radians(spinRate * t))
                    piece.scaleBy(x: 1, y: cos(flutter * t))
                    piece.fill(
                        Path(CGRect(x: -w / 2, y: -h / 2, width: w, height: h)),
                        with: .color(color.opacity(fade))
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}
