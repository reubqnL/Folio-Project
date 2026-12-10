import SwiftUI

/// A restrained lock-screen flourish: a warm central lock with a few quiet
/// particles drifting outward. Motion stops when the system requests Reduce
/// Motion; the lock remains the clear focus either way.
struct EncryptedLockHero: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let elapsed = timeline.date.timeIntervalSinceReferenceDate
                let particleCount = 24
                let goldenAngle = 2.399963229728653

                for index in 0..<particleCount {
                    let seed = Double(index) / Double(particleCount)
                    let progress = (elapsed * 0.12 + seed).truncatingRemainder(dividingBy: 1)
                    let angle = Double(index) * goldenAngle + sin(elapsed * 0.3 + Double(index)) * 0.08
                    let radius = 34 + progress * 72
                    let diameter = 1.6 + (1 - progress) * 1.2
                    let point = CGPoint(
                        x: center.x + cos(angle) * radius,
                        y: center.y + sin(angle) * radius * 0.68
                    )
                    let dot = CGRect(x: point.x - diameter / 2, y: point.y - diameter / 2,
                                     width: diameter, height: diameter)
                    context.fill(Path(ellipseIn: dot), with: .color(FolioStyle.gold.opacity(0.68 * (1 - progress))))
                }
            }
            .overlay {
                ZStack {
                    Circle()
                        .fill(FolioStyle.gold.opacity(0.075))
                        .frame(width: 98, height: 98)
                    Circle()
                        .stroke(FolioStyle.gold.opacity(0.3), lineWidth: 1)
                        .frame(width: 98, height: 98)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(FolioStyle.gold)
                        .shadow(color: FolioStyle.gold.opacity(0.45), radius: 16)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Encrypted project locked")
    }
}
