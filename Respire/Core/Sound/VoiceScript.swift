//
//  VoiceScript.swift
//  Respire
//
//  Everything the voice says, in one place, so it reads like the script it is.
//  Written the way a breathwork facilitator talks: short phrases at a natural pace,
//  with the calm in the space between them, not in stretched-out words. Ellipses mark
//  where the speech engine should linger: room to inhale, hold, or exhale. Each sentence
//  is spoken on its own with a beat after it. Cues are a few words, so they land
//  inside the breath they describe: a settling-in, the first two
//  breaths counted through, three quiet reminders spread across the session, a cue
//  for the last breath, and a closing that brings you back. Written for each focus.
//

import Foundation

/// One spoken line and the silence after it, in seconds.
struct VoiceLine {
    let text: String
    var pause: Double = 2
    /// A breath cue, said a little softer than the talk around it.
    var isCue = false
}

enum VoiceScript {
    /// Text written to be read (a gate, a journey's guidance, an anchor) made ready to be
    /// heard: each comma, semicolon, colon, or dash becomes an ellipsis, which the speech
    /// engine takes as a breath-length pause. The screen keeps the clean version.
    static func paced(_ text: String) -> String {
        text.replacing(/\s*(?:[,;:]|—|–|\s-)\s+/, with: "... ")
    }

    // MARK: Settling in

    /// The settling-in. `brief` is for people who've heard the full one a few times already:
    /// a welcome back, the one line about this session, and straight in.
    static func intro(focus: SessionFocus, minutes: Int?, guidance: String?, breathSound: Bool, brief: Bool = false) -> [VoiceLine] {
        if brief {
            var lines = [
                VoiceLine(text: "Welcome back...", pause: 1),
                VoiceLine(text: "Settle in... Let yourself be comfortable... And when you're ready... let your eyes close.", pause: 3),
            ]
            if let guidance, !guidance.isEmpty {
                lines.append(VoiceLine(text: paced(guidance), pause: 2))
            }
            lines.append(VoiceLine(text: "Now... let's begin.", pause: 1))
            return lines
        }
        var lines: [VoiceLine] = [
            VoiceLine(text: "Welcome...", pause: 1.5),
            VoiceLine(text: "Let yourself settle... sitting, or lying down... whichever feels easy."),
            VoiceLine(text: "Allow your hands to rest... wherever they feel soft."),
            VoiceLine(text: "And when you're ready... gently let your eyes close.", pause: 4),
            VoiceLine(text: "Notice what's holding you... The floor... The chair... The surface beneath you.", pause: 3),
        ]

        let length = switch minutes {
        case .some(1): "For this one minute..."
        case .some(let n) where n > 1: "For these \(n) minutes..."
        default: "For as long as you like..."
        }
        switch focus {
        case .calmAnxiety:
            lines.append(VoiceLine(text: "\(length) we'll let the breath slow down... The out-breath... a little longer than the in-breath."))
            lines.append(VoiceLine(text: "That long, slow out-breath... is what helps the body soften and settle."))
        case .focus:
            lines.append(VoiceLine(text: "\(length) we'll find a smooth... even... steady rhythm."))
            lines.append(VoiceLine(text: "If your mind wanders... that's all right... The next breath is always here... waiting for you."))
        case .windDown:
            lines.append(VoiceLine(text: "\(length) we'll breathe slowly... with a long, easy out-breath."))
            lines.append(VoiceLine(text: "Nothing else to do now... Simply allow the day... to melt away."))
        }

        if let guidance, !guidance.isEmpty {
            lines.append(VoiceLine(text: "Today's practice...", pause: 1.5))
            lines.append(VoiceLine(text: paced(guidance), pause: 2.5))
        }

        if breathSound {
            lines.append(VoiceLine(text: "You'll hear the soft sound of a breath... Let your breath rise with it... and soften as it fades."))
        }
        lines.append(VoiceLine(text: "Now... let's begin.", pause: 1))
        return lines
    }

    // MARK: The first breaths

    /// How a facilitator counts you through: a few words in the present tense, said as
    /// the breath turns, a little different the second time so it never sounds like a drill.
    static func phase(_ phase: BreathPhase, breath: Int, hadIntro: Bool) -> String {
        let second = breath % 2 == 0
        switch phase {
        case .inhale:
            if breath == 1 && !hadIntro { return "Let your eyes close... and gently breathe in..." }
            return second ? "Softly... breathing in..." : "Breathing in..."
        case .holdFull: return "And pause... softly..."
        case .exhale: return second ? "And out... slow and smooth..." : "And release..."
        case .holdEmpty: return "And rest..."
        }
    }

    /// "And release... the rush of today..."
    static func letGo(of item: String) -> String {
        "And release... \(item.prefix(1).lowercased() + item.dropFirst())..."
    }

    static let lastBreathIn = "One more breath in... long and full..."
    static let lastBreathOut = "And let it all go... softly..."

    // MARK: Along the way

    /// Three reminders, said about a third, a half, and four-fifths of the way through.
    static func reminders(for focus: SessionFocus?) -> [String] {
        switch focus {
        case .calmAnxiety, nil:
            [
                "Let each out-breath be slow... and easy... Like a long, soft sigh...",
                "If your mind has wandered... that's all right... Minds do that... Simply return... to the breath.",
                "Allow your shoulders to melt down... Let your jaw soften... Let your face relax...",
            ]
        case .focus:
            [
                "Let your attention rest... where the breath feels most clear... The nose... the chest... or the belly.",
                "When a thought pulls you away... simply notice it... Then come home... Each return is the practice.",
                "Smooth... and steady... Nothing to force...",
            ]
        case .windDown:
            [
                "Let your body grow heavy... Allow what's beneath you... to hold all of your weight.",
                "If thoughts of the day arise... let them drift by... They can wait... until tomorrow.",
                "With each out-breath... sink a little more... into stillness.",
            ]
        }
    }

    // MARK: Coming back

    /// Said when someone taps Breathe easy: permission to stop working, and the easy pace.
    static let easeOff = "That's alright... Let's come back to easy breathing... No holding... Just breathe in gently... and let a long, slow breath out."

    /// After the closing, so nobody stands up dizzy.
    static let grounding = VoiceLine(text: "Take your time getting up... and have a sip of water.", pause: 0)

    /// After the closing bell. `nil` is a Place, a short visit.
    static func closing(for focus: SessionFocus?) -> [VoiceLine] {
        switch focus {
        case .calmAnxiety:
            [
                VoiceLine(text: "Now... let your breath find its own rhythm again...", pause: 3),
                VoiceLine(text: "Notice how you feel... Something softer, maybe... than when you began.", pause: 4),
                VoiceLine(text: "And when you're ready... gently allow your eyes to open.", pause: 0),
            ]
        case .focus:
            [
                VoiceLine(text: "Now... let the breath find its own rhythm again...", pause: 3),
                VoiceLine(text: "Notice the steadiness you've found... It's always here... whenever you need it.", pause: 3),
                VoiceLine(text: "When you're ready... let your eyes open... And move gently into your day.", pause: 0),
            ]
        case .windDown:
            [
                VoiceLine(text: "Now... let your breath find its own easy pace...", pause: 3),
                VoiceLine(text: "If you're drifting to sleep... there's no need to open your eyes... Stay with the quiet... Let yourself rest.", pause: 3),
                VoiceLine(text: "Otherwise... whenever you're ready... gently allow your eyes to open.", pause: 0),
            ]
        case nil:
            [
                VoiceLine(text: "And so... this visit comes to a close...", pause: 2),
                VoiceLine(text: "Notice how you feel... Simply notice...", pause: 3),
                VoiceLine(text: "When you're ready... gently allow your eyes to open.", pause: 0),
            ]
        }
    }
}
