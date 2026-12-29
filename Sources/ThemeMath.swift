import Foundation

struct RGBColor: Equatable, Codable {
    let r: Double // 0...1
    let g: Double // 0...1
    let b: Double // 0...1
}

struct CustomPaletteConfig: Codable, Equatable {
    var backgroundHex: String?
    var sidebarBackgroundHex: String?
    var cardBackgroundHex: String?
    var cardSubtleHex: String?
    var borderHex: String?
    var primaryTextHex: String?
    var secondaryTextHex: String?
    var accentHex: String?

    static let empty = CustomPaletteConfig()

    func encode() -> Data? {
        try? JSONEncoder().encode(self)
    }

    static func decode(from data: Data?) -> CustomPaletteConfig {
        guard let data = data,
              let decoded = try? JSONDecoder().decode(CustomPaletteConfig.self, from: data) else {
            return .empty
        }
        return decoded
    }
}

enum ThemeMath {
    /// Parses `#RRGGBB` or `RRGGBB` into normalized sRGB components (`0...1`).
    static func parseHex(_ raw: String) -> RGBColor? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            return nil
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return RGBColor(r: r, g: g, b: b)
    }

    /// Formats normalized sRGB components (`0...1`) into uppercase `#RRGGBB`.
    static func formatHex(_ color: RGBColor) -> String {
        let r = max(0, min(255, Int((color.r * 255.0).rounded())))
        let g = max(0, min(255, Int((color.g * 255.0).rounded())))
        let b = max(0, min(255, Int((color.b * 255.0).rounded())))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    /// WCAG 2.1 relative luminance for sRGB.
    static func relativeLuminance(_ color: RGBColor) -> Double {
        func linear(_ c: Double) -> Double {
            let clamped = max(0, min(1, c))
            return clamped <= 0.03928 ? clamped / 12.92 : pow((clamped + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.r) + 0.7152 * linear(color.g) + 0.0722 * linear(color.b)
    }

    /// WCAG 2.1 contrast ratio (`1.0` to `21.0`).
    static func contrastRatio(_ a: RGBColor, _ b: RGBColor) -> Double {
        let la = relativeLuminance(a)
        let lb = relativeLuminance(b)
        let lighter = max(la, lb)
        let darker = min(la, lb)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Returns true if contrast ratio meets `minRatio` (defaults to `4.5` for normal body text).
    static func isReadableContrast(_ fg: RGBColor, on bg: RGBColor, minRatio: Double = 4.5) -> Bool {
        contrastRatio(fg, bg) >= minRatio
    }

    /// Simple dark-surface heuristic used to decide preferred macOS chrome appearance.
    static func isDarkColor(_ color: RGBColor) -> Bool {
        relativeLuminance(color) < 0.35
    }

    static func upsertPreset(
        _ preset: SavedPalettePreset,
        into list: [SavedPalettePreset],
        maxCount: Int = 10
    ) -> [SavedPalettePreset] {
        let trimmed = preset.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return list }
        let normalized = SavedPalettePreset(name: trimmed, config: preset.config)
        var updated = list.filter { $0.name.lowercased() != trimmed.lowercased() }
        updated.insert(normalized, at: 0)
        if updated.count > maxCount {
            updated.removeLast(updated.count - maxCount)
        }
        return updated
    }

    static func removePreset(named name: String, from list: [SavedPalettePreset]) -> [SavedPalettePreset] {
        list.filter { $0.name.lowercased() != name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    }

    static func encodePresets(_ list: [SavedPalettePreset]) -> Data? {
        try? JSONEncoder().encode(list)
    }

    static func decodePresets(from data: Data?) -> [SavedPalettePreset] {
        guard let data = data,
              let decoded = try? JSONDecoder().decode([SavedPalettePreset].self, from: data) else {
            return []
        }
        return decoded
    }

    static func encodeSinglePreset(_ preset: SavedPalettePreset) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(preset)
    }

    static func decodeSinglePreset(from data: Data?) -> SavedPalettePreset? {
        guard let data = data,
              let decoded = try? JSONDecoder().decode(SavedPalettePreset.self, from: data),
              !decoded.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return decoded
    }

    /// Sanitizes a preset name for safe use inside a single filename component.
    static func safeFilenameComponent(_ raw: String, fallback: String = "Custom", maxLength: Int = 48) -> String {
        let disallowed = CharacterSet(charactersIn: "/\\:*?\"<>|")
            .union(.controlCharacters)
            .union(.whitespacesAndNewlines)
        var cleaned = raw.unicodeScalars
            .map { disallowed.contains($0) ? "_" : String($0) }
            .joined()
        while cleaned.contains("__") {
            cleaned = cleaned.replacingOccurrences(of: "__", with: "_")
        }
        cleaned = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "._"))
        if cleaned.count > maxLength {
            cleaned = String(cleaned.prefix(maxLength)).trimmingCharacters(in: CharacterSet(charactersIn: "._"))
        }
        return cleaned.isEmpty ? fallback : cleaned
    }
}

struct SavedPalettePreset: Codable, Equatable, Identifiable {
    var id: String { name.lowercased() }
    let name: String
    let config: CustomPaletteConfig
}
