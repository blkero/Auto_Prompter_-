import AVFoundation
import Foundation
import Speech

final class AppleSpeechTrackingEngine: SpeechTrackingEngine {
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var restartTask: Task<Void, Never>?
    private var continuation: AsyncStream<SpeechTrackingUpdate>.Continuation?
    private var currentScript = ""
    private var isRunning = false
    private var isRestartingSession = false
    private var smoothedAudioLevel = 0.0
    private var voiceHoldUntil = Date.distantPast
    private var lastAudioActivityEmission = Date.distantPast

    lazy var updates: AsyncStream<SpeechTrackingUpdate> = {
        AsyncStream { continuation in
            self.continuation = continuation
        }
    }()

    func start(script: String) {
        currentScript = script
        stopRecognitionSession()
        requestSpeechAuthorization()
    }

    func stop() {
        isRunning = false
        restartTask?.cancel()
        restartTask = nil
        stopRecognitionSession()
    }

    private func requestSpeechAuthorization() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                guard let self else { return }

                switch status {
                case .authorized:
                    self.requestMicrophoneAuthorization()
                case .denied, .restricted:
                    self.emitStatus("语音识别未授权")
                case .notDetermined:
                    self.emitStatus("等待语音识别授权")
                @unknown default:
                    self.emitStatus("语音识别不可用")
                }
            }
        }
    }

    private func requestMicrophoneAuthorization() {
        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }

                if granted {
                    self.startRecognitionSession()
                } else {
                    self.emitStatus("麦克风未授权")
                }
            }
        }
    }

    private func startRecognitionSession() {
        guard let recognizer else {
            emitStatus("当前设备不支持普通话识别")
            return
        }

        guard recognizer.isAvailable else {
            emitStatus("语音识别暂不可用")
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if #available(iOS 16.0, *) {
                request.addsPunctuation = false
            }
            recognitionRequest = request

            let inputNode = audioEngine.inputNode
            inputNode.removeTap(onBus: 0)
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
                self?.recognitionRequest?.append(buffer)
                self?.handleAudioActivity(buffer)
            }

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                self?.handleRecognitionResult(result, error: error)
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRunning = true
            emitStatus("正在听")
            scheduleRecognitionRestart()
        } catch {
            emitStatus("麦克风启动失败")
            stopRecognitionSession()
        }
    }

    private func handleRecognitionResult(_ result: SFSpeechRecognitionResult?, error: Error?) {
        if let result {
            let transcript = result.bestTranscription.formattedString
            let confidence = result.bestTranscription.segments.suffix(3).map(\.confidence).average(defaultValue: 0.82)
            continuation?.yield(
                SpeechTrackingUpdate(
                    transcript: transcript,
                    confidence: Double(confidence),
                    isFinal: result.isFinal
                )
            )
        }

        if error != nil, !isRestartingSession {
            emitStatus("识别中断，正在重连")
            restartRecognitionSessionSoon()
        }
    }

    private func scheduleRecognitionRestart() {
        restartTask?.cancel()
        restartTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(50))
            await MainActor.run {
                self?.restartRecognitionSessionSoon()
            }
        }
    }

    private func restartRecognitionSessionSoon() {
        guard isRunning, !isRestartingSession else { return }

        isRestartingSession = true
        stopRecognitionSession()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, !self.currentScript.isEmpty else { return }
            self.isRestartingSession = false
            self.startRecognitionSession()
        }
    }

    private func stopRecognitionSession() {
        restartTask?.cancel()
        restartTask = nil

        if audioEngine.isRunning {
            audioEngine.stop()
        }

        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        smoothedAudioLevel = 0
        voiceHoldUntil = .distantPast
        lastAudioActivityEmission = .distantPast
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func handleAudioActivity(_ buffer: AVAudioPCMBuffer) {
        let rawLevel = audioLevel(from: buffer)
        smoothedAudioLevel = smoothedAudioLevel * 0.78 + rawLevel * 0.22

        let now = Date()
        if smoothedAudioLevel > 0.018 {
            voiceHoldUntil = now.addingTimeInterval(0.45)
        }

        guard now.timeIntervalSince(lastAudioActivityEmission) >= 0.18 else { return }
        lastAudioActivityEmission = now

        continuation?.yield(
            SpeechTrackingUpdate(
                transcript: "",
                confidence: 0,
                isFinal: false,
                audioLevel: smoothedAudioLevel,
                isVoiceDetected: now <= voiceHoldUntil
            )
        )
    }

    private func audioLevel(from buffer: AVAudioPCMBuffer) -> Double {
        guard
            let channelData = buffer.floatChannelData,
            buffer.frameLength > 0
        else { return 0 }

        let channelCount = max(1, Int(buffer.format.channelCount))
        let frameCount = Int(buffer.frameLength)
        var sum = 0.0

        for channelIndex in 0..<channelCount {
            let samples = channelData[channelIndex]
            for frameIndex in 0..<frameCount {
                let sample = Double(samples[frameIndex])
                sum += sample * sample
            }
        }

        let meanSquare = sum / Double(frameCount * channelCount)
        return min(1, sqrt(meanSquare))
    }

    private func emitStatus(_ message: String) {
        continuation?.yield(
            SpeechTrackingUpdate(
                transcript: "",
                confidence: 0,
                isFinal: false,
                statusMessage: message
            )
        )
    }
}

private extension Array where Element == Float {
    func average(defaultValue: Float) -> Float {
        guard !isEmpty else { return defaultValue }
        return reduce(0, +) / Float(count)
    }
}
