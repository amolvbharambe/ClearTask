import AppKit
import Foundation
import UserNotifications

final class AlertManager: ObservableObject {
    @Published var recentAlerts: [AlertRecord] = []
    @Published var permissionLabel: String = "Not Checked"
    @Published var isAuthorized: Bool = false
    @Published var statusNote: String = ""

    private var consecutiveHighTicks: Int = 0
    private var lastAlertDate: Date = .distantPast
    private let dailyReminderIdentifier = "com.amolvbharambe.cleartask.dailyReminder"
    private var activeObserver: NSObjectProtocol?

    private var canUseUserNotifications: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    init() {
        refreshAuthorizationStatus()
        activeObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshAuthorizationStatus()
        }
    }

    deinit {
        if let observer = activeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func refreshAuthorizationStatus() {
        guard canUseUserNotifications else {
            permissionLabel = "Unavailable (not launched as .app)"
            isAuthorized = false
            return
        }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self = self else { return }
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    self.permissionLabel = "Allowed"
                    self.isAuthorized = true
                case .denied:
                    self.permissionLabel = "Blocked in System Settings"
                    self.isAuthorized = false
                case .notDetermined:
                    self.permissionLabel = "Not Requested Yet"
                    self.isAuthorized = false
                @unknown default:
                    self.permissionLabel = "Unknown"
                    self.isAuthorized = false
                }
            }
        }
    }

    func requestPermission(completion: ((Bool) -> Void)? = nil) {
        guard canUseUserNotifications else {
            statusNote = "Notifications require running the packaged ClearTask .app bundle."
            completion?(false)
            return
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, error in
            DispatchQueue.main.async {
                self?.refreshAuthorizationStatus()
                if let error = error {
                    self?.statusNote = "Could not request permission: \(error.localizedDescription)"
                } else {
                    self?.statusNote = granted
                        ? "Notifications allowed! You can test them anytime below."
                        : "Notifications denied. Enable them in System Settings → Notifications → ClearTask."
                }
                completion?(granted)
            }
        }
    }

    func sendTestNotification() {
        let title = "ClearTask Test Alert"
        let body = "Notifications are working! High-usage alerts and daily reminders can reach you here."
        logAlert(title: title, message: body, level: .calm)

        guard canUseUserNotifications else {
            statusNote = "Logged in-app (macOS popups need the .app bundle)."
            return
        }
        requestPermission { [weak self] granted in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let request = UNNotificationRequest(
                identifier: "cleartask.test.\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
            UNUserNotificationCenter.current().add(request) { err in
                DispatchQueue.main.async {
                    if let err = err {
                        self?.statusNote = "Test failed: \(err.localizedDescription)"
                    } else {
                        self?.statusNote = "Sent test notification! Check the top-right corner of your Mac."
                    }
                }
            }
        }
    }

    func syncDailyReminder(enabled: Bool, date: Date) {
        guard canUseUserNotifications else {
            statusNote = "Daily reminders need the packaged ClearTask .app bundle."
            return
        }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [dailyReminderIdentifier])

        guard enabled else {
            statusNote = "Daily health check-in reminder turned off."
            return
        }

        requestPermission { [weak self] granted in
            guard let self = self, granted else { return }
            let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
            let content = UNMutableNotificationContent()
            content.title = "ClearTask Daily Check-In"
            content.body = "Quick peek: open ClearTask to check Memory Pressure, Power Drain, and free disk space."
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let req = UNNotificationRequest(identifier: self.dailyReminderIdentifier, content: content, trigger: trigger)
            center.add(req) { err in
                DispatchQueue.main.async {
                    if let err = err {
                        self.statusNote = "Could not schedule reminder: \(err.localizedDescription)"
                    } else {
                        let formatter = DateFormatter()
                        formatter.timeStyle = .short
                        self.statusNote = "Daily reminder scheduled for \(formatter.string(from: date))."
                    }
                }
            }
        }
    }

    func evaluate(snapshot: SystemSnapshot, topApp: GroupedAppEntry?, settings: AppSettings) {
        guard settings.alertsEnabled && !settings.isPaused else {
            consecutiveHighTicks = 0
            return
        }

        let cpuHigh = snapshot.totalCPUPercent >= settings.cpuAlertThreshold
        let memHigh = snapshot.memoryUsedPercent >= settings.memoryAlertThreshold || snapshot.memoryPressure == .heavy

        if cpuHigh || memHigh {
            consecutiveHighTicks += 1
        } else {
            consecutiveHighTicks = 0
            return
        }

        // Wait for 2 consecutive high readings to avoid false alarms from brief app launches
        guard consecutiveHighTicks >= 2 else { return }

        let cooldownSeconds = TimeInterval(settings.alertCooldownMinutes * 60)
        guard Date().timeIntervalSince(lastAlertDate) >= cooldownSeconds else { return }

        lastAlertDate = Date()
        consecutiveHighTicks = 0

        let title: String
        let body: String
        let appHint = topApp.map { " Top app: \($0.displayName)." } ?? ""
        if cpuHigh && memHigh {
            title = "ClearTask: High CPU & Memory"
            body = String(format: "Processor is at %.0f%% and Memory is at %.0f%%.%@", snapshot.totalCPUPercent, snapshot.memoryUsedPercent, appHint)
        } else if cpuHigh {
            title = "ClearTask: High Processor Power"
            body = String(format: "Processor stayed at %.0f%%.%@", snapshot.totalCPUPercent, appHint)
        } else {
            title = "ClearTask: Tight Active Memory"
            body = String(format: "Memory reached %.0f%% (Pressure: %@).%@", snapshot.memoryUsedPercent, snapshot.memoryPressure.rawValue, appHint)
        }

        let inQuietHours = settings.isCurrentlyInQuietHours()
        logAlert(
            title: inQuietHours ? "\(title) (Muted — Quiet Hours)" : title,
            message: body,
            level: .heavy
        )

        if !inQuietHours && canUseUserNotifications && isAuthorized {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let request = UNNotificationRequest(
                identifier: "cleartask.alert.\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
            UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
        }
    }

    func clearHistory() {
        recentAlerts.removeAll()
    }

    private func logAlert(title: String, message: String, level: HealthLevel) {
        let entry = AlertRecord(timestamp: Date(), title: title, message: message, level: level)
        recentAlerts.insert(entry, at: 0)
        if recentAlerts.count > 50 {
            recentAlerts.removeLast(recentAlerts.count - 50)
        }
    }
}
