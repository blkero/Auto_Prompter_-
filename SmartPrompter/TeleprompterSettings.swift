import Foundation

struct TeleprompterSettings: Codable, Equatable {
    var fontSize: Double = 42
    var lineSpacing: Double = 16
    var sidePadding: Double = 64
    var contentWidthRatio: Double = 0.72
    var focusPosition: Double = 0.5
    var scrollSpeed: Double = 1.0
    var spokenCharactersPerSecond: Double = 5.8
    var countdownSeconds = 0
    var mirrorText = false
    var voiceFollowEnabled = true
    var autoPauseOnSilence = true
    var highContrast = true

    init() {}

    enum CodingKeys: String, CodingKey {
        case fontSize
        case lineSpacing
        case sidePadding
        case contentWidthRatio
        case focusPosition
        case scrollSpeed
        case spokenCharactersPerSecond
        case countdownSeconds
        case mirrorText
        case voiceFollowEnabled
        case autoPauseOnSilence
        case highContrast
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        fontSize = try container.decodeIfPresent(Double.self, forKey: .fontSize) ?? 42
        lineSpacing = try container.decodeIfPresent(Double.self, forKey: .lineSpacing) ?? 16
        sidePadding = try container.decodeIfPresent(Double.self, forKey: .sidePadding) ?? 64
        contentWidthRatio = try container.decodeIfPresent(Double.self, forKey: .contentWidthRatio) ?? 0.72
        focusPosition = try container.decodeIfPresent(Double.self, forKey: .focusPosition) ?? 0.5
        scrollSpeed = try container.decodeIfPresent(Double.self, forKey: .scrollSpeed) ?? 1.0
        spokenCharactersPerSecond = try container.decodeIfPresent(Double.self, forKey: .spokenCharactersPerSecond) ?? 5.8
        countdownSeconds = try container.decodeIfPresent(Int.self, forKey: .countdownSeconds) ?? 0
        mirrorText = try container.decodeIfPresent(Bool.self, forKey: .mirrorText) ?? false
        voiceFollowEnabled = try container.decodeIfPresent(Bool.self, forKey: .voiceFollowEnabled) ?? true
        autoPauseOnSilence = try container.decodeIfPresent(Bool.self, forKey: .autoPauseOnSilence) ?? true
        highContrast = try container.decodeIfPresent(Bool.self, forKey: .highContrast) ?? true
    }
}

enum SettingsStore {
    private static let key = "teleprompter.settings.v1"

    static func load() -> TeleprompterSettings {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let settings = try? JSONDecoder().decode(TeleprompterSettings.self, from: data)
        else {
            return TeleprompterSettings()
        }

        return settings
    }

    static func save(_ settings: TeleprompterSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
