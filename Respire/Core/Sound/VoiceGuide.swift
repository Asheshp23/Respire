//
//  VoiceGuide.swift
//  Respire
//
//  The calm voice that guides a session with eyes closed, following `VoiceScript`:
//  an optional settling-in before the first breath, the words for the first two
//  breaths, three quiet reminders along the way, a cue for the last breath, and a
//  closing after the bell. Spoken on device, slowly and low, through the session's
//  own soundscape so it mixes with everything else.
//

import AVFoundation

final class VoiceGuide {
    /// The setting; on unless turned off.
    static let storageKey = "sound.voice"
    /// Breaths spoken aloud before the voice falls quiet.
    private static let spokenBreaths = 2
    /// How many times the full settling-in is spoken before it shortens.
    private static let fullIntros = 3
    private static let introsHeardKey = "voice.introsHeard"

    private let soundscape: Soundscape
    /// `nil` for a Place, which has a shorter closing.
    private var focus: SessionFocus?
    private var hadIntro = false
    private var breaths = 0
    private var remindersSaid = 0
    private var lastReminderCycle = 0
    private var isOnLastBreath = false
    /// Words for each out-breath in turn, in place of the usual ones: what a Place lets go of.
    private var exhaleLines: [String] = []
    /// A guided practice with its own script, in place of the usual one.
    private var practice: Practice?
    /// The imagery chosen for this session of the practice, spoken along the way.
    private var imagery: [String] = []
    /// Whose pace and pitch the voice takes.
    private var persona: Persona = .adults

    init(soundscape: Soundscape) {
        self.soundscape = soundscape
    }

    var isEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.storageKey) as? Bool ?? true
    }

    /// The chosen voice, or the calmest installed one. Looked up each line (it's cached),
    /// so a voice picked in Settings is heard in the very next session.
    private var voice: AVSpeechSynthesisVoice? { Self.bestVoice() }

    /// The voice picked in Settings, by identifier; none means choose automatically.
    static let voiceKey = "voice.identifier"

    /// Asking the system for its voices is slow and logs noisily, so the answer is kept
    /// until the installed voices change (say, after downloading an enhanced one).
    private static var cachedVoice: AVSpeechSynthesisVoice??
    private static let voicesChanged = NotificationCenter.default.addObserver(
        forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil, queue: .main
    ) { _ in
        MainActor.assumeIsolated { cachedVoice = nil }
    }

    static func bestVoice() -> AVSpeechSynthesisVoice? {
        _ = voicesChanged
        if let cachedVoice { return cachedVoice }
        let voice = lookUpBestVoice()
        cachedVoice = .some(voice)
        return voice
    }

    /// Voices known to sound soft and unhurried, in order of preference. The rest of the
    /// natural voices follow, then the default.
    private static let calmVoices = ["Zoe", "Ava", "Evan", "Nathan", "Serena", "Moira", "Karen", "Lee", "Daniel"]

    private static func lookUpBestVoice() -> AVSpeechSynthesisVoice? {
        if let id = UserDefaults.standard.string(forKey: voiceKey), let chosen = AVSpeechSynthesisVoice(identifier: id) {
            return chosen
        }
        let language = AVSpeechSynthesisVoice.currentLanguageCode()
        let natural = choices().filter { $0.language == language && $0.quality != .default }
        func rank(_ voice: AVSpeechSynthesisVoice) -> Int {
            let name = calmVoices.firstIndex { voice.name.hasPrefix($0) } ?? calmVoices.count
            return (voice.quality == .premium ? 0 : 100) + name
        }
        return natural.min { rank($0) < rank($1) } ?? AVSpeechSynthesisVoice(language: language)
    }

    /// Every installed voice that speaks the person's language and sounds like a person:
    /// no novelty voices. A Personal Voice is included once it's been allowed.
    static func choices() -> [AVSpeechSynthesisVoice] {
        let base = AVSpeechSynthesisVoice.currentLanguageCode().prefix(2)
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(base) && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .sorted { ($0.quality.rawValue, $1.name) > ($1.quality.rawValue, $0.name) }
    }

    /// The guiding voice's name, for Settings.
    static var voiceName: String { bestVoice()?.name ?? "Automatic" }

    /// Picks a voice (or `nil` for automatic), heard from the next line on.
    static func choose(_ identifier: String?) {
        UserDefaults.standard.set(identifier, forKey: voiceKey)
        cachedVoice = nil
    }

    /// Asks to use the person's own Personal Voice. True once it's allowed.
    static func requestPersonalVoice() async -> Bool {
        let status = await withCheckedContinuation { continuation in
            AVSpeechSynthesizer.requestPersonalVoiceAuthorization { continuation.resume(returning: $0) }
        }
        cachedVoice = nil
        return status == .authorized
    }

    /// Whether a natural-sounding voice is installed; otherwise the settings suggest downloading one.
    static var hasNaturalVoice: Bool {
        guard let quality = bestVoice()?.quality else { return false }
        return quality == .premium || quality == .enhanced
    }

    // MARK: - Session

    /// Sets up the script for the next session.
    func prepare(focus: SessionFocus?, withIntro: Bool, exhaleLines: [String] = []) {
        self.focus = focus
        hadIntro = withIntro
        self.exhaleLines = exhaleLines
        practice = nil
        imagery = []
        persona = .current
    }

    /// Sets up a guided practice's own script, in the voice of its persona.
    func prepare(practice: Practice, withIntro: Bool) {
        self.practice = practice
        focus = practice.focus
        hadIntro = withIntro
        exhaleLines = []
        // A different imagery set each time, so it stays fresh.
        imagery = practice.imagery.randomElement() ?? []
        let saved = Persona.current
        persona = practice.personas.contains(saved) ? saved : (practice.personas.first ?? saved)
    }

    /// Breathing is starting over.
    func reset() {
        breaths = 0
        remindersSaid = 0
        lastReminderCycle = 0
        isOnLastBreath = false
    }

    /// Coming back to easy breathing mid-session: any script steps aside for a few plain,
    /// calm words, and the closing becomes the calm one.
    func easeOff() {
        practice = nil
        exhaleLines = []
        imagery = []
        focus = .calmAnxiety
        reset()
        hadIntro = true
        // Skip the first-breath counts; these words take their place.
        breaths = Self.spokenBreaths
        guard isEnabled else { return }
        say(VoiceScript.easeOff)
    }

    /// The settling-in, line by line. Returns when it's done, or as soon as it's skipped.
    func intro(minutes: Int?, guidance: String?, breathSound: Bool) async {
        guard isEnabled else { return }
        if let practice {
            await speak(practice.intro)
            return
        }
        // The full settling-in for the first few sessions, then a short one.
        let heard = UserDefaults.standard.integer(forKey: Self.introsHeardKey)
        UserDefaults.standard.set(heard + 1, forKey: Self.introsHeardKey)
        let lines = VoiceScript.intro(focus: focus ?? .calmAnxiety, minutes: minutes, guidance: guidance,
                                      breathSound: breathSound, brief: heard >= Self.fullIntros)
        await speak(lines)
    }

    /// A phase has just begun (not resumed partway through).
    func phaseBegan(_ phase: BreathPhase, completedCycles: Int, targetCycles: Int?) {
        guard isEnabled else { return }
        if phase == .inhale { breaths += 1 }

        // A practice speaks its own words for its first breaths (or every breath, in turn).
        if let practice {
            let index = breaths - 1
            let cue: BreathCue? = if index >= 0, index < practice.cues.count {
                practice.cues[index]
            } else if practice.repeatsCues, !practice.cues.isEmpty, index >= 0 {
                practice.cues[index % practice.cues.count]
            } else {
                nil
            }
            if let text = cue?.text(for: phase) {
                say(text)
                return
            }
        }

        // A Place that lets go of something names it on each out-breath, and says nothing else.
        if !exhaleLines.isEmpty {
            if phase == .exhale, breaths >= 1, breaths <= exhaleLines.count {
                say(exhaleLines[breaths - 1])
            } else if phase == .inhale, breaths == 1, !hadIntro {
                say(VoiceScript.phase(.inhale, breath: 1, hadIntro: false), isCue: true)
            }
            return
        }

        // The last breath, called out so the end doesn't arrive as a surprise.
        if let targetCycles, targetCycles >= 3 {
            if phase == .inhale, completedCycles == targetCycles - 1 {
                isOnLastBreath = true
                say(VoiceScript.lastBreathIn, isCue: true)
                return
            }
            if isOnLastBreath {
                if phase == .exhale { say(VoiceScript.lastBreathOut, isCue: true) }
                return
            }
        }

        if breaths <= Self.spokenBreaths {
            say(VoiceScript.phase(phase, breath: breaths, hadIntro: hadIntro), isCue: true)
            return
        }

        // A reminder, at the start of an out-breath, when nothing else is being said.
        guard phase == .exhale, !soundscape.isSpeaking else { return }
        let reminders = practice == nil ? VoiceScript.reminders(for: focus) : imagery
        guard !reminders.isEmpty else { return }
        if let targetCycles {
            let marks = [0.3, 0.55, 0.8]
            guard remindersSaid < min(marks.count, reminders.count),
                  Double(completedCycles) / Double(targetCycles) >= marks[remindersSaid],
                  completedCycles < targetCycles - 1 else { return }
            say(reminders[remindersSaid])
            remindersSaid += 1
        } else if completedCycles >= 4, completedCycles - lastReminderCycle >= 8 {
            // Open-ended: one every eight breaths or so, round and round.
            say(reminders[remindersSaid % reminders.count])
            remindersSaid += 1
            lastReminderCycle = completedCycles
        }
    }

    /// The closing, after the bell.
    func closing() async {
        guard isEnabled else { return }
        var lines = practice?.closing ?? VoiceScript.closing(for: focus)
        // A gentle word about getting up, except for sleep, where it would only wake you.
        let isForSleep = practice.map { $0.category == .sleep } ?? (focus == .windDown)
        if !isForSleep, let last = lines.popLast() {
            lines.append(VoiceLine(text: last.text, pause: max(last.pause, 2), isCue: last.isCue))
            lines.append(VoiceScript.grounding)
        }
        await speak(lines)
    }

    /// A few lines to hear what the voice sounds like, from Settings.
    func sample() async {
        await speak([
            VoiceLine(text: VoiceScript.phase(.inhale, breath: 2, hadIntro: true), pause: 1.5, isCue: true),
            VoiceLine(text: VoiceScript.phase(.exhale, breath: 1, hadIntro: true), pause: 1.5, isCue: true),
            VoiceLine(text: "And when you're ready... gently allow your eyes to open.", pause: 0.5),
        ])
        soundscape.stop()
    }

    func stop() {
        sayTask?.cancel()
        soundscape.stopVoice()
    }

    // MARK: - Speaking

    /// The line being said in the middle of a session; a new one replaces it.
    private var sayTask: Task<Void, Never>?

    /// The beat a facilitator leaves between sentences. This, not a slow voice, is
    /// what makes the guidance feel unhurried.
    private static let sentenceGap = 0.55

    private func say(_ text: String, isCue: Bool = false) {
        sayTask?.cancel()
        sayTask = Task { await speakPhrases(of: text, isCue: isCue) }
    }

    private func speak(_ lines: [VoiceLine]) async {
        for line in lines {
            guard !Task.isCancelled else { return }
            await speakPhrases(of: line.text, isCue: line.isCue)
            guard !Task.isCancelled else { return }
            try? await Task.sleep(for: .seconds(line.pause))
        }
    }

    /// Says each sentence on its own, with a short beat between, so a long line arrives
    /// as a few calm phrases rather than one run-on.
    private func speakPhrases(of text: String, isCue: Bool) async {
        let phrases = Self.phrases(in: text)
        for (index, phrase) in phrases.enumerated() {
            guard !Task.isCancelled else { return }
            await soundscape.say(utterance(phrase, isCue: isCue))
            if index < phrases.count - 1 {
                try? await Task.sleep(for: .seconds(Self.sentenceGap))
            }
        }
    }

    static func phrases(in text: String) -> [String] {
        var phrases: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { sentence, _, _, _ in
            if let sentence = sentence?.trimmingCharacters(in: .whitespacesAndNewlines), !sentence.isEmpty {
                phrases.append(sentence)
            }
        }
        return phrases.isEmpty ? [text] : phrases
    }

    /// A natural pace in the voice's own pitch, a little soft. Breath cues are softer
    /// still and arrive a beat after the breath turns, so they ease in rather than land.
    private func utterance(_ text: String, isCue: Bool = false) -> AVSpeechUtterance {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * persona.voiceRate
        utterance.pitchMultiplier = persona.voicePitch
        utterance.volume = isCue ? 0.75 : 0.9
        if isCue { utterance.preUtteranceDelay = 0.15 }
        return utterance
    }
}
