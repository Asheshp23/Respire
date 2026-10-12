//
//  VoicePickerView.swift
//  Respire
//
//  Which voice guides a session: the calmest installed one, any natural voice on this
//  iPhone, or the person's own Personal Voice. Tapping a voice plays a few lines in it.
//

import AVFoundation
import SwiftUI

struct VoicePickerView: View {
    @Environment(SessionViewModel.self) private var session
    @AppStorage(VoiceGuide.voiceKey) private var chosen: String?

    @State private var voices: [AVSpeechSynthesisVoice] = []
    @State private var personalStatus = AVSpeechSynthesizer.personalVoiceAuthorizationStatus
    @State private var sampleTask: Task<Void, Never>?

    var body: some View {
        Form {
            Section {
                row(title: "Automatic", detail: "The calmest voice installed", id: nil)
                ForEach(voices.filter { !$0.voiceTraits.contains(.isPersonalVoice) }, id: \.identifier) { voice in
                    row(title: voice.name, detail: Self.detail(for: voice), id: voice.identifier)
                }
            } header: {
                Text("Voices on this iPhone")
            } footer: {
                Text("Premium and Enhanced voices sound the most natural. Download more in the Settings app, under Accessibility › Spoken Content › Voices, then come back here.")
            }

            if personalStatus != .unsupported {
                Section {
                    let personal = voices.filter { $0.voiceTraits.contains(.isPersonalVoice) }
                    ForEach(personal, id: \.identifier) { voice in
                        row(title: voice.name, detail: "Your Personal Voice", id: voice.identifier)
                    }
                    switch personalStatus {
                    case .notDetermined:
                        Button("Use my Personal Voice", systemImage: "person.wave.2") { allowPersonalVoice() }
                    case .denied:
                        Text("Allow Respire to use your Personal Voice in the Settings app.")
                            .foregroundStyle(Theme.Palette.inkSecondary)
                    case .authorized where personal.isEmpty:
                        Text("Create a Personal Voice in the Settings app, under Accessibility › Personal Voice.")
                            .foregroundStyle(Theme.Palette.inkSecondary)
                    default:
                        EmptyView()
                    }
                } header: {
                    Text("Your own voice")
                } footer: {
                    Text("A Personal Voice is one you record yourself on this iPhone. Guidance in your own voice can feel the most natural of all.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .paperBackground()
        .navigationTitle("Voice")
        .onAppear { voices = VoiceGuide.choices() }
        .onDisappear { sampleTask?.cancel(); session.voice.stop() }
        // A voice downloaded or a Personal Voice made while away shows up on return.
        .task {
            for await _ in NotificationCenter.default.notifications(named: AVSpeechSynthesizer.availableVoicesDidChangeNotification) {
                voices = VoiceGuide.choices()
            }
        }
    }

    private func row(title: String, detail: String, id: String?) -> some View {
        Button {
            chosen = id
            VoiceGuide.choose(id)
            playSample()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(Theme.Palette.ink)
                    Text(detail)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.inkSecondary)
                }
                Spacer()
                if chosen == id {
                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.Palette.ink)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(chosen == id ? .isSelected : [])
        .accessibilityHint("Plays a few lines in this voice")
    }

    private static func detail(for voice: AVSpeechSynthesisVoice) -> String {
        let quality = switch voice.quality {
        case .premium: "Premium"
        case .enhanced: "Enhanced"
        default: "Standard"
        }
        let region = Locale.current.localizedString(forIdentifier: voice.language) ?? voice.language
        return "\(quality) · \(region)"
    }

    private func playSample() {
        sampleTask?.cancel()
        session.voice.stop()
        sampleTask = Task { await session.voice.sample() }
    }

    private func allowPersonalVoice() {
        Task {
            _ = await VoiceGuide.requestPersonalVoice()
            personalStatus = AVSpeechSynthesizer.personalVoiceAuthorizationStatus
            voices = VoiceGuide.choices()
        }
    }
}

#Preview {
    NavigationStack { VoicePickerView() }
        .environment(SessionViewModel())
        .preferredColorScheme(.dark)
}
