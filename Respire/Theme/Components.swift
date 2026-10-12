//
//  Components.swift
//  Respire
//
//  Small, reusable pieces of the visual system (from Mindful Prism). When to use each:
//
//  - `paperBackground()`  every full screen and sheet: a dim, slowly drifting field of
//                         spectrum colour, with a faint light leak. The breath worlds
//                         are kept for sessions, so they feel new when one begins.
//  - `spectralEdge()`     a thin rainbow rim: marks the one action that refracts
//                         (beginning a session).
//  - `card()`             one pane of icy glass for content that belongs together.
//  - `IceGlass`           the glass itself: frosted blur, cool tint, specular rim,
//                         a faint prismatic edge, and Metal-drawn frost crystals.
//  - `.pill`              the primary action on a screen. Solid ink capsule.
//  - `.tool`              secondary tools. Quiet glass circle.
//  - `Rule`               separating sections inside a card.
//
import SwiftUI

// MARK: - Background

extension View {
    /// The room: deep paper with dim pools of the spectrum drifting slowly through it,
    /// and light refracting in from the top corner. Nothing in it competes with the
    /// cards, so their words read the same on every screen.
    func paperBackground() -> some View {
        background {
            ZStack(alignment: .topTrailing) {
                Theme.Palette.paper
                AmbientField()
                LightLeak()
            }
            .ignoresSafeArea()
        }
    }

    /// A thin spectrum rim around a capsule, with a soft glow. Shows only when enabled.
    func spectralEdge(_ isOn: Bool = true) -> some View {
        modifier(SpectralEdge(isOn: isOn))
    }
}

/// Dim pools of the spectrum that drift so slowly they're felt more than seen: each
/// takes a minute or two to wander and come back. Still with Reduce Motion.
private struct AmbientField: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let colors: [Color] = [
        Theme.prism[5].opacity(0.20), .clear, Theme.prism[3].opacity(0.15),
        .clear, Theme.prism[4].opacity(0.12), .clear,
        Theme.prism[1].opacity(0.10), .clear, Theme.prism[6].opacity(0.18),
    ]

    var body: some View {
        // Six frames a second is plenty for motion this slow (a few points a second), and
        // every glass pane above re-blurs on each frame, so fewer frames matter.
        TimelineView(.animation(minimumInterval: 1.0 / 6, paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            MeshGradient(width: 3, height: 3, points: Self.points(at: t), colors: Self.colors)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Corners stay put; the middle of each edge slides along it and the centre wanders.
    private static func points(at t: TimeInterval) -> [SIMD2<Float>] {
        func wave(_ period: Double, _ amount: Double) -> Float { Float(amount * sin(t * 2 * .pi / period)) }
        return [
            [0, 0], [0.5 + wave(97, 0.18), 0], [1, 0],
            [0, 0.5 + wave(113, 0.16)], [0.5 + wave(71, 0.14), 0.5 + wave(89, 0.12)], [1, 0.5 + wave(127, 0.16)],
            [0, 1], [0.5 + wave(103, 0.18), 1], [1, 1],
        ]
    }
}

/// Decorative. Low enough opacity that text over it keeps its contrast.
private struct LightLeak: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: Theme.rainbow, startPoint: .leading, endPoint: .trailing))
            .frame(width: 420, height: 120)
            .rotationEffect(.degrees(-28))
            .blur(radius: 70)
            .opacity(colorScheme == .dark ? 0.26 : 0.22)
            .offset(x: 140, y: -30)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct SpectralEdge: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        let gradient = AngularGradient(colors: Theme.rainbow + [Theme.rainbow[0]], center: .center)
        content
            .background {
                if isOn {
                    Capsule()
                        .fill(gradient)
                        .blur(radius: 10)
                        .opacity(0.45)
                        .padding(4)
                        .offset(y: 4)
                        .accessibilityHidden(true)
                }
            }
            .overlay {
                if isOn {
                    Capsule()
                        .strokeBorder(gradient, lineWidth: 1.5)
                        .accessibilityHidden(true)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: isOn)
    }
}

extension View {

    /// One pane of icy glass. `stacked` tucks two faint sheets behind it.
    /// `glow` washes a corner of the card in a hue.
    func card(padding: CGFloat = Theme.Space.m, stacked: Bool = false, glow: Color? = nil) -> some View {
        modifier(CardModifier(padding: padding, stacked: stacked, glow: glow))
    }
}

private struct CardModifier: ViewModifier {
    let padding: CGFloat
    let stacked: Bool
    let glow: Color?

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
        content
            .padding(padding)
            .background {
                ZStack {
                    if stacked {
                        // Two sheets peeking out below, narrower as they go back.
                        IceGlass(shape: shape, frost: false)
                            .opacity(0.45)
                            .padding(.horizontal, 20)
                            .offset(y: 16)
                        IceGlass(shape: shape, frost: false)
                            .opacity(0.75)
                            .padding(.horizontal, 10)
                            .offset(y: 8)
                    }
                    // Cards hold text, so they carry no frost texture, and a charcoal scrim
                    // keeps contrast at WCAG AA whatever bright world sits behind them.
                    IceGlass(shape: shape, frost: false)
                    shape.fill(Theme.Palette.card.opacity(0.82))
                    if let glow {
                        shape.fill(
                            RadialGradient(
                                colors: [glow.opacity(0.16), glow.opacity(0)],
                                center: .topTrailing,
                                startRadius: 0,
                                endRadius: 320
                            )
                        )
                    }
                }
                .accessibilityHidden(true)
            }
    }
}

// MARK: - Ice glass

/// A pane of icy glass in any shape: frosted blur of what's behind, a cool tint,
/// a highlight band across the top, a specular rim brighter at the top-left, a
/// faint rainbow at the edge where light refracts, and frost crystals drawn by
/// the `frost` Metal shader. With Reduce Transparency it becomes a solid pane.
struct IceGlass<S: InsettableShape>: View {
    let shape: S
    var frost = true

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            shape.fill(Theme.Palette.card)
                .overlay(shape.strokeBorder(.white.opacity(0.12), lineWidth: 1))
        } else {
            ZStack {
                shape.fill(.ultraThinMaterial)
                // Cool, icy tint.
                shape.fill(
                    LinearGradient(
                        colors: [Color(red: 0.75, green: 0.88, blue: 1.0).opacity(0.10), Color(red: 0.6, green: 0.7, blue: 0.9).opacity(0.03)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                // Light catching the top of the pane.
                shape.fill(
                    LinearGradient(
                        stops: [.init(color: .white.opacity(0.10), location: 0), .init(color: .white.opacity(0), location: 0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                if frost {
                    GeometryReader { geo in
                        Rectangle()
                            .colorEffect(ShaderLibrary.frost(.float2(geo.size.width, geo.size.height), .float(7)))
                    }
                    .clipShape(shape)
                    .blendMode(.plusLighter)
                }
                // Prismatic edge: a hint of rainbow where light bends at the rim.
                shape.strokeBorder(AngularGradient(colors: Theme.prism + [Theme.prism[0]], center: .center), lineWidth: 1.5)
                    .blur(radius: 1.5)
                    .opacity(0.35)
                // Specular rim, bright at the top-left like light on an ice edge.
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.55), .white.opacity(0.08), .white.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            }
            .compositingGroup()
            .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
        }
    }
}

// MARK: - Buttons

/// Solid ink capsule. The one primary action on a screen.
struct PillButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.Palette.onInk)
            .padding(.horizontal, Theme.Space.l)
            .frame(minHeight: Theme.minTapTarget + 4)
            .background(Theme.Palette.ink, in: Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.3)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
            .contentShape(Capsule())
    }
}

/// A quiet glass circle holding one symbol. For secondary tools.
struct ToolButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = Theme.minTapTarget

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.Palette.ink)
            .frame(width: size, height: size)
            .background { IceGlass(shape: Circle(), frost: false).opacity(configuration.isPressed ? 0.6 : 1) }
            .opacity(isEnabled ? 1 : 0.35)
            .contentShape(Circle())
    }
}

/// A session control: a larger circle with its name written underneath, on a dark
/// backing so it can be found over bright scenes. The name is tappable too.
struct SessionControl: View {
    let title: String
    let systemImage: String
    var action: () -> Void

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 56

    var body: some View {
        Button(action: action) {
            VStack(spacing: Theme.Space.xxs) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(.black.opacity(0.4), in: Circle())
                    .overlay { Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1) }
                Text(title)
                    .font(Theme.Typography.label)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Theme.Space.xs)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.4), in: Capsule())
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
}

extension ButtonStyle where Self == ToolButtonStyle {
    static var tool: ToolButtonStyle { ToolButtonStyle() }
}

// MARK: - Rule

/// A hairline. The default separator between sections.
struct Rule: View {
    var body: some View {
        Rectangle()
            .fill(Theme.Palette.rule)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}
