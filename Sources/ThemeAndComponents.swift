import AppKit
import SwiftUI

struct ThemePalette {
    let background: Color
    let sidebarBackground: Color
    let cardBackground: Color
    let cardSubtle: Color
    let border: Color
    let primaryText: Color
    let secondaryText: Color
    let accent: Color
    let isAmoled: Bool
    let isDark: Bool
    // Raw sRGB values for live pickers & contrast checks
    let rawBackground: RGBColor
    let rawSidebarBackground: RGBColor
    let rawCardBackground: RGBColor
    let rawCardSubtle: RGBColor
    let rawBorder: RGBColor
    let rawPrimaryText: RGBColor
    let rawSecondaryText: RGBColor
    let rawAccent: RGBColor

    init(
        background: RGBColor,
        sidebarBackground: RGBColor,
        cardBackground: RGBColor,
        cardSubtle: RGBColor,
        border: RGBColor,
        primaryText: RGBColor,
        secondaryText: RGBColor,
        accent: RGBColor = ThemeMath.parseHex("#2563EB")!,
        isAmoled: Bool,
        isDark: Bool
    ) {
        self.rawBackground = background
        self.rawSidebarBackground = sidebarBackground
        self.rawCardBackground = cardBackground
        self.rawCardSubtle = cardSubtle
        self.rawBorder = border
        self.rawPrimaryText = primaryText
        self.rawSecondaryText = secondaryText
        self.rawAccent = accent
        self.background = Color(red: background.r, green: background.g, blue: background.b)
        self.sidebarBackground = Color(red: sidebarBackground.r, green: sidebarBackground.g, blue: sidebarBackground.b)
        self.cardBackground = Color(red: cardBackground.r, green: cardBackground.g, blue: cardBackground.b)
        self.cardSubtle = Color(red: cardSubtle.r, green: cardSubtle.g, blue: cardSubtle.b)
        self.border = Color(red: border.r, green: border.g, blue: border.b)
        self.primaryText = Color(red: primaryText.r, green: primaryText.g, blue: primaryText.b)
        self.secondaryText = Color(red: secondaryText.r, green: secondaryText.g, blue: secondaryText.b)
        self.accent = Color(red: accent.r, green: accent.g, blue: accent.b)
        self.isAmoled = isAmoled
        self.isDark = isDark
    }

    static func resolve(
        theme: AppTheme,
        systemScheme: ColorScheme,
        accentPreset: AccentPreset = .blue,
        useCustomPalette: Bool = false,
        custom: CustomPaletteConfig = .empty
    ) -> ThemePalette {
        let base: ThemePalette
        switch theme {
        case .amoled:
            base = amoledPalette
        case .dark:
            base = darkPalette
        case .light:
            base = lightPalette
        case .ocean:
            base = oceanPalette
        case .forest:
            base = forestPalette
        case .nord:
            base = nordPalette
        case .warmPaper:
            base = warmPaperPalette
        case .plum:
            base = plumPalette
        case .highContrast:
            base = highContrastPalette
        case .system:
            base = systemScheme == .dark ? darkPalette : lightPalette
        }

        let resolvedAccent: RGBColor
        if accentPreset == .custom, let hex = custom.accentHex, let parsed = ThemeMath.parseHex(hex) {
            resolvedAccent = parsed
        } else {
            resolvedAccent = ThemeMath.parseHex(accentPreset.hex) ?? base.rawAccent
        }

        guard useCustomPalette else {
            return ThemePalette(
                background: base.rawBackground,
                sidebarBackground: base.rawSidebarBackground,
                cardBackground: base.rawCardBackground,
                cardSubtle: base.rawCardSubtle,
                border: base.rawBorder,
                primaryText: base.rawPrimaryText,
                secondaryText: base.rawSecondaryText,
                accent: resolvedAccent,
                isAmoled: base.isAmoled,
                isDark: base.isDark
            )
        }

        let bg = custom.backgroundHex.flatMap(ThemeMath.parseHex) ?? base.rawBackground
        let sb = custom.sidebarBackgroundHex.flatMap(ThemeMath.parseHex) ?? base.rawSidebarBackground
        let card = custom.cardBackgroundHex.flatMap(ThemeMath.parseHex) ?? base.rawCardBackground
        let subtle = custom.cardSubtleHex.flatMap(ThemeMath.parseHex) ?? base.rawCardSubtle
        let brd = custom.borderHex.flatMap(ThemeMath.parseHex) ?? base.rawBorder
        let txt1 = custom.primaryTextHex.flatMap(ThemeMath.parseHex) ?? base.rawPrimaryText
        let txt2 = custom.secondaryTextHex.flatMap(ThemeMath.parseHex) ?? base.rawSecondaryText
        let acc = custom.accentHex.flatMap(ThemeMath.parseHex) ?? resolvedAccent
        let darkFlag = ThemeMath.isDarkColor(bg)
        let amoledFlag = bg.r < 0.01 && bg.g < 0.01 && bg.b < 0.01

        return ThemePalette(
            background: bg,
            sidebarBackground: sb,
            cardBackground: card,
            cardSubtle: subtle,
            border: brd,
            primaryText: txt1,
            secondaryText: txt2,
            accent: acc,
            isAmoled: amoledFlag,
            isDark: darkFlag
        )
    }

    static func color(from rgb: RGBColor) -> Color {
        Color(red: rgb.r, green: rgb.g, blue: rgb.b)
    }

    static func rgb(from color: Color) -> RGBColor? {
        guard let ns = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        return RGBColor(r: Double(ns.redComponent), g: Double(ns.greenComponent), b: Double(ns.blueComponent))
    }

    private static let amoledPalette = ThemePalette(
        background: RGBColor(r: 0.0, g: 0.0, b: 0.0),
        sidebarBackground: RGBColor(r: 0.03, g: 0.03, b: 0.04),
        cardBackground: RGBColor(r: 0.06, g: 0.06, b: 0.075),
        cardSubtle: RGBColor(r: 0.10, g: 0.10, b: 0.12),
        border: RGBColor(r: 0.18, g: 0.18, b: 0.21),
        primaryText: RGBColor(r: 0.96, g: 0.96, b: 0.97),
        secondaryText: RGBColor(r: 0.68, g: 0.68, b: 0.72),
        isAmoled: true,
        isDark: true
    )

    private static let darkPalette = ThemePalette(
        background: RGBColor(r: 0.11, g: 0.11, b: 0.13),
        sidebarBackground: RGBColor(r: 0.13, g: 0.13, b: 0.15),
        cardBackground: RGBColor(r: 0.15, g: 0.15, b: 0.18),
        cardSubtle: RGBColor(r: 0.19, g: 0.19, b: 0.22),
        border: RGBColor(r: 0.28, g: 0.28, b: 0.32),
        primaryText: RGBColor(r: 0.94, g: 0.94, b: 0.96),
        secondaryText: RGBColor(r: 0.66, g: 0.66, b: 0.70),
        isAmoled: false,
        isDark: true
    )

    private static let lightPalette = ThemePalette(
        background: RGBColor(r: 0.96, g: 0.96, b: 0.98),
        sidebarBackground: RGBColor(r: 0.92, g: 0.93, b: 0.96),
        cardBackground: RGBColor(r: 1.0, g: 1.0, b: 1.0),
        cardSubtle: RGBColor(r: 0.94, g: 0.95, b: 0.97),
        border: RGBColor(r: 0.85, g: 0.86, b: 0.89),
        primaryText: RGBColor(r: 0.10, g: 0.11, b: 0.14),
        secondaryText: RGBColor(r: 0.36, g: 0.38, b: 0.44),
        isAmoled: false,
        isDark: false
    )

    private static let oceanPalette = ThemePalette(
        background: RGBColor(r: 0.03, g: 0.07, b: 0.13),
        sidebarBackground: RGBColor(r: 0.04, g: 0.09, b: 0.16),
        cardBackground: RGBColor(r: 0.07, g: 0.13, b: 0.22),
        cardSubtle: RGBColor(r: 0.10, g: 0.18, b: 0.29),
        border: RGBColor(r: 0.17, g: 0.29, b: 0.43),
        primaryText: RGBColor(r: 0.91, g: 0.95, b: 0.99),
        secondaryText: RGBColor(r: 0.60, g: 0.73, b: 0.86),
        accent: RGBColor(r: 0.08, g: 0.72, b: 0.68),
        isAmoled: false,
        isDark: true
    )

    private static let forestPalette = ThemePalette(
        background: RGBColor(r: 0.04, g: 0.09, b: 0.07),
        sidebarBackground: RGBColor(r: 0.06, g: 0.11, b: 0.09),
        cardBackground: RGBColor(r: 0.08, g: 0.15, b: 0.12),
        cardSubtle: RGBColor(r: 0.12, g: 0.20, b: 0.16),
        border: RGBColor(r: 0.20, g: 0.31, b: 0.26),
        primaryText: RGBColor(r: 0.91, g: 0.97, b: 0.93),
        secondaryText: RGBColor(r: 0.60, g: 0.76, b: 0.68),
        accent: RGBColor(r: 0.14, g: 0.72, b: 0.44),
        isAmoled: false,
        isDark: true
    )

    private static let nordPalette = ThemePalette(
        background: RGBColor(r: 0.14, g: 0.16, b: 0.20),
        sidebarBackground: RGBColor(r: 0.18, g: 0.20, b: 0.25),
        cardBackground: RGBColor(r: 0.21, g: 0.24, b: 0.29),
        cardSubtle: RGBColor(r: 0.26, g: 0.30, b: 0.36),
        border: RGBColor(r: 0.32, g: 0.37, b: 0.44),
        primaryText: RGBColor(r: 0.93, g: 0.94, b: 0.96),
        secondaryText: RGBColor(r: 0.72, g: 0.76, b: 0.84),
        accent: RGBColor(r: 0.53, g: 0.75, b: 0.82),
        isAmoled: false,
        isDark: true
    )

    private static let warmPaperPalette = ThemePalette(
        background: RGBColor(r: 0.97, g: 0.95, b: 0.91),
        sidebarBackground: RGBColor(r: 0.93, g: 0.90, b: 0.84),
        cardBackground: RGBColor(r: 1.0, g: 0.99, b: 0.96),
        cardSubtle: RGBColor(r: 0.95, g: 0.92, b: 0.87),
        border: RGBColor(r: 0.83, g: 0.79, b: 0.72),
        primaryText: RGBColor(r: 0.17, g: 0.14, b: 0.12),
        secondaryText: RGBColor(r: 0.44, g: 0.39, b: 0.34),
        accent: RGBColor(r: 0.78, g: 0.43, b: 0.10),
        isAmoled: false,
        isDark: false
    )

    private static let plumPalette = ThemePalette(
        background: RGBColor(r: 0.08, g: 0.05, b: 0.11),
        sidebarBackground: RGBColor(r: 0.11, g: 0.07, b: 0.15),
        cardBackground: RGBColor(r: 0.14, g: 0.09, b: 0.19),
        cardSubtle: RGBColor(r: 0.19, g: 0.13, b: 0.25),
        border: RGBColor(r: 0.30, g: 0.22, b: 0.38),
        primaryText: RGBColor(r: 0.96, g: 0.92, b: 0.98),
        secondaryText: RGBColor(r: 0.74, g: 0.65, b: 0.82),
        accent: RGBColor(r: 0.66, g: 0.33, b: 0.97),
        isAmoled: false,
        isDark: true
    )

    private static let highContrastPalette = ThemePalette(
        background: RGBColor(r: 0.0, g: 0.0, b: 0.0),
        sidebarBackground: RGBColor(r: 0.0, g: 0.0, b: 0.0),
        cardBackground: RGBColor(r: 0.05, g: 0.05, b: 0.05),
        cardSubtle: RGBColor(r: 0.12, g: 0.12, b: 0.12),
        border: RGBColor(r: 0.85, g: 0.85, b: 0.85),
        primaryText: RGBColor(r: 1.0, g: 1.0, b: 1.0),
        secondaryText: RGBColor(r: 0.88, g: 0.88, b: 0.88),
        accent: RGBColor(r: 0.25, g: 0.65, b: 1.0),
        isAmoled: true,
        isDark: true
    )
}

extension AppTheme {
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light, .warmPaper: return .light
        case .dark, .amoled, .ocean, .forest, .nord, .plum, .highContrast: return .dark
        }
    }

    var swatchRGB: RGBColor {
        switch self {
        case .system: return RGBColor(r: 0.32, g: 0.48, b: 0.78)
        case .light: return RGBColor(r: 0.96, g: 0.96, b: 0.98)
        case .dark: return RGBColor(r: 0.14, g: 0.14, b: 0.17)
        case .amoled: return RGBColor(r: 0.0, g: 0.0, b: 0.0)
        case .ocean: return RGBColor(r: 0.04, g: 0.18, b: 0.30)
        case .forest: return RGBColor(r: 0.06, g: 0.24, b: 0.16)
        case .nord: return RGBColor(r: 0.25, g: 0.31, b: 0.39)
        case .warmPaper: return RGBColor(r: 0.95, g: 0.90, b: 0.80)
        case .plum: return RGBColor(r: 0.24, g: 0.12, b: 0.33)
        case .highContrast: return RGBColor(r: 0.02, g: 0.02, b: 0.02)
        }
    }
}

extension HealthLevel {
    var color: Color {
        switch self {
        case .calm: return Color(red: 0.16, green: 0.72, blue: 0.42)
        case .busy: return Color(red: 0.93, green: 0.58, blue: 0.10)
        case .heavy: return Color(red: 0.90, green: 0.24, blue: 0.24)
        }
    }

    var symbol: String {
        switch self {
        case .calm: return "checkmark.circle.fill"
        case .busy: return "exclamationmark.triangle.fill"
        case .heavy: return "flame.fill"
        }
    }
}

enum ByteFormatter {
    static func formatBytes(_ bytes: UInt64, mode: MemoryUnitMode = .auto) -> String {
        let b = Double(bytes)
        let mb = b / 1_048_576.0
        let gb = b / 1_073_741_824.0
        switch mode {
        case .gigabytes:
            return String(format: "%.2f GB", gb)
        case .megabytes:
            return String(format: "%.0f MB", mb)
        case .auto:
            if gb >= 1.0 {
                return String(format: gb >= 10 ? "%.1f GB" : "%.2f GB", gb)
            } else if mb >= 1.0 {
                return String(format: "%.0f MB", mb)
            } else if b >= 1024.0 {
                return String(format: "%.0f KB", b / 1024.0)
            } else {
                return "0 MB"
            }
        }
    }

    static func formatRate(_ bytesPerSec: Double) -> String {
        if bytesPerSec >= 1_048_576.0 {
            return String(format: "%.1f MB/s", bytesPerSec / 1_048_576.0)
        } else if bytesPerSec >= 1024.0 {
            return String(format: "%.0f KB/s", bytesPerSec / 1024.0)
        } else {
            return "0 KB/s"
        }
    }

    static func formatDiskGB(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_000_000_000.0
        if gb >= 1000 {
            return String(format: "%.2f TB", gb / 1000.0)
        }
        return String(format: gb >= 100 ? "%.0f GB" : "%.1f GB", gb)
    }
}

enum DurationFormatter {
    static func format(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let mins = (total % 3600) / 60
        if days > 0 {
            return "\(days)d \(hours)h \(mins)m"
        } else if hours > 0 {
            return "\(hours)h \(mins)m"
        } else {
            return "\(mins)m"
        }
    }
}

// MARK: - Plain-English ? Help Button & Popover

struct HelpButton: View {
    let topicID: String
    var size: CGFloat = 16
    @State private var isPresented = false

    private var topic: HelpTopic {
        HelpCatalog.topic(for: topicID)
    }

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Image(systemName: topic.isRisky ? "questionmark.circle.fill" : "questionmark.circle")
                .font(.system(size: size, weight: .medium))
                .foregroundColor(topic.isRisky ? Color.red.opacity(0.9) : Color.secondary)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("Help: \(topic.title)")
        .accessibilityLabel("Help about \(topic.title)")
        .accessibilityHint("Opens plain-English explanation")
        .popover(isPresented: $isPresented, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: topic.isRisky ? "exclamationmark.shield.fill" : "questionmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(topic.isRisky ? .red : .accentColor)
                    Text(topic.title)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }

                Divider()

                helpBlock(label: "WHAT IT IS", text: topic.what, accent: .primary)
                helpBlock(label: "WHY IT MATTERS", text: topic.why, accent: .accentColor)
                helpBlock(label: "HOW TO USE IT", text: topic.how, accent: .green)

                if topic.isRisky {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("RISK & SAFETY DETAILS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.red)
                        Text(topic.extra)
                            .font(.callout)
                            .foregroundColor(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.11))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.red.opacity(0.35), lineWidth: 1)
                    )
                    .cornerRadius(8)
                } else {
                    helpBlock(label: "GOOD TO KNOW", text: topic.extra, accent: .secondary)
                }
            }
            .padding(14)
            .frame(width: 340, alignment: .leading)
        }
    }

    @ViewBuilder
    private func helpBlock(label: String, text: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(accent)
            Text(text)
                .font(.callout)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Shared Cards & Badges

struct ClearCard<Content: View>: View {
    let palette: ThemePalette
    let padding: CGFloat
    @ViewBuilder let content: () -> Content

    init(palette: ThemePalette, padding: CGFloat = 14, @ViewBuilder content: @escaping () -> Content) {
        self.palette = palette
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .background(palette.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(palette.border, lineWidth: 1)
            )
            .cornerRadius(12)
    }
}

struct StatusBadge: View {
    let level: HealthLevel
    var customText: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: level.symbol)
                .font(.system(size: 11, weight: .semibold))
            Text(customText ?? level.rawValue)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundColor(level.color)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(level.color.opacity(0.14))
        .cornerRadius(999)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(customText ?? "Status \(level.rawValue)")
    }
}

struct SectionHeaderRow: View {
    let title: String
    let subtitle: String?
    let helpKey: String
    let palette: ThemePalette

    init(_ title: String, subtitle: String? = nil, helpKey: String, palette: ThemePalette) {
        self.title = title
        self.subtitle = subtitle
        self.helpKey = helpKey
        self.palette = palette
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(palette.primaryText)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                }
            }
            HelpButton(topicID: helpKey, size: 15)
            Spacer()
        }
    }
}

struct MetricCard: View {
    let title: String
    let technicalSubtitle: String
    let value: String
    let detail: String
    let progress: Double
    let level: HealthLevel
    let icon: String
    let helpKey: String
    let showTechnical: Bool
    let lowPower: Bool
    let palette: ThemePalette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(level.color)
                        .frame(width: 28, height: 28)
                        .background(level.color.opacity(0.14))
                        .cornerRadius(8)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(palette.primaryText)
                            .lineLimit(1)
                        if showTechnical {
                            Text(technicalSubtitle)
                                .font(.caption2)
                                .foregroundColor(palette.secondaryText)
                        }
                    }

                    Spacer()
                    HelpButton(topicID: helpKey, size: 14)
                }

                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(palette.cardSubtle)
                        Capsule()
                            .fill(level.color)
                            .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(max(0, min(1, progress))))))
                            .animation((lowPower || reduceMotion) ? nil : .easeInOut(duration: 0.35), value: progress)
                    }
                }
                .frame(height: 6)

                Text(detail)
                    .font(.caption)
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(2)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title), \(value), \(detail)")
    }
}

struct AppIconThumbnail: View {
    let bundleURL: URL?
    let category: ProcessCategory
    var size: CGFloat = 26

    var body: some View {
        Image(nsImage: AppIconCache.shared.icon(for: bundleURL, category: category))
            .resizable()
            .interpolation(.medium)
            .frame(width: size, height: size)
            .cornerRadius(6)
    }
}

// MARK: - Pure SwiftUI Canvas Charts

struct SeriesData {
    let name: String
    let values: [Double]
    let color: Color
}

struct LiveLineChart: View {
    let series: [SeriesData]
    let maxValue: Double?
    let unitSuffix: String
    let lowPower: Bool
    let palette: ThemePalette
    var height: CGFloat = 150
    var emptyHint: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var effectiveMax: Double {
        if let fixed = maxValue, fixed > 0 { return fixed }
        let peak = series.flatMap { $0.values }.max() ?? 10
        return max(10, peak * 1.15)
    }

    private var hasEnoughSamples: Bool {
        series.contains { $0.values.count >= 2 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !hasEnoughSamples {
                HStack(spacing: 8) {
                    Image(systemName: "waveform.path.ecg")
                        .foregroundColor(palette.secondaryText)
                    Text(emptyHint ?? "Calibrating — collecting at least 2 live readings before drawing this chart...")
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                    Spacer()
                    HelpButton(topicID: "charts.calibrating", size: 12)
                }
                .padding(.horizontal, 12)
                .frame(height: height)
                .frame(maxWidth: .infinity)
                .background(palette.cardSubtle.opacity(0.6))
                .cornerRadius(8)
            } else {
                GeometryReader { geo in
                    let maxY = effectiveMax
                    ZStack(alignment: .topLeading) {
                        Canvas { context, size in
                            guard size.width > 4, size.height > 4 else { return }

                            // Subtle horizontal gridlines
                            for step in [0.0, 0.25, 0.5, 0.75, 1.0] {
                                let y = size.height * CGFloat(1.0 - step)
                                var grid = Path()
                                grid.move(to: CGPoint(x: 0, y: y))
                                grid.addLine(to: CGPoint(x: size.width, y: y))
                                context.stroke(grid, with: .color(palette.border), lineWidth: 0.75)
                            }

                            for s in series {
                                guard s.values.count >= 2 else { continue }
                                let count = s.values.count
                                let stepX = size.width / CGFloat(max(1, count - 1))

                                var linePath = Path()
                                var fillPath = Path()

                                for (idx, val) in s.values.enumerated() {
                                    let clamped = max(0, min(maxY, val))
                                    let x = CGFloat(idx) * stepX
                                    let y = size.height * CGFloat(1.0 - (clamped / maxY))
                                    let pt = CGPoint(x: x, y: y)
                                    if idx == 0 {
                                        linePath.move(to: pt)
                                        fillPath.move(to: CGPoint(x: x, y: size.height))
                                        fillPath.addLine(to: pt)
                                    } else {
                                        linePath.addLine(to: pt)
                                        fillPath.addLine(to: pt)
                                    }
                                }

                                if !(lowPower || reduceMotion) {
                                    fillPath.addLine(to: CGPoint(x: CGFloat(count - 1) * stepX, y: size.height))
                                    fillPath.closeSubpath()
                                    context.fill(fillPath, with: .color(s.color.opacity(palette.isAmoled ? 0.16 : 0.12)))
                                }

                                context.stroke(
                                    linePath,
                                    with: .color(s.color),
                                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                                )
                            }
                        }

                        // Top scale label
                        Text(String(format: "%.0f%@", maxY, unitSuffix))
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(palette.secondaryText)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(palette.cardBackground.opacity(0.85))
                            .cornerRadius(4)
                    }
                }
                .frame(height: height)
            }

            HStack(spacing: 14) {
                ForEach(series, id: \.name) { s in
                    let latest = s.values.last ?? 0
                    HStack(spacing: 6) {
                        Circle()
                            .fill(s.color)
                            .frame(width: 8, height: 8)
                        Text(hasEnoughSamples
                             ? "\(s.name): \(String(format: "%.1f", latest))\(unitSuffix)"
                             : "\(s.name): —")
                            .font(.caption)
                            .foregroundColor(palette.secondaryText)
                    }
                }
                Spacer()
                let sampleCount = series.first?.values.count ?? 0
                Text("Last \(sampleCount) \(sampleCount == 1 ? "sample" : "samples")")
                    .font(.caption2)
                    .foregroundColor(palette.secondaryText)
            }
        }
    }
}

struct MemoryBreakdownBar: View {
    let active: UInt64
    let wired: UInt64
    let compressed: UInt64
    let total: UInt64
    let unitMode: MemoryUnitMode
    let palette: ThemePalette

    private func frac(_ value: UInt64) -> CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(min(1.0, Double(value) / Double(total)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                HStack(spacing: 1) {
                    Rectangle().fill(Color.blue).frame(width: max(0, geo.size.width * frac(active)))
                    Rectangle().fill(Color.orange).frame(width: max(0, geo.size.width * frac(wired)))
                    Rectangle().fill(Color.purple).frame(width: max(0, geo.size.width * frac(compressed)))
                    Spacer(minLength: 0)
                }
                .background(palette.cardSubtle)
                .cornerRadius(6)
            }
            .frame(height: 14)

            HStack(spacing: 16) {
                legendItem(color: .blue, label: "Active", value: ByteFormatter.formatBytes(active, mode: unitMode))
                legendItem(color: .orange, label: "System Wired", value: ByteFormatter.formatBytes(wired, mode: unitMode))
                legendItem(color: .purple, label: "Compressed", value: ByteFormatter.formatBytes(compressed, mode: unitMode))
                let freeBytes = UInt64(max(0.0, Double(total) - Double(active) - Double(wired) - Double(compressed)))
                legendItem(color: palette.secondaryText.opacity(0.4), label: "Available", value: ByteFormatter.formatBytes(freeBytes, mode: unitMode))
            }
        }
    }

    @ViewBuilder
    private func legendItem(color: Color, label: String, value: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(width: 10, height: 10)
            Text("\(label): \(value)")
                .font(.caption)
                .foregroundColor(palette.secondaryText)
        }
    }
}
