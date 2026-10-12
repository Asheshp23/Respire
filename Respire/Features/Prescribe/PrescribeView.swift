//
//  PrescribeView.swift
//  Respire
//
//  "Make my session": a short check-in, one question a page, then a session made for
//  this moment. Safety comes first: anything urgent stops here with a word to get help,
//  and health answers shape what's offered. Health and experience are asked once (in
//  onboarding or Settings) and only the moment's questions each time. The common answer
//  is always one tap, choices are pre-picked from what came before, and a review page
//  shows everything before it's made. The session shows exactly what will happen and
//  what the safety rules changed before it begins, and ends with a journal prompt.
//

import SwiftUI

struct PrescribeView: View {
    @AppStorage(Persona.storageKey) private var persona: Persona = .adults
    @AppStorage(BreathIntake.remembersKey) private var remembersHealth = true
    @AppStorage(BreathIntake.profileDoneKey) private var profileDone = false
    @AppStorage("session.minutes") private var preferredMinutes = 3

    private enum Step: Int, CaseIterable { case safety, health, feeling, need, setup, review }
    private enum Stage: Hashable { case asking, making, ready(BreathPrescription), stop }

    @State private var intake = BreathIntake()
    @State private var step = Step.safety
    @State private var stage = Stage.asking
    @State private var practicing: BreathPrescription?
    /// Fixed when the check-in opens, so saving health answers midway doesn't shift the pages.
    @State private var asksHealth = true
    /// Nothing is pre-picked for how you feel; it has to be yours.
    @State private var hasChosenFeeling = false
    /// Once the goal is picked by hand, a new feeling no longer suggests one.
    @State private var hasChosenGoal = false
    /// Editing from the review page goes straight back to it.
    @State private var isEditingFromReview = false

    /// The health page only shows until it's been answered and saved.
    private var steps: [Step] { Step.allCases.filter { $0 != .health || asksHealth } }
    private var index: Int { steps.firstIndex(of: step) ?? 0 }

    var body: some View {
        Group {
            switch stage {
            case .asking: asking
            case .making: MakingView()
            case .ready(let prescription): ready(prescription)
            case .stop: stop
            }
        }
        .animation(.easeInOut(duration: 0.35), value: stage)
        .animation(.easeInOut(duration: 0.35), value: step)
        .paperBackground()
        .navigationTitle("Make my session")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $practicing) { prescription in
            PrescribedSessionView(prescription: prescription)
        }
        .onAppear {
            guard stage == .asking, step == .safety else { return }
            asksHealth = !(profileDone && remembersHealth)
            if remembersHealth {
                intake.conditions = BreathIntake.rememberedConditions()
                intake.experience = BreathIntake.rememberedExperience() ?? intake.experience
            }
            if BreathIntake.minuteChoices.contains(preferredMinutes) { intake.minutes = preferredMinutes }
        }
    }

    // MARK: - Asking

    private var asking: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    page
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, Theme.Space.m)
                .id(step)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .opacity))
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            footer
        }
        .padding(.horizontal, Theme.Space.page)
        .padding(.vertical, Theme.Space.s)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
    }

    /// Back, where you are, and how many pages are left.
    private var header: some View {
        HStack(spacing: Theme.Space.s) {
            if index > 0 {
                Button { back() } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.tool)
                    .accessibilityLabel("Back")
                    .transition(.opacity)
            }
            HStack(spacing: Theme.Space.xxs) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule()
                        .fill(i <= index ? AnyShapeStyle(Theme.Palette.ink) : AnyShapeStyle(Theme.Palette.ink.opacity(0.18)))
                        .frame(height: 4)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(index + 1) of \(steps.count)")
            Text("\(index + 1) of \(steps.count)")
                .font(Theme.Typography.caption.monospacedDigit())
                .foregroundStyle(Theme.Palette.inkSecondary)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var page: some View {
        switch step {
        case .safety: safetyPage
        case .health: healthPage
        case .feeling: feelingPage
        case .need: needPage
        case .setup: setupPage
        case .review: reviewPage
        }
    }

    // MARK: Pages

    private var safetyPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("Before we begin", "A quick check that breathwork is right for this moment.")
            VStack(alignment: .leading, spacing: 0) {
                Text("Is any of this happening right now?")
                    .font(Theme.Typography.label)
                    .foregroundStyle(Theme.Palette.ink)
                    .padding(.bottom, Theme.Space.xs)
                ForEach(BreathIntake.RedFlag.allCases) { flag in
                    // Any one of these stops here, so it's a door, not a checkbox.
                    Button {
                        intake.redFlags = [flag]
                        stage = .stop
                    } label: {
                        HStack(spacing: Theme.Space.s) {
                            Image(systemName: flag.symbol)
                                .foregroundStyle(Theme.Palette.pulse)
                                .frame(width: 24)
                            Text(flag.title)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Text("Get help")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Palette.inkSecondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.Palette.inkTertiary)
                        }
                        .font(Theme.Typography.note)
                        .foregroundStyle(Theme.Palette.ink)
                        .frame(minHeight: Theme.minTapTarget + 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Stops here and shows where to get help")
                    if flag != BreathIntake.RedFlag.allCases.last { Rule() }
                }
            }
            .card(padding: Theme.Space.m)

            Label("Only breathe along somewhere safe: not while driving, and not in or near water.",
                  systemImage: "checkmark.shield")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if !asksHealth {
                // Health was answered once already; a quiet way to change it for today.
                HStack(spacing: Theme.Space.s) {
                    Image(systemName: "heart.text.square")
                    Text(intake.conditions.isEmpty ? "Using your saved answers: no health notes"
                         : "Using your saved health answers (\(intake.conditions.count))")
                    Spacer(minLength: 0)
                    Button("Change") { asksHealth = true }
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Palette.ink)
                        .frame(minHeight: Theme.minTapTarget)
                }
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.inkSecondary)
            }
        }
    }

    private var healthPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("Anything we should know?", "This shapes what's safe for you, like whether to hold the breath. Skip it if none apply.")
            VStack(spacing: Theme.Space.xs) {
                ForEach(BreathIntake.Condition.allCases) { condition in
                    row(condition.title, symbol: "heart.text.square", isOn: intake.conditions.contains(condition), isMulti: true) {
                        intake.conditions.formSymmetricDifference([condition])
                    }
                }
            }
            subheading("Breathwork so far")
            Picker("Breathwork so far", selection: $intake.experience) {
                ForEach(BreathIntake.Experience.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Toggle("Remember these, so I'm not asked each time", isOn: $remembersHealth)
                .font(Theme.Typography.note)
                .foregroundStyle(Theme.Palette.ink)
                .padding(.top, Theme.Space.xs)
        }
    }

    private var feelingPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("How are you feeling?", "Pick the closest. There's no wrong answer.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: Theme.Space.xs)], spacing: Theme.Space.xs) {
                ForEach(BreathIntake.Feeling.allCases) { feeling in
                    tile(feeling.title, symbol: feeling.symbol, isOn: hasChosenFeeling && intake.feeling == feeling) {
                        choose(feeling)
                    }
                }
            }
            if hasChosenFeeling, intake.feeling != .okay {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    subheading("How strong?")
                    HStack(spacing: Theme.Space.xxs) {
                        ForEach(Self.strengths, id: \.value) { strength in
                            let isOn = intake.intensity == strength.value
                            Button {
                                intake.intensity = strength.value
                            } label: {
                                Capsule()
                                    .fill(strength.value <= intake.intensity ? AnyShapeStyle(Theme.Palette.ink) : AnyShapeStyle(Theme.Palette.ink.opacity(0.15)))
                                    .frame(height: 10 + CGFloat(strength.value))
                                    .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(strength.title)
                            .accessibilityAddTraits(isOn ? .isSelected : [])
                        }
                    }
                    Text(Self.strengthTitle(intake.intensity))
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.inkSecondary)
                        .contentTransition(.opacity)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if hasChosenFeeling, intake.isPanicking {
                Label("We'll keep it simple: slow, long out-breaths and no holds.", systemImage: "heart")
                    .font(Theme.Typography.note)
                    .foregroundStyle(Theme.Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .card(padding: Theme.Space.m, glow: Theme.prism[3])
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: hasChosenFeeling)
        .animation(.easeInOut(duration: 0.25), value: intake.intensity)
    }

    private var needPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("What would help most?", hasChosenGoal ? nil : "We've picked one from how you feel. Change it if you like.")
            VStack(spacing: Theme.Space.xs) {
                ForEach(BreathIntake.Goal.allCases) { goal in
                    row(goal.title, symbol: goal.symbol, isOn: intake.goal == goal) {
                        intake.goal = goal
                        hasChosenGoal = true
                    }
                }
            }
            subheading("What's coming up next?")
            chips(BreathIntake.Next.allCases, title: \.title, symbol: \.symbol, selection: $intake.next)
        }
    }

    private var setupPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("How long, and where?", nil)
            HStack(spacing: Theme.Space.xs) {
                ForEach(BreathIntake.minuteChoices, id: \.self) { minutes in
                    let isOn = intake.minutes == minutes
                    Button {
                        intake.minutes = minutes
                    } label: {
                        VStack(spacing: 0) {
                            Text("\(minutes)")
                                .font(.system(.title, design: .rounded, weight: .light))
                            Text("min")
                                .font(Theme.Typography.caption)
                        }
                        .foregroundStyle(isOn ? Theme.Palette.onInk : Theme.Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 72)
                        .background { selectable(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous), isOn: isOn) }
                        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(minutes) minutes")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            subheading("Where are you?")
            chips(BreathIntake.Setting.allCases, title: \.title, symbol: \.symbol, selection: $intake.setting)
            Toggle(isOn: $intake.noseIsClear) {
                Label("I can breathe comfortably through my nose", systemImage: "nose")
            }
            .font(Theme.Typography.note)
            .foregroundStyle(Theme.Palette.ink)
            .card(padding: Theme.Space.m)
            .padding(.top, Theme.Space.xs)
        }
    }

    private var reviewPage: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("Here's what we'll make it from", "Tap anything to change it.")
            VStack(spacing: 0) {
                summary("Feeling", symbol: intake.feeling.symbol, value: feelingSummary, step: .feeling)
                Rule()
                summary("Help with", symbol: intake.goal.symbol, value: needSummary, step: .need)
                Rule()
                summary("Time and place", symbol: "clock", value: setupSummary, step: .setup)
                Rule()
                summary("Health", symbol: "heart.text.square", value: healthSummary, step: .health)
            }
            .card(padding: Theme.Space.m)

            subheading("Anything else? (optional)")
            TextField("For example: big meeting in ten minutes, can't stop overthinking", text: $intake.note, axis: .vertical)
                .lineLimit(2...5)
                .padding(Theme.Space.m)
                .background { selectable(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous), isOn: false) }
                .onChange(of: intake.note) { _, note in
                    if note.count > BreathIntake.noteLimit { intake.note = String(note.prefix(BreathIntake.noteLimit)) }
                }
            Label(PrescriptionGenerator.isModelAvailable
                  ? "Made on this iPhone. Nothing you write leaves it."
                  : "Apple Intelligence isn't on, so Respire will choose from its own sessions.",
                  systemImage: "lock")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Moving through

    private var footer: some View {
        Button {
            advance()
        } label: {
            Text(primaryTitle).frame(maxWidth: .infinity)
        }
        .buttonStyle(.pill)
        .spectralEdge(step == .review)
        .disabled(step == .feeling && !hasChosenFeeling)
    }

    private var primaryTitle: String {
        switch step {
        case .safety: "None of these. I'm somewhere safe"
        case .health: intake.conditions.isEmpty ? "None apply" : "Continue"
        case .review: "Make my session"
        default: isEditingFromReview ? "Done" : "Continue"
        }
    }

    private func choose(_ feeling: BreathIntake.Feeling) {
        if !hasChosenFeeling || intake.feeling == .okay { intake.intensity = 4 }
        intake.feeling = feeling
        if feeling == .okay { intake.intensity = 2 }
        if feeling == .panicky { intake.intensity = max(intake.intensity, 8) }
        hasChosenFeeling = true
        if !hasChosenGoal { intake.goal = Self.suggestedGoal(for: feeling) }
    }

    private func back() {
        isEditingFromReview = false
        step = steps[max(index - 1, 0)]
    }

    private func edit(_ target: Step) {
        if target == .health { asksHealth = true }
        isEditingFromReview = true
        step = target
    }

    private func advance() {
        switch step {
        case .safety:
            intake.isSomewhereSafe = true
        case .health:
            if remembersHealth {
                BreathIntake.rememberProfile(intake.conditions, experience: intake.experience)
            } else {
                BreathIntake.forget()
            }
        case .review:
            if intake.needsHelpNow {
                stage = .stop
            } else {
                make()
            }
            return
        default:
            break
        }
        if isEditingFromReview {
            isEditingFromReview = false
            step = .review
        } else if index + 1 < steps.count {
            step = steps[index + 1]
        }
    }

    private func make() {
        stage = .making
        let intake = intake, persona = persona
        Task {
            let prescription = await PrescriptionGenerator.prescribe(for: intake, persona: persona)
            stage = .ready(prescription)
        }
    }

    // MARK: Words

    /// Five steps of strength, kinder to tap than a 1 to 10 slider.
    private static let strengths: [(value: Int, title: String)] = [
        (2, "A little"), (4, "Some"), (6, "A lot"), (8, "Very strong"), (10, "Overwhelming"),
    ]

    private static func strengthTitle(_ intensity: Int) -> String {
        strengths.last { $0.value <= intensity }?.title ?? strengths[0].title
    }

    /// What a feeling usually calls for, with the hour nudging toward sleep late at night.
    private static func suggestedGoal(for feeling: BreathIntake.Feeling, at date: Date = .now) -> BreathIntake.Goal {
        let hour = Calendar.current.component(.hour, from: date)
        let isLate = hour >= 21 || hour < 4
        switch feeling {
        case .tired: return isLate ? .sleep : .energy
        case .wired, .restless: return isLate ? .sleep : .calm
        case .scattered: return .focus
        case .okay: return isLate ? .sleep : .focus
        case .anxious, .panicky, .stressed, .angry, .sad: return .calm
        }
    }

    private var feelingSummary: String {
        intake.feeling == .okay ? intake.feeling.title : "\(intake.feeling.title), \(Self.strengthTitle(intake.intensity).lowercased())"
    }

    private var needSummary: String {
        intake.next == .nothing ? intake.goal.title : "\(intake.goal.title), before \(intake.next.title.lowercased())"
    }

    private var setupSummary: String {
        var parts = ["\(intake.minutes) min", intake.setting.title]
        if !intake.noseIsClear { parts.append("mouth breathing") }
        return parts.joined(separator: " · ")
    }

    private var healthSummary: String {
        if intake.conditions.isEmpty { return "Nothing noted · \(intake.experience.title.lowercased())" }
        let noted = intake.conditions.count == 1 ? "1 thing noted" : "\(intake.conditions.count) things noted"
        return intake.mayHold ? noted : "\(noted) · no breath holds"
    }

    // MARK: - Ready

    /// The session before it begins: what it's for, one breath drawn and spelled out, how
    /// to settle, and anything the safety rules changed. Plain words, read top to bottom.
    private func ready(_ p: BreathPrescription) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    Text("Made for you · \(p.targetState)")
                        .font(Theme.Typography.eyebrow)
                        .textCase(.uppercase)
                        .tracking(1)
                        .foregroundStyle(Theme.prism[3])
                    Text(p.techniqueName)
                        .font(.system(.largeTitle, design: .serif))
                        .foregroundStyle(Theme.Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(p.audioIntro)
                        .font(.system(.title3, design: .serif))
                        .lineSpacing(Theme.Typography.noteLineSpacing)
                        .foregroundStyle(Theme.Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    sectionTitle("One breath")
                    BreathShape(pattern: p.pattern, isLive: true)
                        .frame(height: 64)
                    HStack(spacing: Theme.Space.xs) {
                        ForEach(phases(p), id: \.name) { phase in
                            fact("\(phase.seconds)s", phase.name)
                        }
                    }
                    Text(paceLine(p))
                        .font(Theme.Typography.note)
                        .foregroundStyle(Theme.Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .card(padding: Theme.Space.m, glow: Theme.prism[3])

                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    sectionTitle("Settle in")
                    Text(p.somaticCue)
                        .font(Theme.Typography.note)
                        .lineSpacing(Theme.Typography.noteLineSpacing)
                        .foregroundStyle(Theme.Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(padding: Theme.Space.m)

                if !p.adjustments.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Label("Kept safe for you", systemImage: "checkmark.shield")
                            .font(Theme.Typography.label)
                            .foregroundStyle(Theme.Palette.ink)
                        ForEach(p.adjustments, id: \.self) { note in
                            Label(note, systemImage: "checkmark")
                                .labelStyle(.titleAndIcon)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Palette.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: Theme.Space.m)
                }

                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Text("If you feel dizzy or uneasy at any point, stop and breathe normally.")
                        .foregroundStyle(Theme.Palette.inkSecondary)
                    Text(p.source.note)
                        .foregroundStyle(Theme.Palette.inkTertiary)
                }
                .font(Theme.Typography.caption)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.Space.page)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        // Begin stays in reach however long the card runs.
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Space.xxs) {
                Button {
                    practicing = p
                } label: {
                    Label("Begin · \(p.minutes) min", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill)
                .spectralEdge()
                Button("Change my answers") {
                    step = .review
                    stage = .asking
                }
                .font(Theme.Typography.label)
                .foregroundStyle(Theme.Palette.ink)
                .frame(minHeight: Theme.minTapTarget)
            }
            .padding(.horizontal, Theme.Space.page)
            .padding(.top, Theme.Space.s)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .background(Theme.Palette.paper.opacity(0.92))
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(Theme.Typography.eyebrow)
            .textCase(.uppercase)
            .tracking(1)
            .foregroundStyle(Theme.Palette.inkSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .foregroundStyle(Theme.Palette.ink)
            Text(label)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.inkSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(Theme.Palette.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Each part of one breath that has a length, in order.
    private func phases(_ p: BreathPrescription) -> [(name: String, seconds: Int)] {
        [("In", p.inhale), ("Pause", p.holdTop), ("Out", p.exhale), ("Rest", p.holdBottom)].filter { $0.1 > 0 }
    }

    /// "About 18 slow breaths over 3 minutes, around 6 a minute."
    private func paceLine(_ p: BreathPrescription) -> String {
        let perMinute = max(1, Int((60 / Double(max(p.cycleSeconds, 1))).rounded()))
        let minutes = p.minutes == 1 ? "1 minute" : "\(p.minutes) minutes"
        return "About \(p.cycles) slow breaths over \(minutes), around \(perMinute) a minute. \(p.difficulty.rawValue) level."
    }

    // MARK: - Stop

    private var stop: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Spacer()
            Image(systemName: "cross.case")
                .font(.largeTitle)
                .foregroundStyle(Theme.prism[0])
            Text("Let's not do breathwork right now.")
                .font(.system(.title, design: .serif))
                .foregroundStyle(Theme.Palette.ink)
            Text(intake.noteConcern == .crisis
                 ? "You deserve support from a person right now. In Canada or the US, call or text 988, any time. Elsewhere, call your local emergency number, or reach out to someone you trust and tell them how you feel."
                 : "What you're feeling needs a person, not an app. If it's severe or sudden, call your local emergency number now. Otherwise, sit or lie down, breathe normally, and contact a doctor or someone nearby.")
                .font(Theme.Typography.note)
                .foregroundStyle(Theme.Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            if intake.noteConcern == .crisis, let call = URL(string: "tel:988") {
                Link(destination: call) {
                    Label("Call 988", systemImage: "phone.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill)
            }
            Button("I'm okay now, go back") {
                intake.redFlags = []
                intake.note = ""
                step = .safety
                stage = .asking
            }
            .font(Theme.Typography.label)
            .foregroundStyle(Theme.Palette.ink)
            .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget)
        }
        .padding(Theme.Space.page)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Pieces

    private func heading(_ title: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title)
                .font(.system(.title, design: .serif))
                .foregroundStyle(Theme.Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .font(Theme.Typography.note)
                    .foregroundStyle(Theme.Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, Theme.Space.xs)
    }

    private func subheading(_ title: String) -> some View {
        Text(title)
            .font(Theme.Typography.label)
            .foregroundStyle(Theme.Palette.ink)
            .padding(.top, Theme.Space.xs)
    }

    /// Chosen things are solid ink; the rest are solid cards with a hairline, so their
    /// words keep full contrast.
    @ViewBuilder private func selectable<S: InsettableShape>(_ shape: S, isOn: Bool) -> some View {
        if isOn {
            shape.fill(Theme.Palette.ink)
        } else {
            shape.fill(Theme.Palette.card)
                .overlay(shape.strokeBorder(Theme.Palette.rule, lineWidth: 1))
        }
    }

    /// A full-width choice. Many-of rows show a box; one-of rows a check when chosen.
    private func row(_ title: String, symbol: String, isOn: Bool, isMulti: Bool = false, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
        return Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: symbol).frame(width: 24)
                Text(title)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if isMulti {
                    Image(systemName: isOn ? "checkmark.square.fill" : "square")
                } else if isOn {
                    Image(systemName: "checkmark").fontWeight(.semibold)
                }
            }
            .font(Theme.Typography.note)
            .foregroundStyle(isOn ? Theme.Palette.onInk : Theme.Palette.ink)
            .padding(.horizontal, Theme.Space.m)
            .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget + 8, alignment: .leading)
            .background { selectable(shape, isOn: isOn) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// A square tile with a symbol over its word, for picking a feeling at a glance.
    private func tile(_ title: String, symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
        return Button(action: action) {
            VStack(spacing: Theme.Space.xs) {
                Image(systemName: symbol)
                    .font(.title2)
                    .symbolEffect(.bounce, value: isOn)
                Text(title)
                    .font(Theme.Typography.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isOn ? Theme.Palette.onInk : Theme.Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background { selectable(shape, isOn: isOn) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// One-of capsules that wrap two to a row.
    private func chips<Option: Identifiable & Hashable>(_ options: [Option], title: KeyPath<Option, String>, symbol: KeyPath<Option, String>,
                                                       selection: Binding<Option>) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Theme.Space.xs)], spacing: Theme.Space.xs) {
            ForEach(options) { option in
                let isOn = selection.wrappedValue == option
                Button {
                    selection.wrappedValue = option
                } label: {
                    Label(option[keyPath: title], systemImage: option[keyPath: symbol])
                        .font(Theme.Typography.caption.weight(.semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(isOn ? Theme.Palette.onInk : Theme.Palette.ink)
                        .padding(.horizontal, Theme.Space.s)
                        .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget, alignment: .leading)
                        .background { selectable(Capsule(), isOn: isOn) }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    /// A line of the review: what was said, and a way back to change it.
    private func summary(_ title: String, symbol: String, value: String, step target: Step) -> some View {
        Button { edit(target) } label: {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: symbol)
                    .foregroundStyle(Theme.Palette.inkSecondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.inkSecondary)
                    Text(value)
                        .font(Theme.Typography.note)
                        .foregroundStyle(Theme.Palette.ink)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Text("Edit")
                    .font(Theme.Typography.caption.weight(.semibold))
                    .foregroundStyle(Theme.Palette.inkSecondary)
            }
            .frame(minHeight: Theme.minTapTarget + 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Change \(title.lowercased())")
    }
}

/// While the session is made: a slow ring of light to breathe with, rather than a spinner.
private struct MakingView: View {
    var body: some View {
        VStack(spacing: Theme.Space.l) {
            BreathRing()
                .frame(width: 220, height: 220)
                .accessibilityHidden(true)
            VStack(spacing: Theme.Space.xs) {
                Text("Making your session")
                    .font(.system(.title2, design: .serif))
                    .foregroundStyle(Theme.Palette.ink)
                Text("Let your breath follow it: in as it grows, out as it settles.")
                    .font(Theme.Typography.note)
                    .foregroundStyle(Theme.Palette.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A ring of light, breathing. Two strands coil around a tilted circle, seven loops for the
/// prism's seven colors, the spectrum running once around the ring. Over four seconds the
/// ring opens and the coil swells; over four it settles: in as it grows, out as it settles.
/// Depth is faked: where the coil passes behind the ring it's drawn first, smaller and
/// dimmer, so the near side passes over it.
private struct BreathRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// One full breath, in and out, in seconds.
    private static let breath: Double = 8
    /// How long the coil takes to flow once along itself; slow, like a current.
    private static let flow: Double = 14
    /// How long the whole ring takes to turn once; barely noticed.
    private static let turn: Double = 60
    private static let loops = 7.0
    private static let dots = 168
    /// How far the ring is tipped back from facing you, in radians.
    private static let tilt = 0.55

    /// The prism, resolved once and closed into a loop, so colors blend all the way round.
    private static let ink: [Color.Resolved] = (Theme.prism + [Theme.prism[0]]).map { $0.resolve(in: EnvironmentValues()) }

    var body: some View {
        TimelineView(.animation(minimumInterval: Theme.sceneFrameInterval, paused: reduceMotion)) { timeline in
            // With Reduce Motion, a still frame: open, mid-breath.
            let time = reduceMotion ? Self.breath / 2 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                draw(in: &context, size: size, time: time)
            }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, time: Double) {
        // 0 when the breath is out, 1 when it's in, eased like a breath.
        let openness = (1 - cos(time / Self.breath * 2 * .pi)) / 2
        let side = min(size.width, size.height)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let ring = side * 0.34 * (0.74 + 0.26 * openness)
        let coil = side * 0.06 * (0.6 + 0.7 * openness)
        let current = time / Self.flow * 2 * .pi
        let rotation = time / Self.turn * 2 * .pi

        // A faint warmth at the heart, the old orb's glow, swelling with the breath.
        let core = side * 0.42 * (0.7 + 0.3 * openness)
        context.fill(Path(ellipseIn: CGRect(x: center.x - core, y: center.y - core, width: core * 2, height: core * 2)),
                     with: .radialGradient(Gradient(colors: [Theme.prism[3].opacity(0.12 + 0.12 * openness), .clear]),
                                           center: center, startRadius: 0, endRadius: core))

        struct Dot { var point: CGPoint; var color: Color; var depth: Double }
        var far: [Dot] = []
        var near: [Dot] = []
        // Two strands wind around the ring, half a loop apart, like a softly twisted cord.
        for strand in [0.0, Double.pi] {
            for index in 0..<Self.dots {
                let p = Double(index) / Double(Self.dots)
                let around = p * 2 * .pi + rotation
                let twist = p * Self.loops * 2 * .pi - current + strand
                // The cord in 3D: out from the ring's center, and up off its plane.
                let reach = ring + coil * cos(twist)
                let x = reach * cos(around)
                let y = reach * sin(around)
                let z = coil * sin(twist)
                // Tipped back a little, so its near edge is lower and in front.
                let screenY = y * cos(Self.tilt) - z * sin(Self.tilt)
                let depth = (y * sin(Self.tilt) + z * cos(Self.tilt)) / (ring + coil)
                let dot = Dot(point: CGPoint(x: center.x + x, y: center.y + screenY),
                              color: Self.color(at: p), depth: depth)
                if dot.depth < 0 { far.append(dot) } else { near.append(dot) }
            }
        }
        far.sort { $0.depth < $1.depth }
        near.sort { $0.depth < $1.depth }

        let dots = far + near
        func fill(_ context: GraphicsContext) {
            for dot in dots {
                let nearness = min(max((dot.depth + 1) / 2, 0), 1)
                let r = 2.0 * (0.45 + 0.85 * nearness) * (0.85 + 0.25 * openness)
                let alpha = (0.15 + 0.85 * nearness) * (0.7 + 0.3 * openness)
                let rect = CGRect(x: dot.point.x - r, y: dot.point.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(dot.color.opacity(alpha)))
            }
        }
        // A soft glow, blurred once for the whole ring rather than per dot; brighter on the in-breath.
        context.drawLayer { glow in
            glow.addFilter(.blur(radius: 5 + 5 * openness))
            glow.opacity = 0.45 + 0.45 * openness
            fill(glow)
        }
        fill(context)
    }

    /// The prism's color at a point around the ring: red, through violet, and back to red.
    private static func color(at position: Double) -> Color {
        let scaled = min(max(position, 0), 1) * Double(ink.count - 1)
        let i = min(Int(scaled), ink.count - 2)
        let t = Float(scaled - Double(i))
        let a = ink[i], b = ink[i + 1]
        return Color(Color.Resolved(red: a.red + (b.red - a.red) * t,
                                    green: a.green + (b.green - a.green) * t,
                                    blue: a.blue + (b.blue - a.blue) * t))
    }
}

private extension BreathIntake.RedFlag {
    var symbol: String {
        switch self {
        case .chestPain: "heart.slash"
        case .cantCatchBreath: "lungs"
        case .faint: "figure.fall"
        }
    }
}

private extension BreathIntake.Goal {
    var symbol: String {
        switch self {
        case .calm: "leaf"
        case .focus: "scope"
        case .energy: "sunrise"
        case .sleep: "moon.stars"
        case .steady: "figure.stand"
        }
    }
}

private extension BreathIntake.Next {
    var symbol: String {
        switch self {
        case .sleep: "bed.double"
        case .work: "laptopcomputer"
        case .conversation: "bubble.left.and.bubble.right"
        case .exam: "pencil.and.list.clipboard"
        case .movement: "figure.walk"
        case .nothing: "circle.dashed"
        }
    }
}

private extension BreathIntake.Setting {
    var symbol: String {
        switch self {
        case .sitting: "chair"
        case .lying: "bed.double"
        case .standing: "figure.stand"
        case .inPublic: "person.2"
        }
    }
}

// MARK: - The session

/// Breathing the prescription: its rhythm and length, its intro spoken, and its journal
/// prompt at the end, with room to write a line or two that stays on this iPhone.
private struct PrescribedSessionView: View {
    let prescription: BreathPrescription

    @AppStorage(Persona.storageKey) private var persona: Persona = .adults
    @State private var reflection = ""

    private var focus: SessionFocus {
        switch prescription.targetState {
        case "Sleep Prep": .windDown
        case "Focus": .focus
        default: .calmAnxiety
        }
    }

    var body: some View {
        GuidedPracticeView(
            pattern: prescription.pattern,
            cycles: prescription.cycles,
            world: .current(persona: persona),
            focus: focus,
            title: prescription.techniqueName,
            guidance: "\(prescription.audioIntro) \(prescription.somaticCue)",
            onComplete: {}
        ) { leave in
            CompletionCard(eyebrow: "\(prescription.techniqueName) · \(prescription.minutes) min", hue: Theme.prism[3], title: "Well breathed.") {
                Text(prescription.journalPrompt)
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(Theme.Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                TextField("A line or two, just for you", text: $reflection, axis: .vertical)
                    .lineLimit(2...5)
                    .padding(Theme.Space.s)
                    .background { IceGlass(shape: RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous), frost: false) }
                Button {
                    BreathJournal.save(prompt: prescription.journalPrompt, text: reflection)
                    leave()
                } label: {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill)
            }
        }
    }
}

/// Reflections after a made session, kept on this iPhone only.
enum BreathJournal {
    private static let key = "journal.entries"

    static func save(prompt: String, text: String, defaults: UserDefaults = .standard) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var entries = defaults.array(forKey: key) as? [[String: String]] ?? []
        entries.insert(["date": Date.now.ISO8601Format(), "prompt": prompt, "text": trimmed], at: 0)
        defaults.set(Array(entries.prefix(200)), forKey: key)
    }
}

#Preview {
    NavigationStack { PrescribeView() }
        .environment(SessionViewModel())
        .environment(DharanaLibrary())
        .preferredColorScheme(.dark)
}

#Preview("Making") {
    MakingView()
        .background(Theme.Palette.paper)
        .preferredColorScheme(.dark)
}
