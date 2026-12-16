import AppKit
import Foundation
import Observation

enum StoneSoundOption: String, CaseIterable, Identifiable, Sendable {
    case stone1 = "stone-1"
    case stone2 = "stone-2"
    case stone3 = "stone-3"
    case stone4 = "stone-4"
    case stone5 = "stone-5"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .stone1: "Stone 1 (Crisp)"
        case .stone2: "Stone 2 (Warm)"
        case .stone3: "Stone 3 (Soft)"
        case .stone4: "Stone 4 (Deep)"
        case .stone5: "Stone 5 (Bright)"
        }
    }
}

@Observable
@MainActor
final class SoundManager {
    static let shared = SoundManager()

    var isMuted: Bool {
        didSet {
            UserDefaults.standard.set(isMuted, forKey: mutedKey)
        }
    }

    var selectedStoneSound: StoneSoundOption {
        didSet {
            UserDefaults.standard.set(selectedStoneSound.rawValue, forKey: stoneSoundKey)
        }
    }

    private var soundURLs: [String: URL] = [:]
    private var lastCountdownSecond: Int?
    private let mutedKey = "weiqi.sound.muted"
    private let stoneSoundKey = "weiqi.sound.stone"

    private init() {
        self.isMuted = UserDefaults.standard.bool(forKey: mutedKey)
        if let saved = UserDefaults.standard.string(forKey: stoneSoundKey),
           let option = StoneSoundOption(rawValue: saved) {
            self.selectedStoneSound = option
        } else {
            self.selectedStoneSound = .stone1
        }
        preloadAll()
    }

    private func preloadAll() {
        let names = [
            "stone-1", "stone-2", "stone-3", "stone-4", "stone-5",
            "capture-1", "capture-2", "capture-handful",
            "pass", "countdown-tick"
        ]
        for name in names {
            if let url = Bundle.main.url(forResource: name, withExtension: "wav") {
                soundURLs[name] = url
            }
        }
    }

    func playStone() {
        play(named: selectedStoneSound.rawValue)
    }

    func previewStoneSound(_ option: StoneSoundOption) {
        play(named: option.rawValue, ignoreMute: true)
    }

    func playCapture(count: Int) {
        if count >= 4 {
            play(named: "capture-handful")
        } else if count >= 2 {
            play(named: "capture-2")
        } else {
            play(named: "capture-1")
        }
    }

    func playPass() {
        play(named: "pass")
    }

    func playCountdownTickIfNeeded(secondsRemaining: Int) {
        guard secondsRemaining > 0, secondsRemaining <= 10 else {
            lastCountdownSecond = nil
            return
        }
        guard lastCountdownSecond != secondsRemaining else { return }
        lastCountdownSecond = secondsRemaining
        play(named: "countdown-tick")
    }

    private func play(named name: String, ignoreMute: Bool = false) {
        guard (ignoreMute || !isMuted), let url = soundURLs[name] else { return }
        NSSound(contentsOf: url, byReference: true)?.play()
    }
}
