import Foundation

struct ScriptSegment: Identifiable, Equatable {
    let id: Int
    let text: String
    let startOffset: Int
    let endOffset: Int
}

enum ScriptSegmenter {
    static func segments(from script: String) -> [ScriptSegment] {
        var result: [ScriptSegment] = []
        var buffer = ""
        var segmentStart = 0
        var absoluteOffset = 0

        for character in script {
            if buffer.isEmpty {
                segmentStart = absoluteOffset
            }

            buffer.append(character)
            absoluteOffset += 1

            if character.isSentenceBoundary || buffer.count >= 34 {
                append(buffer, start: segmentStart, end: absoluteOffset, to: &result)
                buffer.removeAll(keepingCapacity: true)
            }
        }

        append(buffer, start: segmentStart, end: absoluteOffset, to: &result)
        return result
    }

    static func segmentIndex(for offset: Int, in segments: [ScriptSegment]) -> Int {
        guard !segments.isEmpty else { return 0 }

        if let index = segments.firstIndex(where: { offset >= $0.startOffset && offset < $0.endOffset }) {
            return index
        }

        return offset >= segments.last?.endOffset ?? 0 ? segments.count - 1 : 0
    }

    private static func append(
        _ rawText: String,
        start: Int,
        end: Int,
        to result: inout [ScriptSegment]
    ) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        result.append(
            ScriptSegment(
                id: result.count,
                text: trimmed,
                startOffset: start,
                endOffset: end
            )
        )
    }
}

private extension Character {
    var isSentenceBoundary: Bool {
        "。！？；\n.!?;".contains(self)
    }
}
