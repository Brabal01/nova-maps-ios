import AVFoundation
import Foundation
import OSLog

@MainActor
final class NavigationVoice: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    enum SpeechPriority: Int, Comparable, Sendable {
        case normal = 0
        case immediate = 1
        case critical = 2

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    struct VoiceChoice: Sendable {
        let identifier: String
        let name: String
    }

    enum RoadAlertAcceptance: String, Equatable, Sendable {
        case toneStarted
        case speechStarted
        case busy
        case unavailable
        case disabled
    }

    private struct QueuedSpeech {
        let text: String
        let settings: NavigationSettings.Values
        let priority: SpeechPriority
        let enqueuedAt: Date
        let replayable: Bool
    }

    private let synthesizer = AVSpeechSynthesizer()
    private let audio = AVAudioSession.sharedInstance()
    private var interruption: (any NSObjectProtocol)?
    private var routeChange: (any NSObjectProtocol)?
    private var current: AVSpeechUtterance?
    private var currentPriority: SpeechPriority = .normal
    private var currentReplayable = false
    private var queued: QueuedSpeech?
    private var player: AVAudioPlayer?
    private var speechAfterTone: (String, NavigationSettings.Values)?
    private var activeAudio = false
    private var interrupted = false
    private var interruptedSpeech: (text: String, priority: SpeechPriority, at: Date)?
    private var replayTask: Task<Void, Never>?
    /// The session validates the cue against the current route and maneuver before speaking.
    var onInterruptionReplay: ((String, SpeechPriority) -> Void)?
    var onAudioInterruption: (() -> Void)?
    var onAudioRouteChange: (() -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
        interruption = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: audio, queue: .main
        ) { [weak self] notification in
            let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self, let raw = type,
                      let interruptionType = AVAudioSession.InterruptionType(rawValue: raw) else { return }
                switch interruptionType {
                case .began:
                    let cue: (String, SpeechPriority)? = {
                        if let current, currentReplayable { return (current.speechString, currentPriority) }
                        if let queued, queued.replayable { return (queued.text, queued.priority) }
                        return nil
                    }()
                    self.interrupted = true
                    self.onAudioInterruption?()
                    self.stop()
                    self.interruptedSpeech = cue.map { (text: $0.0, priority: $0.1, at: Date()) }
                case .ended:
                    self.interrupted = false
                    self.scheduleInterruptionReplay()
                default:
                    break
                }
            }
        }
        routeChange = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: audio, queue: .main
        ) { [weak self] notification in
            let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self, let reason,
                      let change = AVAudioSession.RouteChangeReason(rawValue: reason),
                      change == .oldDeviceUnavailable else { return }
                // Headphones or car Bluetooth disappeared. Never continue the sentence through the
                // iPhone speaker and never replay it on the new output.
                self.onAudioRouteChange?()
                self.stop()
            }
        }
    }

    deinit {
        if let interruption { NotificationCenter.default.removeObserver(interruption) }
        if let routeChange { NotificationCenter.default.removeObserver(routeChange) }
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

    func speak(_ text: String, settings: NavigationSettings.Values, paused: Bool,
               priority: SpeechPriority = .normal, replayable: Bool = true) {
        guard settings.voice != .muted, !paused, !interrupted, !text.isEmpty else { return }
        // Audit F-013: Do not abruptly cut off an active utterance for equal/lower priority prompts;
        // queue the latest prompt cleanly and play it immediately after the current utterance finishes.
        if current != nil && priority <= currentPriority {
            queued = QueuedSpeech(text: text, settings: settings, priority: priority,
                                  enqueuedAt: Date(), replayable: replayable)
            return
        }
        queued = nil
        interruptedSpeech = nil
        if let current { retire(current, deactivate: false) }
        stopTone()
        currentPriority = priority
        speakNow(text, settings: settings, replayable: replayable)
    }

    /// Exposed for unit testing priority queue decisions without requiring AVAudioSession hardware.
    static func shouldInterrupt(current: SpeechPriority, incoming: SpeechPriority) -> Bool {
        incoming > current
    }

    /// Road warnings are accepted only when an audible output actually starts. A busy synthesizer
    /// or player is not delivery; the navigation session keeps the event pending and retries.
    @discardableResult
    func roadAlert(_ message: String, settings: NavigationSettings.Values, tone: Bool, spoken: Bool) -> RoadAlertAcceptance {
        guard settings.voice != .muted, !interrupted else { return .disabled }
        guard current == nil, player == nil else { return .busy }
        if tone, let url = Bundle.main.url(forResource: "RoadSpeedWarning", withExtension: "wav") {
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                try beginAudio(settings)
                player.delegate = self
                self.player = player
                speechAfterTone = spoken ? (message, settings) : nil
                if player.play() { return .toneStarted }
                stopTone()
                releaseAudio()
            } catch {
                releaseAudio()
            }
        }
        if spoken {
            return speakNow(message, settings: settings, replayable: false) ? .speechStarted : .unavailable
        }
        return .unavailable
    }

    var isBusy: Bool { current != nil || player != nil }

    @discardableResult
    private func speakNow(_ text: String, settings: NavigationSettings.Values, replayable: Bool) -> Bool {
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
            currentReplayable = replayable
            synthesizer.speak(utterance)
            return true
        } catch {
            releaseAudio()
            Diagnostics.map.notice("Navigation audio session unavailable")
            return false
        }
    }

    func stop() {
        queued = nil
        interruptedSpeech = nil
        replayTask?.cancel()
        replayTask = nil
        stopTone()
        if let current { retire(current, deactivate: true) } else { releaseAudio() }
    }

    private func scheduleInterruptionReplay() {
        guard let cue = interruptedSpeech,
              Date().timeIntervalSince(cue.at) <= 30 else {
            interruptedSpeech = nil
            return
        }
        interruptedSpeech = nil
        replayTask?.cancel()
        replayTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard let self, !Task.isCancelled, !self.interrupted else { return }
            // The session revalidates route, maneuver, distance, state and voice settings.
            self.onInterruptionReplay?(cue.text, cue.priority)
        }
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
                self.speakNow(message, settings: settings, replayable: false)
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
            self.currentPriority = .normal
            self.currentReplayable = false
            if let next = self.queued, !self.interrupted, Date().timeIntervalSince(next.enqueuedAt) <= 8.0 {
                self.queued = nil
                self.currentPriority = next.priority
                self.speakNow(next.text, settings: next.settings, replayable: next.replayable)
            } else {
                self.queued = nil
                self.releaseAudio()
            }
        }
    }
}
