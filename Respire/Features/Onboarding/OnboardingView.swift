//
//  OnboardingView.swift
//  Respire
//
//  A few short screens on first launch: who's breathing, what you'd like help with, how
//  sessions work with your eyes closed, a few questions asked once so a made session
//  is safe for you, and one optional daily reminder. Every choice can be changed later
//  in Settings.
//

import SwiftUI

struct OnboardingView: View {
    var onFinish: () -> Void

    @Environment(MomentReminders.self) private var reminders
    @Environment(DharanaLibrary.self) private var gates
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SessionFocus.storageKey) private var focus: SessionFocus = .calmAnxiety
    @AppStorage(Persona.storageKey) private var persona: Persona = .adults
    @AppStorage(VoiceGuide.storageKey) private var spokenGuidance = true
    @AppStorage(Soundscape.guideKey) private var breathSound = true

    @State private var page = 0
    @State private var moment: Moment?
    @State private var start = Date.now
    @State private var conditions: Set<BreathIntake.Condition> = []
    @State private var experience: BreathIntake.Experience = .new
    @AppStorage(SafetyNotice.acknowledgedKey) private var safetyAcknowledged = false
    @State private var understood = false

    private static let pageCount = 6
    /// Straight after who's breathing, so the notice can speak to a grown-up for a child.
    private static let safetyPage = 1
    private static let aboutYouPage = 4

    var body: some View {
        ZStack {
            // The aurora, swaying slowly, behind a deep shade so the words read.
            TimelineView(.animation(minimumInterval: Theme.sceneFrameInterval, paused: reduceMotion)) { timeline in
                let time = reduceMotion ? 0 : timeline.date.timeIntervalSince(start)
                BreathWorldScene(theme: .aurora, openness: 0.35 + 0.15 * sin(time * 0.4), time: time)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            LinearGradient(colors: [.black.opacity(0.2), .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: Theme.Space.l) {
                PageDots(page: page, count: Self.pageCount)
                    .padding(.top, Theme.Space.l)
                Spacer(minLength: 0)
                Group {
                    switch page {
                    case 0: personaPage
                    case Self.safetyPage: safetyPage
                    case 2: focusPage
                    case 3: eyesClosedPage
                    case Self.aboutYouPage: aboutYouPage
                    default: reminderPage
                    }
                }
                .id(page)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .move(edge: .leading).combined(with: .opacity)))
                Spacer(minLength: 0)
                footer
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, Theme.Space.page)
            .padding(.bottom, Theme.Space.l)
        }
        .animation(.easeInOut(duration: 0.4), value: page)
        .onAppear {
            conditions = BreathIntake.rememberedConditions()
            experience = BreathIntake.rememberedExperience() ?? .new
            understood = safetyAcknowledged
        }
    }

    // MARK: - Pages

    private var personaPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("Welcome to Respire. Who's breathing?",
                    "Short guided breathing, made for each age: its sessions, its pace, and its voice. You can change this any time.")
            VStack(spacing: Theme.Space.xs) {
                ForEach(Persona.allCases) { option in
                    choice(option.title, detail: option.subtitle, symbol: option.symbol,
                           isSelected: option == persona) { persona = option }
                }
            }
        }
    }

    /// Must be acknowledged before going on: Continue waits for "I understand".
    private var safetyPage: some View {
        ScrollView {
            SafetyNoticeContent(understood: $understood, forGrownUp: persona == .kids)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var focusPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            if persona == .kids {
                heading("What would you like help with?", "Pick one. You can change it later.")
            } else {
                heading("What would you like help with?",
                        "This sets the rhythm of a quick session. Guided sessions have their own.")
            }
            VStack(spacing: Theme.Space.xs) {
                ForEach(SessionFocus.allCases) { option in
                    let words = Self.words(for: option, persona: persona)
                    choice(words.title, detail: words.detail, symbol: option.symbol,
                           isSelected: option == focus) { focus = option }
                }
            }
        }
    }

    /// Children get plain words; everyone else the rhythm it sets.
    private static func words(for focus: SessionFocus, persona: Persona) -> (title: String, detail: String) {
        guard persona == .kids else { return (focus.title, focus.recommendedPattern.summary) }
        return switch focus {
        case .calmAnxiety: ("Feel calm", "When you feel worried or wobbly")
        case .focus: ("Pay attention", "Before homework or a test")
        case .windDown: ("Get sleepy", "At bedtime")
        }
    }

    private var reminderPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("A daily reminder?",
                    "One gentle nudge a day helps make it a habit. Choose a time, or skip this.")
            VStack(spacing: Theme.Space.xs) {
                ForEach(Moment.allCases) { option in
                    choice(option.title, detail: option.explanation, symbol: option.symbol,
                           isSelected: option == moment) { moment = option == moment ? nil : option }
                }
            }
        }
    }

    /// Asked once here, so "Make my session" only asks about right now. Skippable.
    private var aboutYouPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("Anything we should know?",
                    "Tick any that apply, so sessions made for you stay safe. Asked once, kept on this iPhone.")
            ScrollView {
                VStack(spacing: Theme.Space.xs) {
                    ForEach(BreathIntake.Condition.allCases) { condition in
                        choice(condition.title, detail: nil, symbol: "heart.text.square",
                               isSelected: conditions.contains(condition)) {
                            conditions.formSymmetricDifference([condition])
                        }
                    }
                    Text("Breathwork so far")
                        .font(Theme.Typography.label)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, Theme.Space.s)
                    ForEach(BreathIntake.Experience.allCases) { option in
                        choice(option.title, detail: nil, symbol: "leaf",
                               isSelected: option == experience) { experience = option }
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var eyesClosedPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("You can close your eyes.",
                    "A calm voice settles you in, then a soft breath sound guides you: let your breath rise with it, and soften as it fades. At the end, a bell and the voice bring you back.")
            choice("Spoken guidance", detail: "A voice at the start and end, and a few quiet words along the way.",
                   symbol: "person.wave.2", isSelected: spokenGuidance) { spokenGuidance.toggle() }
            choice("Breath sound", detail: "Soft air that follows each breath. No music, no beats.",
                   symbol: "wind", isSelected: breathSound) { breathSound.toggle() }
        }
    }

    // MARK: - Pieces

    private var footer: some View {
        HStack(spacing: Theme.Space.s) {
            if page > 0 {
                Button("Back") { page -= 1 }
                    .font(Theme.Typography.label)
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(minWidth: Theme.minTapTarget, minHeight: Theme.minTapTarget)
            }
            Spacer()
            if page == Self.aboutYouPage {
                // Skipping leaves the questions for the first made session, and Settings.
                Button("Skip for now") { page += 1 }
                    .font(Theme.Typography.label)
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(minHeight: Theme.minTapTarget)
            }
            Button {
                advance()
            } label: {
                Text(page == Self.pageCount - 1 ? "Start" : "Continue")
            }
            .buttonStyle(.pill)
            .spectralEdge()
            .disabled(page == Self.safetyPage && !understood)
            .opacity(page == Self.safetyPage && !understood ? 0.5 : 1)
        }
    }

    private func advance() {
        if page == Self.safetyPage {
            guard understood else { return }
            safetyAcknowledged = true
        }
        if page == Self.aboutYouPage {
            BreathIntake.rememberProfile(conditions, experience: experience)
        }
        if page == Self.pageCount - 1, let moment {
            let gate = gates.dharana(number: moment.gate)
            Task { await reminders.setEnabled(true, for: moment, gate: gate) }
        }
        if page < Self.pageCount - 1 {
            page += 1
        } else {
            onFinish()
        }
    }

    private func heading(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text(title)
                .font(Theme.Typography.instruction)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(Theme.Typography.note)
                .lineSpacing(Theme.Typography.noteLineSpacing)
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A row of glass with an icon, a title, a line of detail, and a check when chosen.
    private func choice(_ title: String, detail: String?, symbol: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
        return Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: symbol)
                    .font(.title3)
                    .frame(width: 32)
                    .foregroundStyle(Theme.Palette.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.Typography.label)
                        .foregroundStyle(Theme.Palette.ink)
                    if let detail {
                        Text(detail)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Palette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Theme.Palette.ink : Theme.Palette.inkTertiary)
            }
            .multilineTextAlignment(.leading)
            .padding(Theme.Space.s)
            .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget)
            .background {
                IceGlass(shape: shape, frost: false)
                shape.fill(Theme.Palette.card.opacity(0.82))
            }
            .overlay {
                if isSelected { shape.strokeBorder(Theme.Palette.ink.opacity(0.6), lineWidth: 1.5) }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Where you are among the onboarding screens.
private struct PageDots: View {
    let page: Int
    let count: Int

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(.white.opacity(index == page ? 0.95 : 0.35))
                    .frame(width: index == page ? 22 : 8, height: 8)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: page)
        .accessibilityElement()
        .accessibilityLabel("Step \(page + 1) of \(count)")
    }
}

#Preview {
    OnboardingView { }
        .environment(SessionViewModel())
        .environment(MomentReminders())
        .environment(DharanaLibrary())
        .preferredColorScheme(.dark)
}
