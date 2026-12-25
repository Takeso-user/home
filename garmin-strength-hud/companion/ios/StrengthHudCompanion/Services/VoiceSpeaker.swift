import AVFoundation
import Foundation

final class VoiceSpeaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {

    @Published var isMuted: Bool = false
    @Published var speechRate: Float = 0.52 // Natural brisk gym cadence (0.0..1.0)
    @Published var lastSpokenText: String = ""

    private let synthesizer = AVSpeechSynthesizer()
    private let audioSession = AVAudioSession.sharedInstance()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, language: String = "ru-RU") {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isMuted else { return }

        DispatchQueue.main.async {
            self.lastSpokenText = trimmed
        }

        configureAudioSessionForDucking()

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = bestVoice(for: language)
        utterance.rate = speechRate
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        utterance.preUtteranceDelay = 0.05

        synthesizer.speak(utterance)
    }

    private func bestVoice(for language: String) -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix(language.prefix(2).lowercased())
        }
        // Prefer Premium / Enhanced Russian voices if installed on iPhone
        if let premium = voices.first(where: { $0.quality == .premium }) {
            return premium
        }
        if let enhanced = voices.first(where: { $0.quality == .enhanced }) {
            return enhanced
        }
        return AVSpeechSynthesisVoice(language: language)
    }

    private func configureAudioSessionForDucking() {
        do {
            try audioSession.setCategory(
                .playback,
                mode: .voicePrompt,
                options: [.mixWithOthers, .duckOthers, .allowBluetoothA2DP, .allowBluetooth]
            )
            try audioSession.setActive(true)
        } catch {
            print("[VoiceSpeaker] AudioSession activate failed: \(error.localizedDescription)")
        }
    }

    private func deactivateAudioSession() {
        do {
            // Restores Spotify / Apple Music volume smoothly after prompt ends
            try audioSession.setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            // Ignore when another utterance immediately starts
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        if !synthesizer.isSpeaking {
            deactivateAudioSession()
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        if !synthesizer.isSpeaking {
            deactivateAudioSession()
        }
    }
}
