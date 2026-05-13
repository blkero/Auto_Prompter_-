import Foundation

private enum SpeechFollowMode {
    case stable
    case briefPause
    case waiting
    case recovering
}

@MainActor
final class TeleprompterViewModel: ObservableObject {
    @Published var script: String {
        didSet {
            segments = ScriptSegmenter.segments(from: script)
            alignmentIndex = aligner.makeIndex(for: script)
            readingOffset = min(readingOffset, Double(script.count))
            updateActiveSegment(allowBackward: !isPlaying)
            saveActiveDocumentContent()
        }
    }

    @Published var documents: [ScriptDocument]
    @Published var activeDocumentID: UUID
    @Published var segments: [ScriptSegment]
    @Published var settings: TeleprompterSettings {
        didSet {
            SettingsStore.save(settings)
        }
    }
    @Published var isPlaying = false
    @Published var readingOffset = 0.0
    @Published var activeSegmentID = 0
    @Published var lastTranscript = ""
    @Published var trackerStatus = "待机"
    @Published var countdownRemaining: Int?

    private let aligner = FuzzyScriptAligner()
    private var alignmentIndex: ScriptAlignmentIndex
    private let speechEngine: SpeechTrackingEngine
    private var updateTask: Task<Void, Never>?
    private var tickerTask: Task<Void, Never>?
    private var countdownTask: Task<Void, Never>?
    private var silenceMonitorTask: Task<Void, Never>?
    private var isReplacingDocumentContent = false
    private var lastVoiceActivityAt: Date?
    private var lastAlignedOffset: Int?
    private var lastAlignmentAt: Date?
    private var followMode: SpeechFollowMode = .stable
    private var failedAlignmentCount = 0
    private var recoveryCandidateSegmentID: Int?
    private var recoveryCandidateCount = 0
    private var adaptiveSpeedMultiplier = 1.0
    private var silenceSpeedMultiplier = 1.0
    private let tickInterval = 0.1

    var isImmersive: Bool {
        isPlaying || countdownRemaining != nil
    }

    var progressFraction: Double {
        guard !script.isEmpty else { return 0 }
        return min(max(readingOffset / Double(script.count), 0), 1)
    }

    var remainingCharacterCount: Int {
        max(script.count - Int(readingOffset), 0)
    }

    var activeDocument: ScriptDocument? {
        documents.first { $0.id == activeDocumentID }
    }

    init(speechEngine: SpeechTrackingEngine = AppleSpeechTrackingEngine()) {
        let loadedDocuments = ScriptDocumentStore.loadDocuments()
        let savedActiveDocumentID = ScriptDocumentStore.loadActiveDocumentID()
        let activeDocument = loadedDocuments.first(where: { $0.id == savedActiveDocumentID }) ?? loadedDocuments[0]

        settings = SettingsStore.load()
        documents = loadedDocuments
        activeDocumentID = activeDocument.id
        script = activeDocument.content
        segments = ScriptSegmenter.segments(from: activeDocument.content)
        alignmentIndex = FuzzyScriptAligner().makeIndex(for: activeDocument.content)
        self.speechEngine = speechEngine

        if savedActiveDocumentID == nil {
            ScriptDocumentStore.saveActiveDocumentID(activeDocument.id)
        }
    }

    func togglePlayback() {
        if isPlaying || countdownRemaining != nil {
            pause()
        } else {
            play()
        }
    }

    func play() {
        guard !isPlaying else { return }
        guard countdownRemaining == nil else { return }

        if settings.countdownSeconds > 0 {
            startCountdown()
            return
        }

        startPlayback()
    }

    func resetToStart() {
        pause()
        readingOffset = 0
        activeSegmentID = segments.first?.id ?? 0
        lastTranscript = ""
        trackerStatus = "待机"
    }

    func createDocument() {
        pause()
        let now = Date()
        let newDocument = ScriptDocument(
            title: "未命名文稿",
            content: "",
            createdAt: now,
            updatedAt: now
        )

        documents.insert(newDocument, at: 0)
        documents = Array(documents.prefix(ScriptDocumentStore.maximumDocumentCount))
        activeDocumentID = newDocument.id
        script = ""
        resetReadingPosition()
        ScriptDocumentStore.saveDocuments(documents)
        ScriptDocumentStore.saveActiveDocumentID(newDocument.id)
        trackerStatus = "新建文稿"
    }

    func selectDocument(_ document: ScriptDocument) {
        guard document.id != activeDocumentID else { return }
        pause()
        activeDocumentID = document.id
        isReplacingDocumentContent = true
        script = document.content
        isReplacingDocumentContent = false
        resetReadingPosition()
        ScriptDocumentStore.saveActiveDocumentID(document.id)
        trackerStatus = "已切换文稿"
    }

    func deleteDocument(_ document: ScriptDocument) {
        guard documents.count > 1 else { return }

        documents.removeAll { $0.id == document.id }

        if activeDocumentID == document.id {
            let nextDocument = documents.first ?? ScriptDocumentStore.defaultDocument()
            activeDocumentID = nextDocument.id
            isReplacingDocumentContent = true
            script = nextDocument.content
            isReplacingDocumentContent = false
            resetReadingPosition()
            ScriptDocumentStore.saveActiveDocumentID(nextDocument.id)
        }

        ScriptDocumentStore.saveDocuments(documents)
        trackerStatus = "已删除文稿"
    }

    private func startPlayback() {
        isPlaying = true
        trackerStatus = settings.voiceFollowEnabled ? "跟随中" : "匀速播放"
        resetSpeechFollowState()
        startTicker()
        startSpeechTrackingIfNeeded()
    }

    func pause() {
        isPlaying = false
        trackerStatus = "已暂停"
        speechEngine.stop()
        updateTask?.cancel()
        updateTask = nil
        tickerTask?.cancel()
        tickerTask = nil
        countdownTask?.cancel()
        countdownTask = nil
        silenceMonitorTask?.cancel()
        silenceMonitorTask = nil
        countdownRemaining = nil
        lastVoiceActivityAt = nil
        lastAlignedOffset = nil
        lastAlignmentAt = nil
        resetSpeechFollowState()
    }

    func jumpToStart() {
        readingOffset = 0
        activeSegmentID = segments.first?.id ?? 0
    }

    func seek(toSegmentID segmentID: Int) {
        guard !isPlaying, countdownRemaining == nil else { return }
        guard let segment = segments.first(where: { $0.id == segmentID }) else { return }

        readingOffset = Double(segment.startOffset)
        activeSegmentID = segment.id
        trackerStatus = "已定位"
    }

    func updateScript(_ newScript: String) {
        script = newScript
        updateActiveSegment(allowBackward: !isPlaying)
    }

    private func saveActiveDocumentContent() {
        guard !isReplacingDocumentContent else { return }
        guard let index = documents.firstIndex(where: { $0.id == activeDocumentID }) else { return }

        documents[index].content = script
        documents[index].title = ScriptDocumentStore.title(for: script)
        documents[index].updatedAt = Date()
        ScriptDocumentStore.saveDocuments(documents)
        ScriptDocumentStore.saveActiveDocumentID(activeDocumentID)
    }

    private func resetReadingPosition() {
        readingOffset = 0
        activeSegmentID = segments.first?.id ?? 0
        lastTranscript = ""
        resetSpeechFollowState()
    }

    private func resetSpeechFollowState() {
        followMode = .stable
        failedAlignmentCount = 0
        recoveryCandidateSegmentID = nil
        recoveryCandidateCount = 0
        adaptiveSpeedMultiplier = 1.0
        silenceSpeedMultiplier = 1.0
    }

    private func startSpeechTrackingIfNeeded() {
        guard settings.voiceFollowEnabled else { return }

        lastVoiceActivityAt = Date()
        startSilenceMonitor()
        let updates = speechEngine.updates
        speechEngine.start(script: script)
        updateTask?.cancel()
        updateTask = Task { [weak self] in
            guard let self else { return }

            for await update in updates {
                if Task.isCancelled { break }
                self.apply(update)
            }
        }
    }

    private func apply(_ update: SpeechTrackingUpdate) {
        if update.isVoiceDetected == true {
            lastVoiceActivityAt = Date()
            if followMode == .briefPause || followMode == .waiting {
                followMode = .stable
            }
            if update.transcript.isEmpty, trackerStatus == "等待声音" || trackerStatus == "声音停顿" {
                trackerStatus = "正在听"
            }
        }

        if let statusMessage = update.statusMessage, update.transcript.isEmpty {
            trackerStatus = statusMessage
            return
        }

        lastTranscript = update.transcript
        guard !update.transcript.isEmpty else { return }

        guard let alignment = aligner.align(
            transcript: update.transcript,
            index: alignmentIndex,
            currentOffset: Int(readingOffset),
            options: alignmentSearchOptions()
        ) else {
            registerMissingAlignment()
            return
        }

        handle(alignment)
    }

    private func alignmentSearchOptions() -> ScriptAlignmentSearchOptions {
        switch followMode {
        case .stable:
            return ScriptAlignmentSearchOptions(
                backwardCharacters: 22,
                forwardCharacters: 86,
                transcriptTailLength: 20,
                minimumConfidence: 0.48,
                phoneticWeight: 0.12
            )
        case .briefPause:
            return ScriptAlignmentSearchOptions(
                backwardCharacters: 28,
                forwardCharacters: 118,
                transcriptTailLength: 20,
                minimumConfidence: 0.49,
                phoneticWeight: 0.12
            )
        case .waiting:
            return ScriptAlignmentSearchOptions(
                backwardCharacters: 34,
                forwardCharacters: 140,
                transcriptTailLength: 20,
                minimumConfidence: 0.50,
                phoneticWeight: 0.10
            )
        case .recovering:
            return ScriptAlignmentSearchOptions(
                backwardCharacters: 56,
                forwardCharacters: 340,
                transcriptTailLength: 24,
                minimumConfidence: 0.58,
                phoneticWeight: 0.10
            )
        }
    }

    private func registerMissingAlignment() {
        failedAlignmentCount += 1
        recoveryCandidateSegmentID = nil
        recoveryCandidateCount = 0

        if failedAlignmentCount >= 3 {
            followMode = .recovering
            trackerStatus = "正在找回位置"
        } else {
            trackerStatus = "听写中"
        }
    }

    private func handle(_ alignment: ScriptAlignment) {
        guard !segments.isEmpty else { return }

        let targetSegmentID = ScriptSegmenter.segmentIndex(for: alignment.offset, in: segments)
        let segmentGap = targetSegmentID - activeSegmentID
        let targetOffset = Double(alignment.offset)
        let gap = targetOffset - readingOffset

        if followMode != .recovering, isSuspiciousForwardMatch(segmentGap: segmentGap, gap: gap) {
            registerSuspiciousForwardMatch()
            return
        }

        lastVoiceActivityAt = Date()
        silenceSpeedMultiplier = 1.0

        if followMode == .recovering, segmentGap >= 2 {
            confirmRecoveryCandidate(targetSegmentID: targetSegmentID, alignment: alignment)
            return
        }

        failedAlignmentCount = 0
        recoveryCandidateSegmentID = nil
        recoveryCandidateCount = 0
        followMode = .stable
        updateAdaptiveSpeed(using: alignment)
        applyLocalCorrection(to: alignment)
        trackerStatus = "跟随中 \(Int(alignment.confidence * 100))%"
    }

    private func isSuspiciousForwardMatch(segmentGap: Int, gap: Double) -> Bool {
        segmentGap >= 2 || gap > safeForwardCorrectionLimit
    }

    private var safeForwardCorrectionLimit: Double {
        max(64, settings.spokenCharactersPerSecond * settings.scrollSpeed * 8)
    }

    private func registerSuspiciousForwardMatch() {
        failedAlignmentCount += 1
        if failedAlignmentCount >= 3 {
            followMode = .recovering
            trackerStatus = "正在找回位置"
        } else {
            trackerStatus = "忽略可疑跳读"
        }
    }

    private func confirmRecoveryCandidate(targetSegmentID: Int, alignment: ScriptAlignment) {
        if recoveryCandidateSegmentID == targetSegmentID {
            recoveryCandidateCount += 1
        } else {
            recoveryCandidateSegmentID = targetSegmentID
            recoveryCandidateCount = 1
        }

        guard recoveryCandidateCount >= 3 || alignment.confidence >= 0.86 else {
            trackerStatus = "确认位置中"
            adaptiveSpeedMultiplier = max(adaptiveSpeedMultiplier, 1.18)
            return
        }

        let maxRecoveryStep = max(92, settings.spokenCharactersPerSecond * settings.scrollSpeed * 12)
        let targetSegment = segments[targetSegmentID]
        let steppedOffset = min(Double(targetSegment.startOffset), readingOffset + maxRecoveryStep)
        readingOffset = min(steppedOffset, Double(script.count))
        updateActiveSegment(allowBackward: false)

        failedAlignmentCount = 0
        recoveryCandidateSegmentID = nil
        recoveryCandidateCount = 0
        followMode = .stable
        trackerStatus = "已找回位置"
    }

    private func applyLocalCorrection(to alignment: ScriptAlignment) {
        let targetOffset = Double(alignment.offset)
        let gap = targetOffset - readingOffset

        guard gap > 1 else {
            return
        }

        let correction: Double
        if gap > 28 {
            correction = min(gap * 0.34, 12)
        } else {
            correction = min(gap, 4.5)
        }

        readingOffset = min(readingOffset + correction, Double(script.count))
        updateActiveSegment(allowBackward: false)
    }

    private func updateAdaptiveSpeed(using alignment: ScriptAlignment) {
        defer {
            lastAlignedOffset = alignment.offset
            lastAlignmentAt = Date()
        }

        guard
            let lastAlignedOffset,
            let lastAlignmentAt
        else { return }

        let elapsed = Date().timeIntervalSince(lastAlignmentAt)
        let offsetDelta = alignment.offset - lastAlignedOffset
        guard elapsed > 0.25, offsetDelta > 0 else { return }

        let observedCharactersPerSecond = Double(offsetDelta) / elapsed
        let targetMultiplier = observedCharactersPerSecond / max(settings.spokenCharactersPerSecond, 1)
        adaptiveSpeedMultiplier = min(max(adaptiveSpeedMultiplier * 0.72 + targetMultiplier * 0.28, 0.55), 2.2)
    }

    private func startSilenceMonitor() {
        silenceMonitorTask?.cancel()
        silenceMonitorTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                self?.updateSilenceState()
            }
        }
    }

    private func updateSilenceState() {
        guard isPlaying, settings.voiceFollowEnabled, settings.autoPauseOnSilence else {
            silenceSpeedMultiplier = 1.0
            return
        }

        guard let lastVoiceActivityAt else { return }
        let silentDuration = Date().timeIntervalSince(lastVoiceActivityAt)

        if silentDuration >= 2.5 {
            followMode = .waiting
            silenceSpeedMultiplier = 0
            trackerStatus = "等待声音"
        } else if silentDuration >= 1.2 {
            if followMode != .recovering {
                followMode = .briefPause
            }
            silenceSpeedMultiplier = 0.35
            trackerStatus = "声音停顿"
        } else {
            if followMode == .briefPause || followMode == .waiting {
                followMode = .stable
            }
            silenceSpeedMultiplier = 1.0
        }
    }

    private func startCountdown() {
        countdownTask?.cancel()
        countdownRemaining = settings.countdownSeconds
        trackerStatus = "倒计时"

        countdownTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }

                if let remaining = self.countdownRemaining, remaining > 1 {
                    self.countdownRemaining = remaining - 1
                } else {
                    self.countdownRemaining = nil
                    self.countdownTask = nil
                    self.startPlayback()
                    return
                }
            }
        }
    }

    private func updateActiveSegment(allowBackward: Bool) {
        let nextID = ScriptSegmenter.segmentIndex(for: Int(readingOffset), in: segments)

        if allowBackward || nextID >= activeSegmentID {
            activeSegmentID = nextID
        }
    }

    private func startTicker() {
        tickerTask?.cancel()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(Int((self?.tickInterval ?? 0.1) * 1000)))
                self?.advanceByTimer()
            }
        }
    }

    private func advanceByTimer() {
        guard isPlaying else { return }

        let delta = settings.spokenCharactersPerSecond * settings.scrollSpeed * adaptiveSpeedMultiplier * silenceSpeedMultiplier * tickInterval
        guard delta > 0 else { return }

        readingOffset = min(readingOffset + delta, Double(script.count))
        updateActiveSegment(allowBackward: false)

        if readingOffset >= Double(script.count) {
            pause()
        }
    }
}
