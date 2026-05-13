import Foundation

struct ScriptAlignment {
    let offset: Int
    let confidence: Double
}

struct ScriptAlignmentIndex {
    let normalizedScript: NormalizedScript
}

struct ScriptAlignmentSearchOptions {
    var backwardCharacters = 20
    var forwardCharacters = 120
    var transcriptTailLength = 22
    var minimumConfidence = 0.46
    var phoneticWeight = 0.18
}

struct FuzzyScriptAligner {
    func makeIndex(for script: String) -> ScriptAlignmentIndex {
        ScriptAlignmentIndex(
            normalizedScript: normalizeScript(script, endOffset: script.count)
        )
    }

    func align(transcript: String, script: String, currentOffset: Int) -> ScriptAlignment? {
        align(
            transcript: transcript,
            index: makeIndex(for: script),
            currentOffset: currentOffset
        )
    }

    func align(transcript: String, index: ScriptAlignmentIndex, currentOffset: Int) -> ScriptAlignment? {
        align(
            transcript: transcript,
            index: index,
            currentOffset: currentOffset,
            options: ScriptAlignmentSearchOptions()
        )
    }

    func align(
        transcript: String,
        index: ScriptAlignmentIndex,
        currentOffset: Int,
        options: ScriptAlignmentSearchOptions
    ) -> ScriptAlignment? {
        let normalizedScript = index.normalizedScript
        let normalizedTranscript = normalized(transcript)
        guard !normalizedScript.characters.isEmpty, normalizedTranscript.count >= 2 else {
            return nil
        }

        let approximateNormalizedOffset = normalizedScript.normalizedOffset(forOriginalOffset: currentOffset)
        let searchStart = max(0, approximateNormalizedOffset - options.backwardCharacters)
        let searchEnd = min(normalizedScript.characters.count, approximateNormalizedOffset + options.forwardCharacters)
        let scriptCharacters = normalizedScript.characters
        let transcriptTail = Array(normalizedTranscript.suffix(options.transcriptTailLength))

        guard searchStart < searchEnd, !transcriptTail.isEmpty else {
            return nil
        }

        var bestOffset = currentOffset
        var bestScore = 0.0

        for offset in searchStart..<searchEnd {
            let remaining = scriptCharacters[offset..<scriptCharacters.count]
            let candidate = Array(remaining.prefix(transcriptTail.count))
            let score = combinedSimilarity(
                transcriptTail,
                candidate,
                phoneticWeight: options.phoneticWeight
            )

            if score > bestScore {
                bestScore = score
                bestOffset = offset + min(transcriptTail.count, candidate.count)
            }
        }

        guard bestScore >= options.minimumConfidence else { return nil }
        return ScriptAlignment(
            offset: normalizedScript.originalOffset(forNormalizedOffset: bestOffset),
            confidence: bestScore
        )
    }

    private func normalized(_ text: String) -> String {
        text.lowercased().filter { character in
            character.isLetter || character.isNumber || character.isChinese
        }
    }

    private func combinedSimilarity(
        _ heard: [Character],
        _ candidate: [Character],
        phoneticWeight: Double
    ) -> Double {
        let characterScore = similarity(heard, candidate)
        let heardPhonetic = phoneticCharacters(from: heard)
        let candidatePhonetic = phoneticCharacters(from: candidate)
        let phoneticScore = similarity(heardPhonetic, candidatePhonetic)
        let boundedPhoneticWeight = min(max(phoneticWeight, 0), 0.35)

        if characterScore >= 0.64 {
            return max(
                characterScore,
                characterScore * (1 - boundedPhoneticWeight) + phoneticScore * boundedPhoneticWeight
            )
        }

        let reducedPhoneticWeight = boundedPhoneticWeight * 0.72
        return max(
            characterScore,
            characterScore * (1 - reducedPhoneticWeight) + phoneticScore * reducedPhoneticWeight
        )
    }

    private func similarity(_ heard: [Character], _ candidate: [Character]) -> Double {
        guard !heard.isEmpty, !candidate.isEmpty else { return 0 }

        let distance = levenshtein(heard, candidate)
        let denominator = Double(max(heard.count, candidate.count))
        return max(0, 1 - Double(distance) / denominator)
    }

    private func levenshtein(_ left: [Character], _ right: [Character]) -> Int {
        var previous = Array(0...right.count)

        for (leftIndex, leftCharacter) in left.enumerated() {
            var current = [leftIndex + 1] + Array(repeating: 0, count: right.count)

            for (rightIndex, rightCharacter) in right.enumerated() {
                let substitution = previous[rightIndex] + (leftCharacter == rightCharacter ? 0 : 1)
                let insertion = current[rightIndex] + 1
                let deletion = previous[rightIndex + 1] + 1
                current[rightIndex + 1] = min(substitution, insertion, deletion)
            }

            previous = current
        }

        return previous[right.count]
    }

    private func phoneticCharacters(from characters: [Character]) -> [Character] {
        let mutable = NSMutableString(string: String(characters)) as CFMutableString
        CFStringTransform(mutable, nil, kCFStringTransformMandarinLatin, false)
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        return String(mutable).lowercased().filter { character in
            character.isLetter || character.isNumber
        }
    }
}

struct NormalizedScript {
    let characters: [Character]
    let originalOffsets: [Int]
    let endOffset: Int

    func normalizedOffset(forOriginalOffset originalOffset: Int) -> Int {
        guard !originalOffsets.isEmpty else { return 0 }

        if let index = originalOffsets.firstIndex(where: { $0 >= originalOffset }) {
            return index
        }

        return characters.count
    }

    func originalOffset(forNormalizedOffset normalizedOffset: Int) -> Int {
        guard !originalOffsets.isEmpty else { return 0 }
        guard normalizedOffset < originalOffsets.count else { return endOffset }

        let clamped = min(max(0, normalizedOffset), originalOffsets.count - 1)
        return originalOffsets[clamped]
    }
}

private func normalizeScript(_ text: String, endOffset: Int) -> NormalizedScript {
    var characters: [Character] = []
    var offsets: [Int] = []

    for (offset, character) in text.enumerated() {
        let lowercased = Character(character.lowercased())
        if lowercased.isLetter || lowercased.isNumber || lowercased.isChinese {
            characters.append(lowercased)
            offsets.append(offset)
        }
    }

    return NormalizedScript(characters: characters, originalOffsets: offsets, endOffset: endOffset)
}

private extension Character {
    var isChinese: Bool {
        unicodeScalars.allSatisfy { scalar in
            (0x4E00...0x9FFF).contains(Int(scalar.value))
        }
    }
}
