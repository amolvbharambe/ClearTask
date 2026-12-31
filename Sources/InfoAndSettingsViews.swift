import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    let monitor: SystemMonitor
    @ObservedObject var status: MonitorStatusState
    @ObservedObject var settings: AppSettings
    let palette: ThemePalette
    let onMenuBarToggle: (Bool) -> Void
    let onOpenTab: (SidebarTab) -> Void

    @State private var showResetConfirm = false
    @State private var showCustomPaletteEditor = false
    @State private var newPresetName = ""
    @State private var paletteMessage = ""
    @State private var paletteMessageIsError = false
    @State private var loginStatus = LoginItemHelper.currentStatus()
    @State private var loginMessage = ""
    @State private var loginMessageIsError = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    SectionHeaderRow(
                        "Settings & Preferences",
                        subtitle: "All changes apply immediately and save privately on this Mac.",
                        helpKey: "nav.settings",
                        palette: palette
                    )
                    Button("Open End-User Guide") {
                        onOpenTab(.guide)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                // Appearance / Themes & Custom Palette
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeaderRow(
                            "Appearance, Quick-Select Themes & Custom Palette",
                            subtitle: "Includes AMOLED True Black (#000000), 10 quick presets, 8 accent colors, and full custom color editing.",
                            helpKey: "setting.custom_palette",
                            palette: palette
                        )
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 138), spacing: 8)], spacing: 8) {
                            ForEach(AppTheme.allCases) { theme in
                                Button {
                                    settings.theme = theme
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(ThemePalette.color(from: theme.swatchRGB))
                                            .frame(width: 13, height: 13)
                                            .overlay(Circle().stroke(palette.border, lineWidth: 1))
                                        Text(theme.rawValue)
                                            .font(.system(size: 12, weight: settings.theme == theme ? .semibold : .regular))
                                            .foregroundColor(palette.primaryText)
                                            .lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(settings.theme == theme ? palette.accent.opacity(0.22) : palette.cardSubtle)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(settings.theme == theme ? palette.accent : palette.border, lineWidth: 1)
                                    )
                                    .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // Quick-Select Accent Swatches + Custom Accent
                        HStack(spacing: 10) {
                            Text("Accent:")
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            ForEach(AccentPreset.allCases.filter { $0 != .custom }) { preset in
                                let rgb = ThemeMath.parseHex(preset.hex) ?? RGBColor(r: 0.15, g: 0.39, b: 0.92)
                                Button {
                                    settings.accentPreset = preset
                                    var updated = settings.customPalette
                                    updated.accentHex = preset.hex
                                    settings.customPalette = updated
                                } label: {
                                    Circle()
                                        .fill(ThemePalette.color(from: rgb))
                                        .frame(width: 20, height: 20)
                                        .overlay(
                                            Circle()
                                                .stroke(settings.accentPreset == preset ? palette.primaryText : Color.clear, lineWidth: 2)
                                                .padding(-2)
                                        )
                                }
                                .buttonStyle(.plain)
                                .help("Accent: \(preset.rawValue)")
                                .accessibilityLabel("Accent color \(preset.rawValue)")
                            }
                            ColorPicker(
                                "Custom",
                                selection: Binding(
                                    get: { palette.accent },
                                    set: { newColor in
                                        if let rgb = ThemePalette.rgb(from: newColor) {
                                            var updated = settings.customPalette
                                            updated.accentHex = ThemeMath.formatHex(rgb)
                                            settings.customPalette = updated
                                            settings.accentPreset = .custom
                                        }
                                    }
                                ),
                                supportsOpacity: false
                            )
                            .labelsHidden()
                            .help("Pick any custom accent color")
                            Spacer()
                        }

                        DisclosureGroup("Customize Full Color Palette", isExpanded: $showCustomPaletteEditor) {
                            VStack(alignment: .leading, spacing: 10) {
                                let ratio = ThemeMath.contrastRatio(palette.rawPrimaryText, palette.rawCardBackground)
                                let readable = ratio >= 4.5
                                HStack(spacing: 12) {
                                    Toggle("Enable custom palette overrides", isOn: $settings.useCustomPalette)
                                        .toggleStyle(.checkbox)
                                    Text(String(format: readable ? "Contrast OK (%.1f:1)" : "Low contrast warning (%.1f:1)", ratio))
                                        .font(.caption2)
                                        .fontWeight(.semibold)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background((readable ? Color.green : Color.red).opacity(0.14))
                                        .foregroundColor(readable ? .green : .red)
                                        .cornerRadius(6)
                                    Spacer()
                                }

                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                    paletteColorPicker("Window Background", current: palette.rawBackground) { hex in
                                        var c = settings.customPalette; c.backgroundHex = hex; settings.customPalette = c; settings.useCustomPalette = true
                                    }
                                    paletteColorPicker("Sidebar Background", current: palette.rawSidebarBackground) { hex in
                                        var c = settings.customPalette; c.sidebarBackgroundHex = hex; settings.customPalette = c; settings.useCustomPalette = true
                                    }
                                    paletteColorPicker("Card Background", current: palette.rawCardBackground) { hex in
                                        var c = settings.customPalette; c.cardBackgroundHex = hex; settings.customPalette = c; settings.useCustomPalette = true
                                    }
                                    paletteColorPicker("Card Subtle Well", current: palette.rawCardSubtle) { hex in
                                        var c = settings.customPalette; c.cardSubtleHex = hex; settings.customPalette = c; settings.useCustomPalette = true
                                    }
                                    paletteColorPicker("Borders", current: palette.rawBorder) { hex in
                                        var c = settings.customPalette; c.borderHex = hex; settings.customPalette = c; settings.useCustomPalette = true
                                    }
                                    paletteColorPicker("Primary Text", current: palette.rawPrimaryText) { hex in
                                        var c = settings.customPalette; c.primaryTextHex = hex; settings.customPalette = c; settings.useCustomPalette = true
                                    }
                                    paletteColorPicker("Secondary Text", current: palette.rawSecondaryText) { hex in
                                        var c = settings.customPalette; c.secondaryTextHex = hex; settings.customPalette = c; settings.useCustomPalette = true
                                    }
                                    paletteColorPicker("Accent Color", current: palette.rawAccent) { hex in
                                        var c = settings.customPalette; c.accentHex = hex; settings.customPalette = c; settings.accentPreset = .custom; settings.useCustomPalette = true
                                    }
                                }

                                HStack(spacing: 10) {
                                    Button("Copy Current Preset as Base") {
                                        settings.customPalette = CustomPaletteConfig(
                                            backgroundHex: ThemeMath.formatHex(palette.rawBackground),
                                            sidebarBackgroundHex: ThemeMath.formatHex(palette.rawSidebarBackground),
                                            cardBackgroundHex: ThemeMath.formatHex(palette.rawCardBackground),
                                            cardSubtleHex: ThemeMath.formatHex(palette.rawCardSubtle),
                                            borderHex: ThemeMath.formatHex(palette.rawBorder),
                                            primaryTextHex: ThemeMath.formatHex(palette.rawPrimaryText),
                                            secondaryTextHex: ThemeMath.formatHex(palette.rawSecondaryText),
                                            accentHex: ThemeMath.formatHex(palette.rawAccent)
                                        )
                                        settings.useCustomPalette = true
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)

                                    Button("Reset Custom Colors") {
                                        settings.useCustomPalette = false
                                        settings.customPalette = .empty
                                        settings.accentPreset = .blue
                                        paletteMessageIsError = false
                                        paletteMessage = "Reset active custom colors (saved presets kept below)."
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)

                                    Button("Import Palette (.json)...") {
                                        importPalettePreset()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    Spacer()
                                }

                                Divider().opacity(0.45)

                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 6) {
                                        Text("Saved Custom Color Presets")
                                            .font(.caption)
                                            .fontWeight(.semibold)
                                            .foregroundColor(palette.primaryText)
                                        HelpButton(topicID: "setting.saved_palettes", size: 12)
                                        Spacer()
                                    }

                                    HStack(spacing: 8) {
                                        TextField("Name (e.g., Night Study)", text: $newPresetName)
                                            .textFieldStyle(.roundedBorder)
                                            .frame(maxWidth: 220)
                                        Button("Save Current Palette") {
                                            let trimmed = newPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
                                            guard !trimmed.isEmpty else {
                                                paletteMessageIsError = true
                                                paletteMessage = "Enter a preset name first."
                                                return
                                            }
                                            let cfg = currentPaletteAsConfig()
                                            let preset = SavedPalettePreset(name: trimmed, config: cfg)
                                            settings.savedPalettes = ThemeMath.upsertPreset(preset, into: settings.savedPalettes)
                                            settings.customPalette = cfg
                                            settings.useCustomPalette = true
                                            newPresetName = ""
                                            paletteMessageIsError = false
                                            paletteMessage = "Saved preset \"\(trimmed)\"."
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .controlSize(.small)
                                    }

                                    if !paletteMessage.isEmpty {
                                        Text(paletteMessage)
                                            .font(.caption2)
                                            .foregroundColor(paletteMessageIsError ? .red : .green)
                                    }

                                    if settings.savedPalettes.isEmpty {
                                        Text("No saved presets yet — pick colors above and name one to reuse or export as .json.")
                                            .font(.caption2)
                                            .foregroundColor(palette.secondaryText)
                                    } else {
                                        ForEach(settings.savedPalettes) { preset in
                                            HStack(spacing: 8) {
                                                let swatch = preset.config.accentHex.flatMap(ThemeMath.parseHex) ?? palette.rawAccent
                                                Circle()
                                                    .fill(ThemePalette.color(from: swatch))
                                                    .frame(width: 10, height: 10)
                                                Text(preset.name)
                                                    .font(.caption)
                                                    .foregroundColor(palette.primaryText)
                                                Spacer()
                                                Button("Apply") {
                                                    settings.customPalette = preset.config
                                                    settings.useCustomPalette = true
                                                    if preset.config.accentHex != nil {
                                                        settings.accentPreset = .custom
                                                    }
                                                    paletteMessageIsError = false
                                                    paletteMessage = "Applied \"\(preset.name)\"."
                                                }
                                                .buttonStyle(.bordered)
                                                .controlSize(.mini)

                                                Button("Export .json") {
                                                    exportPalettePreset(preset)
                                                }
                                                .buttonStyle(.bordered)
                                                .controlSize(.mini)

                                                Button("Delete") {
                                                    settings.savedPalettes = ThemeMath.removePreset(named: preset.name, from: settings.savedPalettes)
                                                    paletteMessageIsError = false
                                                    paletteMessage = "Deleted \"\(preset.name)\"."
                                                }
                                                .buttonStyle(.bordered)
                                                .tint(.red)
                                                .controlSize(.mini)
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(palette.cardSubtle)
                                            .cornerRadius(6)
                                        }
                                    }
                                }
                            }
                            .padding(.top, 8)
                        }

                        HStack {
                            Toggle("Larger Text (Readability Mode — increases dynamic text sizes)", isOn: $settings.largerTextMode)
                            HelpButton(topicID: "setting.larger_text", size: 13)
                            Spacer()
                        }
                    }
                }

                // Customize Overview Dashboard
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            SectionHeaderRow(
                                "Customize Overview Dashboard",
                                subtitle: "Show, hide, or reorder metric cards and sections (keeps at least 1 card visible).",
                                helpKey: "setting.dashboard_custom",
                                palette: palette
                            )
                            Button("Reset Layout") {
                                settings.dashboardLayout = .defaultLayout
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        let order = settings.dashboardLayout.normalizedOrder()
                        ForEach(Array(order.enumerated()), id: \.element.id) { index, card in
                            HStack(spacing: 10) {
                                Button {
                                    settings.dashboardLayout = settings.dashboardLayout.moving(card, direction: -1)
                                } label: {
                                    Image(systemName: "arrow.up")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .disabled(index == 0)

                                Button {
                                    settings.dashboardLayout = settings.dashboardLayout.moving(card, direction: 1)
                                } label: {
                                    Image(systemName: "arrow.down")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .disabled(index == order.count - 1)

                                Toggle(
                                    card.title,
                                    isOn: Binding(
                                        get: { settings.dashboardLayout.isVisible(card) },
                                        set: { _ in settings.dashboardLayout = settings.dashboardLayout.togglingVisibility(card) }
                                    )
                                )
                                .toggleStyle(.checkbox)
                                Spacer()
                            }
                        }

                        Divider().opacity(0.5)

                        HStack(spacing: 18) {
                            Toggle("Quick Info Strip", isOn: $settings.dashboardLayout.showSecondaryStrip)
                                .toggleStyle(.checkbox)
                            Toggle("Live CPU Sparkline", isOn: $settings.dashboardLayout.showLiveChart)
                                .toggleStyle(.checkbox)
                            Toggle("Top 5 Apps Card", isOn: $settings.dashboardLayout.showTopApps)
                                .toggleStyle(.checkbox)
                            Spacer()
                        }
                    }
                }

                // Keyboard Shortcuts Legend
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow(
                            "Keyboard Shortcuts",
                            subtitle: "Quick Command-key navigation.",
                            helpKey: "setting.shortcuts",
                            palette: palette
                        )
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(AppInfo.keyboardShortcuts, id: \.shortcut) { item in
                                HStack {
                                    Text(item.shortcut)
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(palette.cardSubtle)
                                        .cornerRadius(5)
                                    Text(item.action)
                                        .font(.caption)
                                        .foregroundColor(palette.secondaryText)
                                    Spacer()
                                }
                            }
                        }
                    }
                }
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeaderRow(
                            "Performance Controls",
                            subtitle: "Balance smooth real-time updates against laptop battery life.",
                            helpKey: "setting.refresh",
                            palette: palette
                        )
                        HStack(spacing: 12) {
                            Text("Refresh Speed:")
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            Picker("", selection: $settings.refreshInterval) {
                                Text("Slow (every 5 sec — saves battery)").tag(5.0)
                                Text("Normal (every 2 sec — recommended)").tag(2.0)
                                Text("Fast (every 1 sec — detailed)").tag(1.0)
                            }
                            .labelsHidden()
                            .frame(width: 280)
                            .onChange(of: settings.refreshInterval) { _ in
                                monitor.restartTimer()
                            }
                            Spacer()
                        }

                        HStack {
                            Toggle("Auto-Slow to 5s when window hidden or battery < 20% (unless Alerts ON)", isOn: $settings.autoSlowWhenHiddenOrLowBattery)
                                .onChange(of: settings.autoSlowWhenHiddenOrLowBattery) { _ in
                                    monitor.restartTimer()
                                }
                            HelpButton(topicID: "setting.auto_slow", size: 13)
                            if status.isAutoSlowed {
                                Text("Active (5s)")
                                    .font(.caption2)
                                    .fontWeight(.semibold)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.green.opacity(0.14))
                                    .foregroundColor(.green)
                                    .cornerRadius(5)
                            }
                            Spacer()
                        }

                        HStack {
                            Toggle("Pause Live Updates right now", isOn: $settings.isPaused)
                                .onChange(of: settings.isPaused) { _ in
                                    monitor.restartTimer()
                                }
                            HelpButton(topicID: "action.pause", size: 13)
                            Spacer()
                        }

                        HStack {
                            Toggle("Low-Power / Reduced-Motion Mode (simpler charts, no animations)", isOn: $settings.lowPowerMode)
                            HelpButton(topicID: "setting.low_power", size: 13)
                            Spacer()
                        }

                        HStack {
                            Toggle("Save 7-Day Trends Locally (off by default, 10-min buckets, 0600 file)", isOn: $settings.persist7DayTrends)
                                .onChange(of: settings.persist7DayTrends) { enabled in
                                    if enabled { monitor.loadPersistedTrends() }
                                }
                            HelpButton(topicID: "setting.persist_trends", size: 13)
                            Spacer()
                            if monitor.savedTrendBytes > 0 {
                                Text(ByteFormatter.formatBytes(monitor.savedTrendBytes, mode: .auto))
                                    .font(.caption2)
                                    .foregroundColor(palette.secondaryText)
                                Button("Delete Saved History") {
                                    monitor.deleteSavedTrends()
                                }
                                .buttonStyle(.bordered)
                                .tint(.red)
                                .controlSize(.small)
                            }
                        }

                        HStack(spacing: 12) {
                            Text("Monitoring Mode:")
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            Picker("", selection: $settings.ecoModeEnabled) {
                                Text("Eco Smart-Throttled (Recommended)").tag(true)
                                Text("Classic Direct Polling").tag(false)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 340)
                            HelpButton(topicID: "setting.monitoring_mode", size: 13)
                            Spacer()
                        }

                        HStack(spacing: 12) {
                            Text("Live Power Source:")
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            Picker("", selection: $settings.livePowerSourceMode) {
                                ForEach(LivePowerSourceMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 300)
                            .onChange(of: settings.livePowerSourceMode) { _ in
                                monitor.resetChipPowerBaseline()
                                monitor.refreshNow(forceFreshSensors: true)
                            }
                            HelpButton(topicID: "setting.live_power_mode", size: 13)
                            Spacer()
                        }

                        Divider().opacity(0.5)

                        HStack(spacing: 10) {
                            Image(systemName: "speedometer")
                                .foregroundColor(.green)
                            Text("ClearTask self-overhead: \(status.selfOverheadText)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(palette.secondaryText)
                            HelpButton(topicID: "metric.self_overhead", size: 12)
                            Spacer()
                        }
                    }
                }

                // Everyday Simplicity & Display
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeaderRow(
                            "Simplicity & Display",
                            subtitle: "Tune how much technical detail is visible.",
                            helpKey: "setting.units",
                            palette: palette
                        )

                        HStack {
                            Toggle("Show Live Menu Bar Mini-Monitor", isOn: $settings.showMenuBarMonitor)
                                .onChange(of: settings.showMenuBarMonitor) { enabled in
                                    onMenuBarToggle(enabled)
                                    if !enabled && settings.startMenuBarOnly {
                                        settings.startMenuBarOnly = false
                                    }
                                }
                            HelpButton(topicID: "setting.menubar", size: 13)
                            Spacer()
                        }

                        HStack {
                            Toggle("Start in Menu Bar Only (hide main window on launch)", isOn: $settings.startMenuBarOnly)
                                .disabled(!settings.showMenuBarMonitor)
                            HelpButton(topicID: "setting.menubar_only", size: 13)
                            Spacer()
                        }

                        HStack(spacing: 10) {
                            Toggle(
                                "Start ClearTask at Login (opt-in, macOS SMAppService)",
                                isOn: Binding(
                                    get: { loginStatus.isRegistered },
                                    set: { enable in
                                        let result = LoginItemHelper.setEnabled(enable)
                                        loginStatus = result.status
                                        loginMessageIsError = !result.ok
                                        loginMessage = result.message
                                    }
                                )
                            )
                            HelpButton(topicID: "setting.start_at_login", size: 13)
                            Text("Status: \(loginStatus.label)")
                                .font(.caption2)
                                .foregroundColor(loginStatus.needsApproval ? .orange : palette.secondaryText)
                            Spacer()
                            if loginStatus.needsApproval {
                                Button("Open Login Items") {
                                    monitor.openLoginItemsSettings()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }
                        }
                        if !loginMessage.isEmpty {
                            Text(loginMessage)
                                .font(.caption2)
                                .foregroundColor(loginMessageIsError ? .red : palette.secondaryText)
                        }

                        HStack {
                            Toggle("Group Helper Processes (like browser tabs) under main app", isOn: $settings.groupAppsByDefault)
                            HelpButton(topicID: "control.group", size: 13)
                            Spacer()
                        }

                        HStack {
                            Toggle("Hide Protected macOS System Items by default", isOn: $settings.hideSystemByDefault)
                            HelpButton(topicID: "control.hide_system", size: 13)
                            Spacer()
                        }

                        HStack(spacing: 12) {
                            Text("Experience Mode:")
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            Picker("", selection: $settings.showTechnicalLabels) {
                                Text("Everyday (Friendly)").tag(false)
                                Text("Technical (PIDs & Details)").tag(true)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 280)
                            HelpButton(topicID: "setting.experience_mode", size: 13)
                            Spacer()
                        }

                        HStack(spacing: 12) {
                            Text("Memory & Size Units:")
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            Picker("", selection: $settings.memoryUnitMode) {
                                ForEach(MemoryUnitMode.allCases) { u in
                                    Text(u.rawValue).tag(u)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 220)
                            HelpButton(topicID: "setting.units", size: 13)
                            Spacer()
                        }
                    }
                }

                // Safe Reset
                ClearCard(palette: palette) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("Reset ClearTask Settings")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(palette.primaryText)
                                HelpButton(topicID: "setting.reset", size: 14)
                            }
                            Text("Restores themes, refresh speed, thresholds, and toggles to fresh defaults. Never touches your files or macOS.")
                                .font(.caption)
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        Button("Reset to Defaults") {
                            showResetConfirm = true
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
        .alert("Reset All ClearTask Settings?", isPresented: $showResetConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Reset Settings", role: .destructive) {
                settings.resetToDefaults()
                onMenuBarToggle(settings.showMenuBarMonitor)
                monitor.restartTimer()
            }
        } message: {
            Text("This only resets ClearTask's own preferences back to default (saved custom palette presets and Start at Login registration are preserved). None of your Mac settings, apps, or files are touched.")
        }
        .onAppear {
            loginStatus = LoginItemHelper.currentStatus()
        }
    }

    private func currentPaletteAsConfig() -> CustomPaletteConfig {
        CustomPaletteConfig(
            backgroundHex: ThemeMath.formatHex(palette.rawBackground),
            sidebarBackgroundHex: ThemeMath.formatHex(palette.rawSidebarBackground),
            cardBackgroundHex: ThemeMath.formatHex(palette.rawCardBackground),
            cardSubtleHex: ThemeMath.formatHex(palette.rawCardSubtle),
            borderHex: ThemeMath.formatHex(palette.rawBorder),
            primaryTextHex: ThemeMath.formatHex(palette.rawPrimaryText),
            secondaryTextHex: ThemeMath.formatHex(palette.rawSecondaryText),
            accentHex: ThemeMath.formatHex(palette.rawAccent)
        )
    }

    private func exportPalettePreset(_ preset: SavedPalettePreset) {
        guard let data = ThemeMath.encodeSinglePreset(preset) else {
            paletteMessageIsError = true
            paletteMessage = "Could not encode preset."
            return
        }
        let panel = NSSavePanel()
        let safeName = ThemeMath.safeFilenameComponent(preset.name)
        panel.nameFieldStringValue = "ClearTask_Palette_\(safeName).json"
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try data.write(to: url, options: .atomic)
                paletteMessageIsError = false
                paletteMessage = "Exported \(url.lastPathComponent)."
            } catch {
                paletteMessageIsError = true
                paletteMessage = "Could not save palette: \(error.localizedDescription)"
            }
        }
    }

    private func importPalettePreset() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            guard let data = try? Data(contentsOf: url),
                  let preset = ThemeMath.decodeSinglePreset(from: data) else {
                paletteMessageIsError = true
                paletteMessage = "Could not read \(url.lastPathComponent) — pick a valid ClearTask palette JSON."
                return
            }
            settings.savedPalettes = ThemeMath.upsertPreset(preset, into: settings.savedPalettes)
            settings.customPalette = preset.config
            settings.useCustomPalette = true
            if preset.config.accentHex != nil {
                settings.accentPreset = .custom
            }
            paletteMessageIsError = false
            paletteMessage = "Imported and applied \"\(preset.name)\"."
        }
    }

    @ViewBuilder
    private func paletteColorPicker(_ label: String, current: RGBColor, onChange: @escaping (String) -> Void) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(palette.secondaryText)
            Spacer()
            Text(ThemeMath.formatHex(current))
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(palette.secondaryText)
            ColorPicker(
                label,
                selection: Binding(
                    get: { ThemePalette.color(from: current) },
                    set: { color in
                        if let rgb = ThemePalette.rgb(from: color) {
                            onChange(ThemeMath.formatHex(rgb))
                        }
                    }
                ),
                supportsOpacity: false
            )
            .labelsHidden()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(palette.cardSubtle)
        .cornerRadius(6)
    }
}

// MARK: - Tips & Tricks View

struct TipsAndTricksView: View {
    let palette: ThemePalette
    @State private var lookupText: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeaderRow(
                    "Tips & Tricks (Plain-English Guide)",
                    subtitle: "Everyday answers to the most common Mac speed, memory, and battery questions.",
                    helpKey: "nav.tips",
                    palette: palette
                )

                // "What Is This Process?" Offline Quick Lookup
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderRow(
                            "What Is This Process?",
                            subtitle: "Type any name from Activity Monitor or Terminal (e.g. bird, mds_stores, trustd, kernel_task).",
                            helpKey: "tips.process_lookup",
                            palette: palette
                        )
                        HStack(spacing: 8) {
                            TextField("Search process name...", text: $lookupText)
                                .textFieldStyle(.roundedBorder)
                            if !lookupText.isEmpty {
                                Button("Clear") { lookupText = "" }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                            }
                        }
                        if let entry = ProcessCatalog.lookupProcess(lookupText) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(entry.friendlyName)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(palette.primaryText)
                                    Text(entry.safeAdvice)
                                        .font(.caption2)
                                        .fontWeight(.semibold)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background((entry.isProtected ? Color.orange : Color.green).opacity(0.14))
                                        .foregroundColor(entry.isProtected ? .orange : .green)
                                        .cornerRadius(6)
                                }
                                Text(entry.explanation)
                                    .font(.callout)
                                    .foregroundColor(palette.secondaryText)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(palette.cardSubtle)
                            .cornerRadius(8)
                        }
                    }
                }

                ForEach(AppInfo.tips) { tip in
                    ClearCard(palette: palette) {
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: tip.icon)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundColor(.accentColor)
                                .frame(width: 32, height: 32)
                                .background(Color.accentColor.opacity(0.14))
                                .cornerRadius(8)

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(tip.title)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(palette.primaryText)
                                    Spacer()
                                    HelpButton(topicID: tip.helpKey, size: 14)
                                }
                                Text(tip.summary)
                                    .font(.callout)
                                    .foregroundColor(palette.primaryText)
                                Text(tip.details)
                                    .font(.callout)
                                    .foregroundColor(palette.secondaryText)
                                Text("Example: \(tip.example)")
                                    .font(.caption)
                                    .foregroundColor(.accentColor)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(palette.cardSubtle)
                                    .cornerRadius(7)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
    }
}

// MARK: - Recent Changes & Version History View

struct ChangesView: View {
    let palette: ThemePalette
    @Binding var selectedSection: Int

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    SectionHeaderRow(
                        "Recent Changes & Version History",
                        subtitle: "Live version: \(AppInfo.versionDisplay)",
                        helpKey: "nav.changes",
                        palette: palette
                    )
                    Picker("", selection: $selectedSection) {
                        Text("Recent Changes").tag(0)
                        Text("Version History").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 260)
                }

                if selectedSection == 0 {
                    ClearCard(palette: palette, padding: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("\(AppInfo.appName) \(AppInfo.versionDisplay)")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundColor(palette.primaryText)
                                Spacer()
                                Text(AppInfo.releaseDate)
                                    .font(.caption)
                                    .foregroundColor(palette.secondaryText)
                            }
                            Divider().opacity(0.6)
                            ForEach(AppInfo.recentChanges, id: \.self) { line in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundColor(.green)
                                        .padding(.top, 3)
                                    Text(line)
                                        .font(.callout)
                                        .foregroundColor(palette.primaryText)
                                }
                            }
                        }
                    }
                } else {
                    ForEach(AppInfo.versionHistory) { release in
                        ClearCard(palette: palette, padding: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("v\(release.version) (Build \(release.build)) — \(release.headline)")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(palette.primaryText)
                                    Spacer()
                                    Text(release.date)
                                        .font(.caption)
                                        .foregroundColor(palette.secondaryText)
                                }
                                ForEach(release.changes, id: \.self) { line in
                                    Text("• \(line)")
                                        .font(.callout)
                                        .foregroundColor(palette.secondaryText)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
    }
}

// MARK: - About View

struct AboutView: View {
    @ObservedObject var status: MonitorStatusState
    let palette: ThemePalette
    let onOpenTab: (SidebarTab) -> Void
    @State private var copiedNotice = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ClearCard(palette: palette, padding: 22) {
                    HStack(alignment: .center, spacing: 18) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.blue, Color.teal],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 72, height: 72)
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 34, weight: .bold))
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 8) {
                                Text(AppInfo.appName)
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundColor(palette.primaryText)
                                HelpButton(topicID: "nav.about", size: 15)
                            }
                            Text(AppInfo.productDescriptor)
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                            Text("Live Version: \(AppInfo.versionDisplay) • \(AppInfo.architectureName)")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(palette.accent)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 6) {
                            Button("Copy System Info") {
                                let info = """
                                \(AppInfo.appName) \(AppInfo.versionDisplay)
                                Track: \(AppInfo.releaseTrack)
                                Architecture: \(AppInfo.architectureName)
                                System: \(AppInfo.macOSVersionString)
                                Model: \(status.hardwareModel)
                                Author: \(AppInfo.authorName)
                                """
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(info, forType: .string)
                                copiedNotice = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                                    copiedNotice = false
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            Button("Open End-User Guide") {
                                onOpenTab(.guide)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            if copiedNotice {
                                Text("Copied!")
                                    .font(.caption2)
                                    .foregroundColor(.green)
                            }
                        }
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderRow("Build & Attribution", helpKey: "about.track", palette: palette)
                        infoRow("Author", AppInfo.authorName)
                        infoRow("Release Track", "\(AppInfo.releaseTrack) (local offline build)")
                        infoRow("Version & Build", AppInfo.versionDisplay)
                        infoRow("Release Date", AppInfo.releaseDate)
                        infoRow("Architecture", AppInfo.architectureName)
                        infoRow("macOS Running", AppInfo.macOSVersionString)
                        infoRow("Mac Model", status.hardwareModel)
                        infoRow("Minimum OS", AppInfo.minimumMacOS)
                        infoRow("Self-Overhead", status.selfOverheadText)
                        infoRow("Privacy", "100% offline — no internet access, accounts, ads, or analytics.")
                        if let repo = AppInfo.repositoryURL, let url = URL(string: repo) {
                            HStack {
                                Text("Source Code")
                                    .font(.callout)
                                    .foregroundColor(palette.secondaryText)
                                    .frame(width: 140, alignment: .leading)
                                Link(repo, destination: url)
                                    .font(.callout)
                                Spacer()
                            }
                        }
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow("Permissions & macOS Limits", helpKey: "about.permissions", palette: palette)
                        Text("• Zero Full Disk Access or Admin passwords required to monitor your Mac.")
                            .font(.callout).foregroundColor(palette.secondaryText)
                        Text("• Notifications permission is requested only if you turn on High-Usage Alerts or the Daily Check-In reminder.")
                            .font(.callout).foregroundColor(palette.secondaryText)
                        Text("• Standard non-admin apps cannot force-quit root/other-user processes or touch System Integrity Protection (SIP) core services.")
                            .font(.callout).foregroundColor(palette.secondaryText)
                        Text("• Apple Silicon restricts exact per-app GPU percentages for standard apps; ClearTask shows real CPU, Memory Pressure, Swap, Disk, measured live Power (W) where exposed, and per-app Energy estimates honestly.")
                            .font(.callout).foregroundColor(palette.secondaryText)
                        Text("• Because version-stamped ClearTask builds include version + build in the .app filename, macOS may ask to re-enable Notification permission once after upgrading to a newer renamed .app.")
                            .font(.callout).foregroundColor(palette.secondaryText)
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionHeaderRow("Local Signing Note (Unsigned / Ad-Hoc)", helpKey: "about.unsigned", palette: palette)
                        Text("Compiled locally using Apple's built-in Swift compiler with ad-hoc signing (no paid Developer ID). If you copy this .app to another Mac and Gatekeeper warns, right-click the app → Open (or System Settings → Privacy & Security → Open Anyway).")
                            .font(.callout)
                            .foregroundColor(palette.secondaryText)
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
    }

    @ViewBuilder
    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.callout)
                .foregroundColor(palette.secondaryText)
                .frame(width: 140, alignment: .leading)
            Text(value)
                .font(.callout)
                .foregroundColor(palette.primaryText)
            Spacer()
        }
    }
}
