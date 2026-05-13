import Foundation

struct ScriptDocument: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var content: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        content: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

enum ScriptDocumentStore {
    static let maximumDocumentCount = 100

    private static let documentsKey = "script.documents.v1"
    private static let activeDocumentIDKey = "script.activeDocumentID.v1"

    static let sampleScript = """
    各位好，欢迎来到今天的产品介绍。
    这是一款面向 iPhone 和 iPad 的智能提词器，它会跟随朗读节奏移动播放头，并高亮当前正在阅读的内容。
    第一阶段我们先验证核心体验：文稿清晰可读，播放控制稳定，语音跟随接口可以随时替换为自研小模型。
    后续我们会把普通话语音蒸馏成轻量模型，让它不必完整转写，只需要判断大概读到哪里。
    """

    static func loadDocuments() -> [ScriptDocument] {
        guard
            let data = UserDefaults.standard.data(forKey: documentsKey),
            let documents = try? JSONDecoder().decode([ScriptDocument].self, from: data),
            !documents.isEmpty
        else {
            return [defaultDocument()]
        }

        return capped(documents)
    }

    static func saveDocuments(_ documents: [ScriptDocument]) {
        guard let data = try? JSONEncoder().encode(capped(documents)) else { return }
        UserDefaults.standard.set(data, forKey: documentsKey)
    }

    static func loadActiveDocumentID() -> UUID? {
        guard let rawValue = UserDefaults.standard.string(forKey: activeDocumentIDKey) else { return nil }
        return UUID(uuidString: rawValue)
    }

    static func saveActiveDocumentID(_ id: UUID) {
        UserDefaults.standard.set(id.uuidString, forKey: activeDocumentIDKey)
    }

    static func defaultDocument() -> ScriptDocument {
        ScriptDocument(
            title: "产品介绍",
            content: sampleScript.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    static func title(for content: String) -> String {
        let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedContent.isEmpty else { return "未命名文稿" }

        let firstLine = trimmedContent
            .components(separatedBy: .newlines)
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? trimmedContent

        let punctuation = CharacterSet(charactersIn: "，。！？、；：,.!?;:")
        let cleanedTitle = firstLine
            .trimmingCharacters(in: punctuation.union(.whitespacesAndNewlines))

        guard !cleanedTitle.isEmpty else { return "未命名文稿" }
        return String(cleanedTitle.prefix(24))
    }

    private static func capped(_ documents: [ScriptDocument]) -> [ScriptDocument] {
        Array(documents
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(maximumDocumentCount))
    }
}
