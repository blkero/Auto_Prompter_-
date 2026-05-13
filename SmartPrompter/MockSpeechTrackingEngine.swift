import Foundation

final class MockSpeechTrackingEngine: SpeechTrackingEngine {
    private let charactersPerSecond = 5.8
    private var continuation: AsyncStream<SpeechTrackingUpdate>.Continuation?
    private var task: Task<Void, Never>?

    lazy var updates: AsyncStream<SpeechTrackingUpdate> = {
        AsyncStream { continuation in
            self.continuation = continuation
        }
    }()

    func start(script: String) {
        stop()

        let spokenUnits = Array(script.filter { !$0.isWhitespace })
        task = Task {
            var cursor = 0.0

            while !Task.isCancelled, Int(cursor) < spokenUnits.count {
                let interval = Double.random(in: 0.22...0.42)
                let spokenDelta = charactersPerSecond * interval * Double.random(in: 0.88...1.18)
                cursor = min(cursor + spokenDelta, Double(spokenUnits.count))
                let transcript = String(spokenUnits.prefix(Int(cursor.rounded(.down))))
                continuation?.yield(
                    SpeechTrackingUpdate(
                        transcript: transcript,
                        confidence: Double.random(in: 0.76...0.96),
                        isFinal: false
                    )
                )

                try? await Task.sleep(for: .milliseconds(Int(interval * 1000)))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
