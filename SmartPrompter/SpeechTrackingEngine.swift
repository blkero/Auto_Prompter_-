import Foundation

struct SpeechTrackingUpdate: Equatable {
    let transcript: String
    let confidence: Double
    let isFinal: Bool
    var statusMessage: String? = nil
    var audioLevel: Double? = nil
    var isVoiceDetected: Bool? = nil
}

protocol SpeechTrackingEngine {
    var updates: AsyncStream<SpeechTrackingUpdate> { get }
    func start(script: String)
    func stop()
}
