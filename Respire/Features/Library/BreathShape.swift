//
//  BreathShape.swift
//  Respire
//
//  One breath drawn as a line: up for the in-breath, level for the hold, down for
//  the out-breath, level for the rest. On the chosen rhythm a point of light
//  travels it in real time.
//

import SwiftUI

extension BreathPattern {
    /// Each rhythm takes a hue from the prism, so it's recognizable everywhere it appears.
    var hue: Color {
        switch id {
        case BreathPattern.calm.id: Theme.prism[5]
        case BreathPattern.unwind.id: Theme.prism[2]
        case BreathPattern.box.id: Theme.prism[4]
        case BreathPattern.relaxing478.id: Theme.prism[6]
        case BreathPattern.coherent.id: Theme.prism[3]
        default: Theme.prism[1]
        }
    }

    /// Lung volume (0...1) at `t` seconds into one cycle, using the engine's own easing.
    func openness(at t: TimeInterval) -> Double {
        var remaining = min(max(t, 0), cycleDuration)
        for phase in BreathPhase.allCases {
            let duration = duration(of: phase)
            guard duration > 0 else { continue }
            if remaining <= duration {
                return BreathEngine.lungVolume(for: phase, progress: remaining / duration)
            }
            remaining -= duration
        }
        return 0
    }
}

struct BreathShape: View {
    let pattern: BreathPattern
    var isLive = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The line is drawn once; only the travelling point redraws each frame.
        Canvas { context, size in
            let hue = pattern.hue
            let line = linePath(in: size)
            let inset = Self.inset
            // A soft glow under the line, then the line itself.
            var fill = line
            fill.addLine(to: CGPoint(x: size.width - inset, y: size.height - inset))
            fill.addLine(to: CGPoint(x: inset, y: size.height - inset))
            fill.closeSubpath()
            context.fill(fill, with: .linearGradient(Gradient(colors: [hue.opacity(0.25), .clear]),
                                                     startPoint: CGPoint(x: 0, y: inset), endPoint: CGPoint(x: 0, y: size.height - inset)))
            context.stroke(line, with: .color(hue.opacity(0.9)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .overlay {
            if isLive {
                TimelineView(.animation(minimumInterval: Theme.detailFrameInterval, paused: reduceMotion)) { timeline in
                    Canvas { context, size in
                        let cycle = max(pattern.cycleDuration, 0.1)
                        let hue = pattern.hue
                        let t = reduceMotion ? pattern.inhale : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
                        let dot = point(at: t, in: size)
                        context.fill(Path(ellipseIn: CGRect(x: dot.x - 9, y: dot.y - 9, width: 18, height: 18)),
                                     with: .radialGradient(Gradient(colors: [hue.opacity(0.7), .clear]), center: dot, startRadius: 0, endRadius: 9))
                        context.fill(Path(ellipseIn: CGRect(x: dot.x - 3.5, y: dot.y - 3.5, width: 7, height: 7)), with: .color(.white))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private static let inset = 6.0

    private func point(at t: Double, in size: CGSize) -> CGPoint {
        let inset = Self.inset
        let cycle = max(pattern.cycleDuration, 0.1)
        let top = inset, bottom = size.height - inset
        return CGPoint(x: inset + (size.width - inset * 2) * t / cycle, y: bottom - (bottom - top) * pattern.openness(at: t))
    }

    private func linePath(in size: CGSize) -> Path {
        let cycle = max(pattern.cycleDuration, 0.1)
        var line = Path()
        line.move(to: point(at: 0, in: size))
        for step in 1...80 {
            line.addLine(to: point(at: cycle * Double(step) / 80, in: size))
        }
        return line
    }
}

/// A small dot that breathes at the rhythm's real pace: it swells for the in-breath,
/// rests through a hold, and shrinks for the out-breath. Sits beside the timings so
/// the numbers can be felt as well as read.
struct BreathPulse: View {
    let pattern: BreathPattern
    var size: CGFloat = 14

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: Theme.detailFrameInterval, paused: reduceMotion)) { timeline in
            let cycle = max(pattern.cycleDuration, 0.1)
            let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
            let openness = reduceMotion ? 0.6 : pattern.openness(at: t)
            ZStack {
                Circle()
                    .fill(pattern.hue.opacity(0.25))
                    .frame(width: size, height: size)
                Circle()
                    .fill(pattern.hue)
                    .frame(width: size * (0.35 + 0.65 * openness), height: size * (0.35 + 0.65 * openness))
            }
            .frame(width: size, height: size)
        }
        .accessibilityHidden(true)
    }
}

/// The rhythm in plain timings, with a dot breathing at its pace.
struct RhythmTiming: View {
    let pattern: BreathPattern

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            BreathPulse(pattern: pattern, size: 12)
            Text(pattern.timingLabel)
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.Palette.inkSecondary)
        }
    }
}
