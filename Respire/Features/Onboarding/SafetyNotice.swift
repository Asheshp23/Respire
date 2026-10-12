//
//  SafetyNotice.swift
//  Respire
//
//  Breathwork changes how the body feels, so before anyone breathes along, Respire says
//  who should check with a doctor first, where never to practice, and what to do if it
//  feels like too much. It must be acknowledged once: in onboarding for new people, and
//  as a one-time notice for anyone who finished onboarding before it existed.
//

import SwiftUI

enum SafetyNotice {
    /// Set once the person has tapped "I understand".
    static let acknowledgedKey = "safety.acknowledged"

    /// Who should ask a doctor before breathwork.
    static let checkFirst = [
        "Are pregnant",
        "Have epilepsy or have had seizures",
        "Have a heart condition or high blood pressure",
        "Have a history of psychosis or panic attacks",
        "Have asthma, a lung condition, or recent surgery",
    ]
}

/// The notice itself: who should check first, where never to practice, and the way out.
/// White on dark, for the aurora behind onboarding and the standalone notice alike.
struct SafetyNoticeContent: View {
    @Binding var understood: Bool
    /// Children are breathing: the notice speaks to the grown-up beside them.
    var forGrownUp = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text(forGrownUp ? "Before you begin: a note for grown-ups" : "Before you begin")
                    .font(Theme.Typography.instruction)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Breathing exercises change how your body feels. Please check with a doctor first if you:")
                    .font(Theme.Typography.note)
                    .lineSpacing(Theme.Typography.noteLineSpacing)
                    .foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                ForEach(SafetyNotice.checkFirst, id: \.self) { item in
                    Label(item, systemImage: "heart.text.square")
                        .font(Theme.Typography.label)
                        .foregroundStyle(.white)
                }
            }
            .accessibilityElement(children: .combine)

            VStack(alignment: .leading, spacing: Theme.Space.s) {
                notice("Never practice while driving, operating machinery, or in or near water.",
                       symbol: "exclamationmark.shield")
                notice("If you feel dizzy, panicky, or unwell, tap Breathe easy or End, and breathe normally.",
                       symbol: "leaf")
                notice("Respire is for wellbeing. It isn't medical advice or treatment.",
                       symbol: "info.circle")
            }

            Button {
                understood.toggle()
            } label: {
                HStack(spacing: Theme.Space.s) {
                    Image(systemName: understood ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                    Text("I understand")
                        .font(Theme.Typography.label)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.Palette.ink)
                .padding(Theme.Space.s)
                .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget)
                .background {
                    let shape = RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                    IceGlass(shape: shape, frost: false)
                    shape.fill(Theme.Palette.card.opacity(0.82))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(understood ? .isSelected : [])
            .accessibilityHint("Needed before breathing along")
        }
    }

    private func notice(_ text: String, symbol: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol)
        }
        .font(Theme.Typography.note)
        .foregroundStyle(.white.opacity(0.9))
    }
}

/// Shown once to anyone who finished onboarding before the notice was part of it.
struct SafetyNoticeView: View {
    var onAcknowledge: () -> Void

    @AppStorage(Persona.storageKey) private var persona: Persona = .adults
    @State private var understood = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.Palette.paper, .black], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: Theme.Space.l) {
                ScrollView {
                    SafetyNoticeContent(understood: $understood, forGrownUp: persona == .kids)
                        .padding(.top, Theme.Space.xl)
                }
                .scrollBounceBehavior(.basedOnSize)
                Button(action: onAcknowledge) {
                    Text("Continue").frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill)
                .disabled(!understood)
                .opacity(understood ? 1 : 0.5)
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, Theme.Space.page)
            .padding(.bottom, Theme.Space.l)
        }
    }
}

#Preview {
    SafetyNoticeView { }
        .preferredColorScheme(.dark)
}
