import Foundation

final class ModelSpeechTrackingEngine: SpeechTrackingEngine {
    private let stream = AsyncStream<SpeechTrackingUpdate> { _ in }

    var updates: AsyncStream<SpeechTrackingUpdate> {
        stream
    }

    func start(script: String) {
        // Future path: capture microphone audio, run the distilled Mandarin CTC/Core ML model,
        // emit approximate pinyin or character updates, then let FuzzyScriptAligner locate progress.
        _ = script
    }

    func stop() {}
}
