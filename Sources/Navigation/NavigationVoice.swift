import AVFoundation
import Foundation
import OSLog

@MainActor
final class NavigationVoice: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private let audio = AVAudioSession.sharedInstance()
    private var interruption: (any NSObjectProtocol)?
    private var current: AVSpeechUtterance?
    private var activeAudio = false
    private var interrupted = false
    private(set) var lastPrompt: String?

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
                if self.interrupted { self.stop(clearLast: false) }
            }
        }
    }

    deinit {
        if let interruption { NotificationCenter.default.removeObserver(interruption) }
    }

    static func languages(_ choice: NavigationSettings.SpeechLanguage) -> [AVSpeechSynthesisVoice] {
        let appLanguage = Bundle.main.preferredLocalizations.first ?? "en"
        let prefix = (choice.code ?? appLanguage).split(separator: "-").first.map(String.init) ?? "en"
        return AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(prefix) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func speak(_ text: String, settings: NavigationSettings.Values, paused: Bool) {
        guard settings.voice != .muted, !paused, !interrupted, !text.isEmpty else { return }
        if let current { retire(current, deactivate: false) }
        let utterance = AVSpeechUtterance(string: text)
        let voices = Self.languages(settings.language)
        utterance.voice = voices.first { $0.identifier == settings.voiceIdentifier }
            ?? AVSpeechSynthesisVoice(language: settings.language.code ??
                ((Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("cs") ? "cs-CZ" : "en-US"))
        do {
            let options: AVAudioSession.CategoryOptions = settings.duckAudio
                ? [.duckOthers, .interruptSpokenAudioAndMixWithOthers] : [.mixWithOthers]
            try audio.setCategory(.playback, mode: .voicePrompt, options: options)
            try audio.setActive(true)
            activeAudio = true
            current = utterance
            lastPrompt = text
            synthesizer.speak(utterance)
        } catch {
            releaseAudio()
            Diagnostics.map.notice("Navigation audio session unavailable")
        }
    }

    func repeatPrompt(settings: NavigationSettings.Values, paused: Bool) {
        if let lastPrompt { speak(lastPrompt, settings: settings, paused: paused) }
    }

    func stop(clearLast: Bool = true) {
        if let current { retire(current, deactivate: true) } else { releaseAudio() }
        if clearLast { lastPrompt = nil }
    }

    private func retire(_ utterance: AVSpeechUtterance, deactivate: Bool) {
        guard current === utterance else { return }
        current = nil
        synthesizer.stopSpeaking(at: .immediate)
        if deactivate { releaseAudio() }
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
