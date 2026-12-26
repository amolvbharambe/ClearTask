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
    let isAmoled: Bool
    let isDark: Bool

    static func resolve(theme: AppTheme, systemScheme: ColorScheme) -> ThemePalette {
        switch theme {
        case .amoled:
            return ThemePalette(
                background: Color.black,
                sidebarBackground: Color(red: 0.03, green: 0.03, blue: 0.04),
                cardBackground: Color(red: 0.06, green: 0.06, blue: 0.075),
                cardSubtle: Color(red: 0.10, green: 0.10, blue: 0.12),
                border: Color(red: 0.18, green: 0.18, blue: 0.21),
                primaryText: Color(red: 0.96, green: 0.96, blue: 0.97),
                secondaryText: Color(red: 0.68, green: 0.68, blue: 0.72),
                isAmoled: true,
                isDark: true
            )
        case .dark:
            return darkPalette
        case .light:
            return lightPalette
        case .system:
            return systemScheme == .dark ? darkPalette : lightPalette
        }
    }

    private static let darkPalette = ThemePalette(
        background: Color(red: 0.11, green: 0.11, blue: 0.13),
        sidebarBackground: Color(red: 0.13, green: 0.13, blue: 0.15),
        cardBackground: Color(red: 0.15, green: 0.15, blue: 0.18),
        cardSubtle: Color(red: 0.19, green: 0.19, blue: 0.22),
        border: Color.white.opacity(0.11),
        primaryText: Color.white.opacity(0.94),
        secondaryText: Color.white.opacity(0.66),
        isAmoled: false,
        isDark: true
    )

    private static let lightPalette = ThemePalette(
        background: Color(red: 0.96, green: 0.96, blue: 0.98),
        sidebarBackground: Color(red: 0.92, green: 0.93, blue: 0.96),
        cardBackground: Color.white,
        cardSubtle: Color(red: 0.95, green: 0.96, blue: 0.98),
        border: Color.black.opacity(0.09),
        primaryText: Color(red: 0.10, green: 0.11, blue: 0.14),
        secondaryText: Color(red: 0.36, green: 0.38, blue: 0.44),
        isAmoled: false,
        isDark: false
    )
}

extension AppTheme {
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark, .amoled: return .dark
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
            .interpolation(.high)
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
                    Text("Calibrating — collecting at least 2 live readings before drawing this chart...")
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
                Text("Last \(series.first?.values.count ?? 0) samples")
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
