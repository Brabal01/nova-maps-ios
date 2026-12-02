import AVFoundation
import Foundation
import OSLog

@MainActor
final class NavigationVoice: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    struct VoiceChoice: Sendable {
        let identifier: String
        let name: String
    }

    private let synthesizer = AVSpeechSynthesizer()
    private let audio = AVAudioSession.sharedInstance()
    private var interruption: (any NSObjectProtocol)?
    private var current: AVSpeechUtterance?
    private var player: AVAudioPlayer?
    private var speechAfterTone: (String, NavigationSettings.Values)?
    private var activeAudio = false
    private var interrupted = false

    override init() {
        super.init()
        synthesizer.delegate = self
        interruption = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: audio, queue: .main
        ) { [weak self] notification in
            let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self, let type else { return }
                self.interrupted = type == AVAudioSession.InterruptionType.began.rawValue
                if self.interrupted { self.stop() }
            }
        }
    }

    deinit {
        if let interruption { NotificationCenter.default.removeObserver(interruption) }
    }

    static func voiceChoices(_ choice: NavigationSettings.SpeechLanguage) async -> [VoiceChoice] {
        let prefix = languagePrefix(choice)
        // The system can take time to enumerate voice assets. Only immutable display data crosses back to the UI.
        return await Task.detached(priority: .utility) {
            AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(prefix) }
                .map { VoiceChoice(identifier: $0.identifier, name: $0.name) }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }.value
    }

    private static func languagePrefix(_ choice: NavigationSettings.SpeechLanguage) -> String {
        let appLanguage = Bundle.main.preferredLocalizations.first ?? "en"
        return (choice.code ?? appLanguage).split(separator: "-").first.map(String.init) ?? "en"
    }

    func speak(_ text: String, settings: NavigationSettings.Values, paused: Bool) {
        guard settings.voice != .muted, !paused, !interrupted, !text.isEmpty else { return }
        if let current { retire(current, deactivate: false) }
        stopTone()
        speak(text, settings: settings)
    }

    func roadAlert(_ message: String, settings: NavigationSettings.Values, tone: Bool, spoken: Bool) {
        guard current == nil, player == nil, settings.voice != .muted, !interrupted else { return }
        if tone, let url = Bundle.main.url(forResource: "RoadSpeedWarning", withExtension: "wav") {
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                try beginAudio(settings)
                player.delegate = self
                self.player = player
                speechAfterTone = spoken ? (message, settings) : nil
                if player.play() { return }
                stopTone()
                releaseAudio()
            } catch {
                releaseAudio()
            }
        }
        if spoken { speak(message, settings: settings) }
    }

    private func speak(_ text: String, settings: NavigationSettings.Values) {
        let utterance = AVSpeechUtterance(string: text)
        let preferred = settings.voiceIdentifier.isEmpty ? nil : AVSpeechSynthesisVoice(identifier: settings.voiceIdentifier)
        if let preferred, preferred.language.hasPrefix(Self.languagePrefix(settings.language)) {
            utterance.voice = preferred
        } else {
            utterance.voice = AVSpeechSynthesisVoice(language: settings.language.code ??
                ((Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("cs") ? "cs-CZ" : "en-US"))
        }
        do {
            try beginAudio(settings)
            current = utterance
            synthesizer.speak(utterance)
        } catch {
            releaseAudio()
            Diagnostics.map.notice("Navigation audio session unavailable")
        }
    }

    func stop() {
        stopTone()
        if let current { retire(current, deactivate: true) } else { releaseAudio() }
    }

    private func retire(_ utterance: AVSpeechUtterance, deactivate: Bool) {
        guard current === utterance else { return }
        current = nil
        synthesizer.stopSpeaking(at: .immediate)
        if deactivate { releaseAudio() }
    }

    private func beginAudio(_ settings: NavigationSettings.Values) throws {
        let options: AVAudioSession.CategoryOptions = settings.duckAudio
            ? [.duckOthers, .interruptSpokenAudioAndMixWithOthers] : [.mixWithOthers]
        try audio.setCategory(.playback, mode: .voicePrompt, options: options)
        try audio.setActive(true)
        activeAudio = true
    }

    private func stopTone() {
        let obsolete = player
        player = nil
        speechAfterTone = nil
        obsolete?.stop()
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let identity = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let active = self.player, ObjectIdentifier(active) == identity else { return }
            let speech = self.speechAfterTone
            self.stopTone()
            if let (message, settings) = speech, !self.interrupted {
                self.speak(message, settings: settings)
            } else {
                self.releaseAudio()
            }
        }
    }

    private func releaseAudio() {
        guard activeAudio else { return }
        activeAudio = false
        try? audio.setActive(false, options: [.notifyOthersOnDeactivation])
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finished(ObjectIdentifier(utterance))
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finished(ObjectIdentifier(utterance))
    }

    nonisolated private func finished(_ identity: ObjectIdentifier) {
        Task { @MainActor [weak self] in
            guard let self, let current = self.current, ObjectIdentifier(current) == identity else { return }
            self.current = nil
            self.releaseAudio()
        }
    }
}
