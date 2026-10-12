//
//  AboutYouView.swift
//  Respire
//
//  The questions "Make my session" only needs to ask once: health that changes what's
//  safe, and how much breathwork you've done. Saved on this iPhone, editable any time.
//

import SwiftUI

struct AboutYouView: View {
    @AppStorage(BreathIntake.profileDoneKey) private var profileDone = false

    @State private var conditions: Set<BreathIntake.Condition> = []
    @State private var experience: BreathIntake.Experience = .new

    var body: some View {
        Form {
            Section {
                ForEach(BreathIntake.Condition.allCases) { condition in
                    Toggle(condition.title, isOn: Binding(
                        get: { conditions.contains(condition) },
                        set: { _ in conditions.formSymmetricDifference([condition]) }
                    ))
                }
            } header: {
                Text("Health")
            } footer: {
                Text("This shapes what's safe for you, like whether to hold the breath. Leave all off if none apply.")
            }

            Section("Breathwork so far") {
                Picker("Experience", selection: $experience) {
                    ForEach(BreathIntake.Experience.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Section {
                if profileDone {
                    Button("Forget my answers", role: .destructive) { forget() }
                } else {
                    // Nothing ticked is an answer too, so saving is a deliberate tap.
                    Button("Save my answers") { save() }
                        .fontWeight(.semibold)
                }
            } footer: {
                Text("Stays on this iPhone. With these saved, Make my session only asks about right now.")
            }
        }
        .scrollContentBackground(.hidden)
        .paperBackground()
        .navigationTitle("About you")
        .onAppear {
            conditions = BreathIntake.rememberedConditions()
            experience = BreathIntake.rememberedExperience() ?? .new
        }
        // Once saved, changes keep themselves.
        .onChange(of: conditions) { if profileDone { save() } }
        .onChange(of: experience) { if profileDone { save() } }
    }

    private func save() {
        BreathIntake.rememberProfile(conditions, experience: experience)
    }

    private func forget() {
        BreathIntake.forget()
        conditions = []
        experience = .new
    }
}

#Preview {
    NavigationStack { AboutYouView() }
        .preferredColorScheme(.dark)
}
