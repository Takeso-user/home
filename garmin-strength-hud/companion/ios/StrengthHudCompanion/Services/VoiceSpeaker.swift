import AVFoundation
import Foundation
import StrengthHudCore

final class VoiceSpeaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {

    @Published var isMuted: Bool = false
    @Published var speechRate: Float = 0.52 // Brisk natural gym cadence (0.0..1.0)
    @Published var lastSpokenText: String = ""

    private let synthesizer = AVSpeechSynthesizer()
    private let audioSession = AVAudioSession.sharedInstance()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, language: String = "en-US") {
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

    func speakSample(language: AppLanguage, unit: WeightUnitPref) {
        let sampleEvent = VoiceEventPayload(
            event: "transition",
            exName: language.resolvedCode == "ru" ? "Тяга верхнего блока" : (language.resolvedCode == "pl" ? "Ściąganie drążka" : "Lat Pulldown"),
            totalSets: 4,
            reps: 12,
            weightKg: 50,
            unit: unit.unitLabel,
            restSec: 90
        )
        let built = VoicePhraseBuilder.buildPhrase(for: sampleEvent, language: language, unitOverride: unit)
        speak(built.text, language: built.bcp47)
    }

    private func bestVoice(for language: String) -> AVSpeechSynthesisVoice? {
        let prefix = language.prefix(2).lowercased()
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix(prefix)
        }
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
            try audioSession.setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            // Ignore when another utterance starts immediately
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
