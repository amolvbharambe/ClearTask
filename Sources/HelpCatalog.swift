import Foundation

struct HelpTopic: Identifiable {
    let id: String
    let title: String
    let what: String
    let why: String
    let how: String
    let extra: String
    let isRisky: Bool

    init(
        _ id: String,
        title: String,
        what: String,
        why: String,
        how: String,
        extra: String,
        isRisky: Bool = false
    ) {
        self.id = id
        self.title = title
        self.what = what
        self.why = why
        self.how = how
        self.extra = extra
        self.isRisky = isRisky
    }
}

enum HelpCatalog {
    static let fallback = HelpTopic(
        "default",
        title: "About this item",
        what: "A control or readout inside ClearTask.",
        why: "It helps you understand or customize how your Mac is monitored.",
        how: "Hover or click the item to inspect or toggle it.",
        extra: "No system files are modified automatically."
    )

    static let topics: [String: HelpTopic] = {
        var list: [HelpTopic] = [
            // Navigation & Sections
            HelpTopic(
                "nav.overview",
                title: "Overview Dashboard",
                what: "Your plain-English snapshot showing whether your Mac is Calm, Busy, or Heavy right now.",
                why: "Use this first when your Mac feels warm, loud, or sluggish — no technical knowledge needed.",
                how: "Read the summary banner at the top, glance at the 4 big cards, and click any top app to inspect or quit it.",
                extra: "Read-only monitoring. Very light on CPU and battery. Refreshes automatically at the speed chosen in Settings."
            ),
            HelpTopic(
                "nav.apps",
                title: "Apps & Tasks",
                what: "A complete list of apps, background helpers, and macOS system services currently running.",
                why: "Lets you see what is using Processor Power, Active Memory, Disk, or Power Drain — and safely close heavy apps.",
                how: "Search by name, filter by Apps / Background / System, expand an app arrow to see helper tasks, or click Quit Gently.",
                extra: "Closing your own apps is safe; protected system services are clearly marked and blocked from accidental taps."
            ),
            HelpTopic(
                "nav.advisor",
                title: "Why Is My Mac Slow? (Advisor)",
                what: "An automatic checkup that highlights the biggest resource hogs and gives plain-English next steps.",
                why: "Saves you from guessing which technical number actually matters when everything feels slow.",
                how: "Open this tab when you notice fans spinning, slow switching, or a frozen screen. Follow the top green/amber/red cards.",
                extra: "100% offline analysis using live on-device data. Never deletes files or quits apps without your confirmation."
            ),
            HelpTopic(
                "nav.charts",
                title: "Live Charts",
                what: "Multi-range rolling graphs (2 min / 15 min / 1 hour / 24 hours) of CPU, Memory Pressure, Disk, and Network activity.",
                why: "Spot sudden spikes over time (for example, did a backup or video call cause a brief slowdown?).",
                how: "Switch ranges above the charts, adjust refresh speed in Settings, or click Pause to freeze a graph while inspecting a spike.",
                extra: "History stays only in temporary RAM while ClearTask is open unless you opt in to Local 7-Day Trend Storage in Settings."
            ),
            HelpTopic(
                "nav.startup",
                title: "Startup & Login Items",
                what: "A read-only viewer listing background LaunchAgents and LaunchDaemons configured on this Mac.",
                why: "Too many startup helpers can slow down sign-in and quietly use memory all day.",
                how: "Browse the list to learn what each item is, click Show in Finder to inspect its .plist, or click Open Login Items Settings to disable items safely.",
                extra: "Read-only by design so ClearTask never breaks macOS security, VPNs, or office tools. macOS 13+ manages user Login Items inside System Settings."
            ),
            HelpTopic(
                "nav.alerts",
                title: "Alerts & Reminders",
                what: "Optional notifications when CPU or Memory stays unusually high, plus a daily check-in reminder.",
                why: "Warns you before a runaway tab drains your battery or makes a meeting laggy.",
                how: "Turn on High-Usage Alerts, pick thresholds and Quiet Hours, and click Send Test Notification to confirm macOS allows popups.",
                extra: "Requires macOS Notification permission for ClearTask. Undo anytime by turning toggles off or revoking permission in System Settings → Notifications."
            ),
            HelpTopic(
                "nav.settings",
                title: "Settings",
                what: "Controls for monitoring speed, visual themes (including AMOLED True Black), units, menu bar icon, and defaults.",
                why: "Tailor ClearTask for maximum detail or minimal battery use on laptops.",
                how: "Change any toggle — changes apply right away and save automatically on this Mac.",
                extra: "Stored locally via standard macOS UserDefaults. Zero cloud sync or tracking."
            ),
            HelpTopic(
                "nav.tips",
                title: "Tips & Tricks",
                what: "Short everyday guides explaining common Mac myths like high RAM usage and kernel_task.",
                why: "Helps everyone read task managers with confidence without accidentally stopping important system pieces.",
                how: "Scroll through the cards or click any ? icon to learn more.",
                extra: "Completely offline built-in reference guide."
            ),
            HelpTopic(
                "nav.changes",
                title: "Recent Changes & Version History",
                what: "Lists what is new in the current build and previous releases.",
                why: "Helps you confirm new features, bug fixes, and which exact build you are running.",
                how: "Switch between Recent Changes and Version History at the top of the page.",
                extra: "Always matches the live version stamped into this app bundle."
            ),
            HelpTopic(
                "nav.about",
                title: "About ClearTask",
                what: "Shows live Version, Build number, processor architecture, macOS version, privacy promise, and permissions info.",
                why: "Useful for checking whether you have the Apple Silicon or Intel build and confirming everything runs offline.",
                how: "Click Copy System Info if you ever want to paste your app version and Mac summary into a note or support message.",
                extra: "Built strictly offline with no network connections, ads, analytics, or account logins."
            ),

            // Overview Metrics & Cards
            HelpTopic(
                "metric.health",
                title: "Mac Health Banner",
                what: "A single Calm / Busy / Heavy verdict calculated from CPU usage, Memory Pressure, thermal warmth, and free disk space.",
                why: "Gives an instant human answer instead of forcing you to compare 10 numbers.",
                how: "Green (Calm) = relax. Amber (Busy) = normal heavy task. Red (Heavy) = click Open Advisor to see what to close.",
                extra: "Thresholds: Busy starts around 55% CPU, Yellow Memory Pressure, or warm thermals. Heavy starts around 80% CPU or Red Memory Pressure."
            ),
            HelpTopic(
                "metric.cpu",
                title: "Processor Power (CPU)",
                what: "How hard your Mac's brain (CPU) is working right now across all cores combined (0–100%).",
                why: "Sustained high CPU makes fans spin, warms the laptop, and slows down clicks and typing.",
                how: "Brief spikes while opening an app are normal. If it stays above 80% while idle, check the top apps list or Advisor.",
                extra: "Per-process CPU can exceed 100% on multi-core Macs (e.g., 200% = two full cores). System total is normalized to 0–100%."
            ),
            HelpTopic(
                "metric.memory",
                title: "Active Memory (RAM)",
                what: "How much fast working memory your running apps and macOS currently hold, plus Memory Pressure status.",
                why: "Running out of breathing room pushes macOS to use slower SSD Swap memory, causing stutters.",
                how: "Focus on the Green / Yellow / Red Pressure label first, not just the raw GB number.",
                extra: "Includes Active, Wired (locked by macOS), and Compressed memory — matching how modern macOS manages RAM."
            ),
            HelpTopic(
                "metric.energy",
                title: "Power Drain (Energy)",
                what: "An estimate combining CPU activity and background wake-ups per second across running apps.",
                why: "Highlights apps silently hurting battery life on MacBooks even when they look quiet.",
                how: "Sort Apps & Tasks by Power Drain when running on battery to find apps worth closing.",
                extra: "This is a relative software estimate based on Apple's task energy metrics — not an exact watt-meter reading."
            ),
            HelpTopic(
                "metric.disk",
                title: "Disk & Mounted Drives",
                what: "Shows total live disk read/write speed alongside every mounted disk (internal SSD, extra partitions, USB drives, SD cards, external SSDs, and mounted DMGs).",
                why: "Separates storage activity from internet speed so you can spot full drives or heavy backups immediately.",
                how: "Open Live Charts or Diagnostics → Storage to see every disk and click Show in Finder.",
                extra: "Read-only — ClearTask never auto-ejects, writes, or deletes files on any disk."
            ),
            HelpTopic(
                "metric.network",
                title: "Internet & Multiple Networks",
                what: "Shows live Download/Upload totals across physical networks plus a per-interface breakdown (Wi-Fi, Ethernet, Hotspot, and VPN tunnels) whenever multiple networks are active.",
                why: "Makes it obvious whether Wi-Fi, wired Ethernet, or a VPN tunnel is carrying your traffic.",
                how: "Open Live Charts to inspect every active interface side by side.",
                extra: "VPN tunnels (utun*) are listed separately and excluded from the physical total so bandwidth is never double-counted. Zero packet or URL reading."
            ),
            HelpTopic(
                "diag.live_power",
                title: "Live Power Consumption (Measured Watts)",
                what: "Supports three zero-sudo sources: Live System (AppleSMC PSTR/PDTR whole-Mac watts updating every 1s on Apple Silicon), Live Chip (IOReport CPU/GPU/ANE where exposed), and Standard (AppleSmartBattery ~60s AC batch).",
                why: "Shows real live whole-Mac wattage ticking every second without sudo — even on M4+ Macs where Apple restricts unprivileged IOReport CPU channels.",
                how: "Switch between Live SMC, Chip, and Standard anytime in Settings → Performance Controls, Live Charts → Power, or Diagnostics → Battery.",
                extra: "PSTR measures whole-Mac draw (includes screen, SSD, Wi-Fi, USB ports & chip); PDTR measures DC-in adapter draw. If AppleSMC or IOReport is unavailable (e.g., Intel Macs), ClearTask falls back cleanly to AppleSmartBattery. Time Remaining hides Apple's 65535 sentinel."
            ),
            HelpTopic(
                "setting.live_power_mode",
                title: "Live Power Source (Live SMC vs. Chip vs. Standard)",
                what: "Chooses between real 1-second whole-Mac watts (AppleSMC PSTR), optional per-rail compute watts (IOReport), or strictly documented AppleSmartBattery (~60s batch on AC).",
                why: "On M4+ Macs, Apple restricts CPU/ANE/DRAM IOReport channels to 0 without sudo — AppleSMC PSTR delivers real 1-second whole-Mac watts with zero admin rights.",
                how: "Pick Live SMC (recommended on Apple Silicon), Chip (for M1–M3 CPU/GPU/ANE breakdown or live GPU nJ + PSTR on M4+), or Standard (~60s public API only).",
                extra: "All three modes are strictly read-only and zero-sudo. AppleSMC and IOReport are undocumented macOS interfaces — if unavailable on a future macOS update, ClearTask falls back automatically to AppleSmartBattery."
            ),
            HelpTopic(
                "chart.power",
                title: "Live Power Consumption Chart",
                what: "Rolling history of measured watts over 2 min, 15 min, 1 hour, or 24 hours — plots 1s AppleSMC PSTR, Live Chip (CPU+GPU+ANE), or AppleSmartBattery System Load.",
                why: "Spots live wattage spikes during builds, calls, or heavy GPU/browser loads right as they happen.",
                how: "Use the Live SMC | Chip | Standard toggle in the chart header to switch anytime without restarting.",
                extra: "Zero sudo and zero fabricated numbers. Longer views (15m / 1h / 24h) group samples into wider buckets before drawing bucket #2."
            ),
            HelpTopic(
                "metric.battery",
                title: "Battery & Power Card",
                what: "Shows charge percentage and whether your Mac is plugged into wall power (or desktop AC power).",
                why: "Helps connect heat, fan noise, and Power Drain directly to charging or battery use.",
                how: "Desktop Macs (Mac mini, Studio, iMac) show Wall Power (AC) with no battery bar.",
                extra: "Read via Apple's built-in IOKit Power Sources API with zero extra permissions."
            ),
            HelpTopic(
                "metric.storage",
                title: "Free Storage Card",
                what: "Available disk space on your main macOS drive (including space macOS can safely reclaim).",
                why: "macOS needs free space for virtual Swap memory, app updates, and smooth performance.",
                how: "Try to keep at least 15–20 GB free (or 10% of the drive). Low free space shows Amber/Red.",
                extra: "Read-only check — ClearTask never deletes files from your drive."
            ),
            HelpTopic(
                "metric.uptime",
                title: "Uptime & Load Average",
                what: "How long since your Mac last restarted and the 1-minute average queue of work waiting for the CPU.",
                why: "Very long uptime (weeks/months) can let small memory leaks accumulate.",
                how: "If uptime is over 14 days and your Mac feels sluggish, save your work and restart from the Apple menu.",
                extra: "Load average lower than your core count generally means your processor is keeping up easily."
            ),
            HelpTopic(
                "metric.thermal",
                title: "Temperature / Thermal State",
                what: "Apple's official thermal health signal: Nominal (Cool), Fair (Warm), Serious (Hot), or Critical.",
                why: "When a Mac gets too hot, macOS slows the CPU down to protect the hardware.",
                how: "Ensure vents are clear, unplug hot hubs, or close heavy apps if state reaches Serious or Critical.",
                extra: "Uses Apple's public ProcessInfo.thermalState API — no kernel drivers or admin rights needed."
            ),
            HelpTopic(
                "section.top_apps",
                title: "Top Things Running Right Now",
                what: "A quick top-5 preview of the heaviest apps currently using memory or CPU.",
                why: "Lets you spot and handle the main culprit straight from Overview without hunting through 200 items.",
                how: "Click any row to jump to details, or click Quit Gently to close an unneeded app.",
                extra: "Respects your Hide System Items and Group Helper Processes settings."
            ),

            // Apps & Tasks Controls
            HelpTopic(
                "control.search",
                title: "Search Box",
                what: "Filters running items instantly by app name, plain-English label, UNIX process name, or PID number.",
                why: "Fastest way to find a single misbehaving app among dozens of background helpers.",
                how: "Type e.g. \"chrome\", \"zoom\", \"backup\", or a PID number like \"1234\". Clear with the × button.",
                extra: "Searches locally in memory; zero delay and nothing is sent anywhere."
            ),
            HelpTopic(
                "control.filter",
                title: "Category Filters (All / Apps / Background / System)",
                what: "Switches between everyday Apps you opened, Background helpers (sync/updaters), and macOS System services.",
                why: "Hides technical plumbing when you just want to close a normal app.",
                how: "Start on Apps for everyday use; choose Background or System when investigating mysterious CPU usage.",
                extra: "Filtering never pauses or stops anything — it only changes what is shown."
            ),
            HelpTopic(
                "control.group",
                title: "Group Helper Processes",
                what: "Combines multi-process apps (like browser tabs, Electron helpers, or Slack sub-processes) into one readable row.",
                why: "Instead of seeing 24 separate \"Google Chrome Helper\" rows, you see one honest total for Google Chrome.",
                how: "Toggle ON for a clean view; click the small arrow next to a grouped app anytime to expand individual PIDs.",
                extra: "Quitting a grouped app sends Quit to its main app window so helpers close cleanly together."
            ),
            HelpTopic(
                "control.hide_system",
                title: "Hide System Items",
                what: "Hides critical macOS core processes when browsing All or Top Lists.",
                why: "Reduces clutter and prevents confusion over services you should leave alone.",
                how: "Turn OFF when troubleshooting a macOS-level spike like Spotlight or kernel_task.",
                extra: "You can still inspect System items anytime by clicking the System filter pill."
            ),
            HelpTopic(
                "control.technical",
                title: "Show Technical Names & PIDs",
                what: "Displays UNIX process names, Process IDs (PID), thread counts, and user/root ownership tags.",
                why: "Great for power users comparing with Activity Monitor or Terminal.",
                how: "Leave OFF for the friendliest everyday view; turn ON whenever you want deeper detail.",
                extra: "Does not change any monitoring accuracy."
            ),
            HelpTopic(
                "control.sort",
                title: "Sort Order",
                what: "Orders the list by highest Active Memory, Processor Power, Power Drain, Disk speed, or Name (A–Z).",
                why: "Immediately floats the biggest cause of your current symptom to the top.",
                how: "Pick Memory for lag/beachballs, CPU for loud fans, Power Drain on battery, or Disk for slow saving.",
                extra: "Sorting applies instantly on every refresh."
            ),
            HelpTopic(
                "action.refresh_now",
                title: "Refresh Now",
                what: "Takes an immediate snapshot of CPU, Memory, Disk, Network, and processes.",
                why: "Handy right after quitting an app or when Monitoring is Paused.",
                how: "Click the Refresh button or press Cmd + R.",
                extra: "Uses negligible CPU for a single instant measurement."
            ),
            HelpTopic(
                "action.pause",
                title: "Pause / Resume Monitoring",
                what: "Freezes live updates temporarily so rows stop jumping around while you click or read.",
                why: "Makes inspecting and clicking actions easier, and saves tiny extra power.",
                how: "Click Pause (or press Cmd + P). Click Resume to continue live charts and updates.",
                extra: "While paused, charts and High-Usage Alerts also wait quietly until resumed."
            ),
            HelpTopic(
                "action.quit_gentle",
                title: "Quit (Gentle)",
                what: "Politely asks an app to close — just like pressing Cmd + Q inside that app.",
                why: "Always the safest choice because the app can prompt you to save unsaved documents first.",
                how: "Click Quit Gently and confirm. If the app refuses to respond after ~60 seconds, consider Force Quit.",
                extra: "For non-GUI helpers owned by your account, sends SIGTERM (clean exit request). Undo: simply reopen the app from Spotlight or Dock.",
                isRisky: false
            ),
            HelpTopic(
                "action.force_quit",
                title: "Force Quit (Immediate Stop)",
                what: "Kills the selected app or process immediately using SIGKILL with zero warning.",
                why: "Use ONLY when an app is completely frozen and ignores Quit Gently.",
                how: "Click Force Quit, read the warning box carefully, then confirm only if you accept losing unsaved changes.",
                extra: "RISK: Any unsaved work inside that app WILL be lost immediately and cannot be undone. macOS blocks standard apps from force-quitting root or System Integrity Protection (SIP) processes.",
                isRisky: true
            ),
            HelpTopic(
                "action.protected_system",
                title: "Protected macOS System Process",
                what: "A core service required to keep macOS display, audio, security, or hardware running properly.",
                why: "Stopping core services like WindowServer, launchd, or kernel_task can log you out instantly or crash the Mac.",
                how: "Read the plain-English description instead of trying to quit it. Restart your Mac normally if it behaves strangely.",
                extra: "RISK: ClearTask protects core services from one-click termination. Even with admin rights, macOS SIP blocks modifying critical kernel services.",
                isRisky: true
            ),
            HelpTopic(
                "action.open_app",
                title: "Open / Bring to Front",
                what: "Brings a running app's window to the front or opens its bundle.",
                why: "Helps you check which open tab or document is busy before deciding to close it.",
                how: "Click Open App from the row actions or menu.",
                extra: "Only available for standard .app bundles; never modifies the app."
            ),
            HelpTopic(
                "action.reveal_finder",
                title: "Show in Finder",
                what: "Opens Finder and highlights where the app or helper file actually lives on your Mac.",
                why: "Great for confirming whether an unfamiliar background helper belongs to a trusted app you installed.",
                how: "Click Show in Finder to inspect the folder name and developer icon.",
                extra: "Read-only action. Moving or deleting system files in Finder can break apps — only inspect unless you are sure."
            ),
            HelpTopic(
                "action.copy_details",
                title: "Copy Details",
                what: "Copies a plain-English summary plus technical details (name, PID, memory, CPU, path) to your clipboard.",
                why: "Makes it easy to paste into a note, search engine, or IT support ticket.",
                how: "Click Copy Details, then press Cmd + V anywhere.",
                extra: "Copies locally only — ClearTask has zero internet access."
            ),

            // Charts
            HelpTopic(
                "chart.cpu",
                title: "Processor Power Chart",
                what: "Rolling graph splitting CPU activity into Your Apps (User, blue) and macOS Core (System, orange).",
                why: "Shows whether a slowdown is caused by an app you opened or by macOS background work.",
                how: "Watch the peaks over the last 60 readings. Tall orange spikes often mean Spotlight indexing or disk encryption.",
                extra: "Displays normalized 0–100% across all CPU cores."
            ),
            HelpTopic(
                "chart.memory",
                title: "Memory Pressure & Breakdown Chart",
                what: "Shows Active, Wired, Compressed, and Free memory alongside live Swap usage.",
                why: "Color-coded Pressure (Green/Yellow/Red) is the truest indicator of whether your Mac needs more memory breathing room.",
                how: "Look at the Swap line: 0 MB–1 GB is normal. Multi-GB Swap with Yellow/Red pressure means close heavy apps.",
                extra: "Matches macOS vm_statistics64 memory accounting directly."
            ),
            HelpTopic(
                "chart.disk",
                title: "Disk Read / Write Chart",
                what: "Live MB/s or KB/s of data being read from and written to storage across all running apps combined.",
                why: "Helps explain slow file saves, noisy drives (on older Macs), or big copy/backup jobs.",
                how: "Compare peaks with top Disk users inside Apps & Tasks.",
                extra: "Summed from readable processes; root-only processes may report partial counters under standard user permissions."
            ),
            HelpTopic(
                "chart.net",
                title: "Internet Activity Chart",
                what: "Live Download (In) and Upload (Out) speed over active Wi-Fi or Ethernet connections.",
                why: "Spot big cloud syncs, macOS updates, or video calls saturating your connection.",
                how: "Check when web pages or calls feel slow.",
                extra: "Uses local interface byte counters only — never reads URLs, messages, or personal traffic. 32-bit counter wrap resets safely skip one tick."
            ),
            HelpTopic(
                "action.clear_history",
                title: "Clear Chart / Alert History",
                what: "Erases temporary graph samples or the in-app list of past alerts.",
                why: "Useful when starting a fresh test after closing heavy apps.",
                how: "Click Clear History; fresh samples begin arriving on the next refresh tick.",
                extra: "Cannot restore cleared history points, but does NOT affect your Mac or files."
            ),

            // Startup Items
            HelpTopic(
                "startup.list",
                title: "Startup Helpers List",
                what: "Lists background .plist files inside LaunchAgents (your account & all users) and LaunchDaemons (system-wide).",
                why: "Reveals updaters, cloud sync tools, VPNs, and helpers that launch automatically.",
                how: "Use the scope filter to check User items first, then click Open Login Items Settings to turn anything off safely.",
                extra: "Read-only view. Some modern apps also register login items inside macOS's sealed background database, visible only inside System Settings."
            ),
            HelpTopic(
                "startup.open_settings",
                title: "Open Login Items Settings",
                what: "Opens Apple's official System Settings → General → Login Items screen.",
                why: "Turning startup items off through Apple's screen keeps macOS permissions, helper databases, and updates intact.",
                how: "Click the button, then toggle off any \"Allow in the Background\" items you no longer need.",
                extra: "Reversible anytime by flipping the same switch back on in System Settings."
            ),

            // Alerts & Reminders
            HelpTopic(
                "alerts.enable",
                title: "High-Usage Alerts",
                what: "Watches CPU and Memory Pressure/Usage and sends an optional notification if levels stay high.",
                why: "Catches runaway tabs or stuck exports early while you are focused on another screen.",
                how: "Enable the toggle, pick your CPU % and Memory % limits, and allow ClearTask notifications when macOS asks.",
                extra: "Needs 2 consecutive high readings before alerting so normal 1-second app launches do not spam you. Logs appear in-app even if muted."
            ),
            HelpTopic(
                "alerts.thresholds",
                title: "CPU & Memory Alert Limits",
                what: "Sets how high Processor Power or Active Memory must reach before ClearTask notifies you.",
                why: "Lets heavy video editors choose higher limits while casual users catch spikes sooner.",
                how: "Drag the sliders (recommended: 85% CPU, 88% Memory). Lower numbers notify more often.",
                extra: "Alerts also trigger if macOS Memory Pressure turns Red regardless of percentage."
            ),
            HelpTopic(
                "alerts.cooldown",
                title: "Alert Cooldown",
                what: "Minimum wait time between repeat alerts so you do not get notified every 2 seconds.",
                why: "Keeps alerts helpful instead of annoying.",
                how: "Pick 5, 10, 15, or 30 minutes.",
                extra: "Applies only to high-usage notifications — not the manual test notification button."
            ),
            HelpTopic(
                "alerts.quiet_hours",
                title: "Quiet Hours Picker",
                what: "Custom start and end times during which high-usage notifications stay silent.",
                why: "Prevents popups during sleep, movies, or focused meetings.",
                how: "Turn on Quiet Hours and set Start and End times (overnight ranges like 10:00 PM → 7:00 AM work automatically).",
                extra: "Alerts during Quiet Hours are still saved quietly inside the Recent Alerts log below."
            ),
            HelpTopic(
                "alerts.daily_reminder",
                title: "Daily Health Check-In Reminder",
                what: "Schedules a gentle repeating local macOS notification at a time you pick each day.",
                why: "A quick habit for battery-powered laptops or Macs left awake all week.",
                how: "Toggle ON and select your preferred hour and minute. macOS handles scheduling locally even if ClearTask is closed.",
                extra: "Needs macOS Notification permission. Undo by toggling OFF to remove the scheduled reminder immediately."
            ),
            HelpTopic(
                "alerts.test",
                title: "Send Test Notification",
                what: "Fires a harmless sample notification immediately.",
                why: "Confirms your macOS Focus / Notification settings let ClearTask notify you.",
                how: "Click the button and watch the top-right corner of your screen.",
                extra: "If nothing appears, click Open Notification Settings to check System Settings → Notifications → ClearTask."
            ),

            // Settings Controls
            HelpTopic(
                "setting.refresh",
                title: "Refresh Speed (Performance Control)",
                what: "Controls how often ClearTask reads fresh CPU, Memory, Disk, and process stats.",
                why: "Slower updates save a little extra battery; faster updates help track short spikes.",
                how: "Normal (2s) fits most people. Choose Slow (5s) on long battery sessions, Fast (1s) when troubleshooting, or Paused to freeze.",
                extra: "Low-overhead native macOS APIs are used at every speed — no shell commands run in the background."
            ),
            HelpTopic(
                "setting.low_power",
                title: "Low-Power / Reduced-Motion Mode",
                what: "Simplifies chart fills and skips smooth animations across ClearTask.",
                why: "Uses less graphics work on older Intel Macs, low batteries, or if you prefer calm static displays.",
                how: "Toggle ON anytime — takes effect instantly.",
                extra: "Does not hide any numbers or safety checks."
            ),
            HelpTopic(
                "setting.theme",
                title: "Visual Theme (including AMOLED True Black)",
                what: "Choose System (follows macOS), Light, Dark, or AMOLED True Black (#000000).",
                why: "True Black looks crisp on dark OLED/external displays and reduces screen glare at night.",
                how: "Click any theme button to preview instantly.",
                extra: "Applies across the entire ClearTask window immediately and saves for next launch."
            ),
            HelpTopic(
                "setting.menubar",
                title: "Menu Bar Mini-Monitor",
                what: "Shows a compact live CPU % / Memory % readout near your Mac's clock in the top menu bar.",
                why: "Keep an eye on Mac health anytime without switching windows.",
                how: "Click the menu bar readout to peek at the top 4 heavy apps, pause updates, or reopen ClearTask. Closing the main window keeps the mini-monitor running while this toggle is ON.",
                extra: "Turning this OFF hides the menu bar icon immediately, and closing the main window quits ClearTask cleanly."
            ),
            HelpTopic(
                "setting.units",
                title: "Memory & Size Display Units",
                what: "Chooses whether sizes show automatically (KB / MB / GB), always in GB, or always in MB.",
                why: "Pick GB for quick big-picture reading or MB when comparing smaller helper tasks.",
                how: "Select Auto (recommended), GB, or MB.",
                extra: "Uses standard macOS 1024-based binary units (matching Finder/Activity Monitor labels closely)."
            ),
            HelpTopic(
                "setting.reset",
                title: "Reset All Settings to Defaults",
                what: "Restores all ClearTask preferences (theme, speed, thresholds, toggles) back to fresh defaults.",
                why: "Helpful if you want a clean slate after tweaking options.",
                how: "Click Reset to Defaults and confirm inside the dialog.",
                extra: "Only resets ClearTask's own preferences — never touches macOS settings, apps, or personal files. Cancel stops it immediately.",
                isRisky: true
            ),

            // Menu Bar
            HelpTopic(
                "menubar.popover",
                title: "Menu Bar Mini-Monitor",
                what: "A quick glance popover showing overall health, CPU, Memory Pressure, and top 4 heaviest apps.",
                why: "Check why your fan just spun up in 1 second without opening a full window.",
                how: "Click Open ClearTask for the full dashboard, Pause/Resume to freeze updates, or Quit ClearTask to exit completely.",
                extra: "Updates pause automatically when ClearTask is paused."
            ),

            // Permissions & Build Info
            HelpTopic(
                "about.permissions",
                title: "Permissions & macOS Limits",
                what: "Explains honestly what a standard non-admin Mac app can and cannot inspect or control.",
                why: "No hidden surprises when a root service refuses to quit or shows limited counters.",
                how: "ClearTask works out-of-the-box with zero Full Disk Access or Admin passwords. Only Notifications ask permission if you turn on Alerts.",
                extra: "Cannot force-quit root/SIP processes without admin privileges. On Apple Silicon, exact per-process GPU % is restricted by macOS. Note: updating to a renamed version-stamped .app file may cause macOS to ask for Notification permission once again."
            ),
            HelpTopic(
                "about.unsigned",
                title: "Local / Ad-Hoc Signed Build Note",
                what: "Local and open-source builds compiled without a paid Apple Developer certificate use ad-hoc code signing.",
                why: "If copied to another Mac, macOS Gatekeeper may ask you to confirm opening it the first time.",
                how: "Right-click the app → Open, or visit System Settings → Privacy & Security → Open Anyway.",
                extra: "Zero hidden code — you can inspect and compile directly from the readable Swift source files in this repository."
            ),
            HelpTopic(
                "about.track",
                title: "Build Track & Attribution",
                what: "Shows who built this copy, which release track it belongs to, and exact version/build.",
                why: "Confirms authenticity and distinguishes Personal builds from Public Open-Source builds.",
                how: "Use Copy System Info to share exact version/build details if needed.",
                extra: "\(AppInfo.releaseTrack) track build compiled offline. No remote website or telemetry endpoint is contacted."
            ),
            HelpTopic(
                "data.quality",
                title: "Live Data Quality & Freshness",
                what: "Shows whether the numbers on screen are Calibrating, Live, Delayed, Stale, or Paused — plus how many seconds ago the last scan finished.",
                why: "Prevents old or paused readings from ever looking like fresh 0% activity.",
                how: "Green Live means readings are arriving normally. Amber Delayed or Red Stale means a scan took longer or monitoring fell behind — click Refresh Now if needed.",
                extra: "The very first reading after opening ClearTask calibrates delta counters (CPU %, Disk speed, Internet speed) for one tick before showing live rates."
            ),
            HelpTopic(
                "metric.self_overhead",
                title: "ClearTask Self-Overhead",
                what: "Measures ClearTask's own CPU %, Active Memory footprint, and milliseconds spent per refresh scan.",
                why: "A task manager should never slow your Mac down while watching it.",
                how: "Check this readout after changing Refresh Speed (1s vs 2s vs 5s). If you want even less background work on battery, pick Slow (5s) or enable Low-Power mode.",
                extra: "Measured directly on ClearTask's own Process ID using Apple's native resource usage APIs."
            ),
            HelpTopic(
                "apps.restricted_count",
                title: "Restricted System / Root Processes",
                what: "Counts how many running processes denied deep disk/energy counters under standard non-admin macOS permissions.",
                why: "Explains honestly why a few root or System Integrity Protection (SIP) items show limited metrics instead of pretending they use 0 KB/s.",
                how: "No action needed — ClearTask intentionally runs as a standard user without asking for admin passwords.",
                extra: "Basic names and memory (when permitted) still display safely without crashing."
            ),
            HelpTopic(
                "charts.calibrating",
                title: "Calibrating Chart",
                what: "ClearTask waits for at least 2 live samples before drawing a line chart.",
                why: "Prevents misleading flat zero lines right after launch or immediately after pressing Clear History.",
                how: "Wait one refresh tick (1–5 seconds) for the chart line to begin moving.",
                extra: "Zero data leaves your Mac; chart history lives only in memory while ClearTask is open."
            ),
            HelpTopic(
                "explain.score",
                title: "Mac Health Score (0–100)",
                what: "A transparent 0–100 health number combining Processor (30%), Memory Pressure (30%), Free Storage (15%), Thermal State (15%), and Power/Uptime (10%).",
                why: "Gives an instant everyday score AND shows exactly which piece moved the number.",
                how: "80–100 = Calm (Green), 55–79 = Busy (Amber), 0–54 = Heavy (Red). Read the 5 small sub-score pills below the headline.",
                extra: "Not a secret black box — weights are fixed, local, and tested automatically."
            ),
            HelpTopic(
                "explain.whats_changed",
                title: "What's Changed? (Baseline Comparison)",
                what: "Compares your earlier calm/recent average against live readings right now.",
                why: "Helps tell the difference between normal background activity and a sudden spike.",
                how: "Keep ClearTask open for ~8 readings (about 16–20 seconds) so it can build a meaningful baseline.",
                extra: "Stored only in temporary memory while ClearTask is open; clears on quit or Clear History."
            ),
            HelpTopic(
                "explain.root_cause",
                title: "Root Cause Confidence & Evidence",
                what: "Every finding shows how confident ClearTask is (Low / Medium / High), how long it has lasted, and the supporting numbers.",
                why: "Stops you from closing a harmless app during a brief 2-second launch spike.",
                how: "Focus first on High confidence + Sustained findings. Read the suggested safe step before acting.",
                extra: "Never auto-quits anything — you always stay in control."
            ),
            HelpTopic(
                "explain.verification",
                title: "Before-and-After Verification",
                what: "After you quit an app through ClearTask, ClearTask watches CPU, Memory, and Pressure for 90 seconds.",
                why: "Tells you honestly whether closing that app actually solved the slowdown.",
                how: "Quit an app via Quit Gently or Force Quit, then glance at the verification card in Overview or Advisor.",
                extra: "If nothing improved, another app or macOS background task may be the real cause. Dismiss anytime."
            ),
            HelpTopic(
                "apps.profile",
                title: "App Behavior Profile",
                what: "A mini rolling history for each app: average/peak CPU, average/peak memory, helper count, and whether it looks unusual right now.",
                why: "High memory alone is often normal — comparing an app against its own history is much smarter.",
                how: "Click the small waveform icon on any row in Apps & Tasks to inspect that app's rolling profile.",
                extra: "Needs at least 6 readings before flagging anything unusual."
            ),
            HelpTopic(
                "charts.timeline",
                title: "Performance Timeline (2m / 15m / 1h / 24h)",
                what: "Switches Live Charts between raw 2-minute ticks and smoothed 15-minute, 1-hour, and 24-hour rolling buckets.",
                why: "Spots long-running leaks or heat waves that disappear off a tiny 2-minute graph.",
                how: "Click any time range button above the charts. Longer ranges fill up automatically the longer ClearTask stays open.",
                extra: "Uses a tiny in-memory ring buffer (<100 KB RAM) with zero disk clutter."
            ),
            HelpTopic(
                "setting.experience_mode",
                title: "Everyday vs. Technical Mode",
                what: "Everyday Mode uses friendly plain-English labels. Technical Mode adds PIDs, thread counts, active network interfaces, scan duration (ms), and UNIX names.",
                why: "Lets beginners stay clutter-free while IT pros and developers get deeper facts in one click.",
                how: "Switch anytime — underlying accuracy and measurements stay identical in both modes.",
                extra: "Saved locally on this Mac."
            ),
            HelpTopic(
                "nav.diagnostics",
                title: "Diagnostics Hub",
                what: "Combines the 6-Step Mac Performance Check, Battery Intelligence, read-only Storage Intelligence, Diagnostic Report Export, and JSON Report Compare.",
                why: "Perfect when saving a snapshot for yourself or IT support without sharing live private data.",
                how: "Switch between the 5 tabs at the top of Diagnostics.",
                extra: "Nothing uploads anywhere and nothing deletes files automatically."
            ),
            HelpTopic(
                "nav.privacy",
                title: "Privacy & Trust Center",
                what: "Explains transparently what ClearTask reads, never reads, stores locally, and which permissions it uses.",
                why: "Lets you verify ClearTask's 100% offline promise yourself instead of taking our word for it.",
                how: "Read the tables or run the optional lsof command in Terminal to confirm zero open internet sockets.",
                extra: "ClearTask contains zero network client code, analytics SDKs, or cloud accounts."
            ),
            HelpTopic(
                "diag.six_step",
                title: "6-Step Mac Performance Check",
                what: "Walks cleanly through Processor, Memory & Swap, Storage, Thermal State, Background/Startup, and overall verdict.",
                why: "Gives a calm checklist instead of guessing which tab to inspect first.",
                how: "Click Run Full Check to refresh all 6 steps using live readings right now.",
                extra: "100% read-only; takes a fraction of a second."
            ),
            HelpTopic(
                "diag.battery",
                title: "Battery Intelligence (Measured vs. Estimated)",
                what: "Shows measured AppleSmartBattery hardware stats (charge, cycle count, max/design mAh, health %) separately from estimated app Power Drain.",
                why: "Keeps real hardware measurements honest instead of claiming exact per-app wattage.",
                how: "Click Refresh Battery Info on MacBooks. Desktop Macs show Wall Power (AC).",
                extra: "macOS may restrict certain raw battery keys on some configurations — unavailable values show cleanly instead of fake numbers."
            ),
            HelpTopic(
                "diag.storage",
                title: "Storage Intelligence (Read-Only)",
                what: "On-demand scan showing folder sizes inside your home folder (Downloads, Desktop, Movies, Pictures, Caches, Logs, App Support, Trash).",
                why: "Spots big folders safely without running heavy background scans while monitoring.",
                how: "Click Scan My Storage, inspect safety tags, then click Show in Finder to review anything yourself.",
                extra: "Strict read-only: ClearTask never deletes files. Very large folders stop safely at 25,000 files and mark \"Partial\". Folders like Pictures/App Support are tagged Caution.",
                isRisky: false
            ),
            HelpTopic(
                "diag.export",
                title: "One-Click Diagnostic Report Export",
                what: "Saves a local HTML, TXT, or JSON snapshot containing your Health Score, 6-step check, battery summary, and top apps.",
                why: "Easy to keep for your own records or send to IT support.",
                how: "Pick a format, review the live Preview below, then click Save Report... to pick where to save it.",
                extra: "Saved purely on disk via macOS Save dialog. Never uploaded anywhere."
            ),
            HelpTopic(
                "diag.redact",
                title: "Hide Username & Home Path (Privacy Redaction)",
                what: "Masks your Mac account username and /Users/<name> path inside the preview and exported file.",
                why: "Lets you safely share a diagnostic report with support without revealing personal account info.",
                how: "Leave ON (recommended) before clicking Save Report.... Toggle OFF only if you need exact paths for personal notes.",
                extra: "Redaction updates the live Preview immediately so you see exactly what will be saved."
            ),
            HelpTopic(
                "privacy.verify",
                title: "Verify Offline Operation Yourself",
                what: "A standard macOS Terminal command (lsof) that checks whether ClearTask has any active network connections.",
                why: "Gives independent proof that ClearTask runs 100% offline.",
                how: "Click Copy Check Command, paste into Terminal while ClearTask is open — empty output confirms zero network sockets.",
                extra: "Read-only command; changes nothing on your Mac."
            ),
            HelpTopic(
                "setting.dashboard_custom",
                title: "Customize Overview Dashboard",
                what: "Lets you reorder or hide the 4 main metric cards and toggle the quick info strip, mini CPU chart, or Top 5 apps list.",
                why: "Keeps Overview calm and focused on the numbers you care about most.",
                how: "Use the ↑ / ↓ arrows to reorder cards or uncheck ones you want tucked away. Click Reset Layout anytime.",
                extra: "ClearTask keeps at least 1 card visible so Overview is never blank. Hiding a card does not stop monitoring or Alerts."
            ),
            HelpTopic(
                "setting.larger_text",
                title: "Larger Text (Readability Mode)",
                what: "Increases dynamic text sizes across ClearTask for easier reading on high-resolution or smaller MacBook screens.",
                why: "Makes Everyday labels, explanations, and alerts comfortable from farther back.",
                how: "Toggle ON or OFF anytime inside Settings → Appearance.",
                extra: "Saved locally on this Mac. Works alongside macOS System Settings → Accessibility zoom and VoiceOver."
            ),
            HelpTopic(
                "setting.shortcuts",
                title: "Keyboard Shortcuts",
                what: "Quick Command-key shortcuts for jumping between screens, opening Settings or the End-User Guide, and pausing or refreshing monitoring.",
                why: "Speeds up navigation without reaching for the trackpad or mouse.",
                how: "Press Cmd+1..6 for main views and User Guide, Cmd+, for Settings, Shift+Cmd+? for Help → End-User Guide, Cmd+R to refresh, or Cmd+P to pause/resume.",
                extra: "Shortcuts also appear in the macOS top menu bar under ClearTask, Navigate, Monitor, and Help."
            ),
            HelpTopic(
                "insights.worst_moments",
                title: "Worst Moments Today (Session Recorder)",
                what: "Automatically remembers the 5 lowest Health Score dips during this session (grouped by 60-second windows).",
                why: "Helps you see what slowed your Mac down 20 minutes ago even after everything looks calm again.",
                how: "Open Explain My Mac to review timestamps, CPU %, Memory Pressure, Thermal State, and the top app during each dip.",
                extra: "Lives only in memory while ClearTask is open and clears when you quit."
            ),
            HelpTopic(
                "diag.sleep_drain",
                title: "Sleep / Overnight Battery Drain Tracker",
                what: "Measures battery % change between macOS sleep and wake events while ClearTask is open.",
                why: "Spots MacBooks losing lots of battery overnight with the lid closed.",
                how: "Leave ClearTask running when closing the lid, then check Diagnostics → Battery after waking up.",
                extra: "Uses standard macOS sleep/wake notifications (zero sudo/admin needed). Reports measured % drop honestly without guessing exact daemon names."
            ),
            HelpTopic(
                "tips.process_lookup",
                title: "What Is This Process? Lookup",
                what: "Offline plain-English dictionary for common cryptic macOS names you might spot in Activity Monitor or Terminal.",
                why: "Helps you know immediately whether something is safe to ignore or an app you opened.",
                how: "Type names like \"bird\", \"mds_stores\", \"trustd\", \"WindowServer\", or \"kernel_task\".",
                extra: "Works 100% offline even when that process isn't currently running."
            ),
            HelpTopic(
                "diag.compare",
                title: "Compare Two Saved JSON Reports",
                what: "Loads two earlier/later ClearTask JSON diagnostic exports and highlights Health Score, CPU, Memory, and Storage shifts.",
                why: "Great for checking whether removing startup apps, closing tabs, or a macOS update actually helped.",
                how: "Export JSON reports from Diagnostics → Export Report, then pick Earlier (A) and Later (B) here.",
                extra: "Files are read strictly locally; nothing is uploaded anywhere."
            ),
            HelpTopic(
                "diag.external_drives",
                title: "Mounted Disks & External Drives",
                what: "Lists internal SSD(s), extra partitions, USB drives, SD cards, external SSDs, and mounted disk images with free-space warnings.",
                why: "Full internal or external drives can slow macOS Swap, backups, or Time Machine.",
                how: "Click Refresh Drives anytime after plugging in a drive. Click Show in Finder to inspect or eject safely.",
                extra: "Read-only — skips duplicate /System/Volumes/* APFS mounts and never auto-ejects or modifies files."
            ),
            HelpTopic(
                "charts.network_state",
                title: "Network Connection State",
                what: "Shows whether your Mac is on Wi-Fi, Ethernet, Hotspot, Offline, or Low Data Mode — and labels multiple active interfaces via NWPathMonitor.",
                why: "Explains slow cloud syncs or delayed macOS updates without blaming your apps.",
                how: "Uses Apple's local NWPathMonitor API automatically.",
                extra: "Reads path status flags and interface types only — never inspects websites, URLs, IP traffic, or personal data."
            ),
            HelpTopic(
                "setting.persist_trends",
                title: "Opt-In Local 7-Day Trend Storage",
                what: "Saves downsampled 10-minute CPU/Memory/Swap snapshots locally so your 24-hour chart survives quitting or restarting.",
                why: "Helps spot slow leaks that build up across several days.",
                how: "OFF by default. Toggle ON to save to ~/Library/Application Support/ClearTask/trends_7d.json. Click Delete Saved History anytime.",
                extra: "Auto-pruned to 7 days (~<200 KB), saved with owner-only 0600 permissions, zero cloud sync."
            ),
            HelpTopic(
                "explain.safe_restart",
                title: "Safe Restart Checklist & Frozen App Rescue",
                what: "A calm checklist of open apps to save before restarting, plus plain-English steps for frozen apps (Wait 60s → Quit Gently → Cmd+Option+Esc).",
                why: "Restarting once every 1–2 weeks clears tired helpers safely without losing unsaved work.",
                how: "Check off each app once saved, then restart normally via Apple menu → Restart.",
                extra: "ClearTask NEVER forces a restart or closes your apps automatically."
            ),
            HelpTopic(
                "safety.pid_revalidate",
                title: "PID & Start-Time Revalidation Guard",
                what: "Double-checks the exact Process ID, kernel start timestamp, and process name RIGHT BEFORE sending Quit or Force Quit.",
                why: "If an app closes while the confirmation dialog is open and macOS reuses its PID for a different app, ClearTask refuses to touch the new app.",
                how: "Runs automatically on every Quit Gently and Force Quit confirmation — zero setup required.",
                extra: "Any blocked attempt is explained clearly and logged inside Privacy & Trust → Action Safety Log."
            ),
            HelpTopic(
                "safety.action_log",
                title: "Local Action Safety Log",
                what: "In-memory record of Quit Gently, Force Quit, Blocked (Protected / PID Reused), and Denied (EPERM) events during this session.",
                why: "Gives transparent proof of what ClearTask did — and what safety rules stopped.",
                how: "Review timestamps and outcomes inside Privacy & Trust Center.",
                extra: "Stored only in RAM while ClearTask is open; cleared automatically on quit."
            ),
            HelpTopic(
                "explain.data_confidence",
                title: "Health Score Data Confidence",
                what: "Rates how complete the live readings behind the 0–100 Health Score are: High, Medium, or Low.",
                why: "Prevents missing or restricted measurements from silently turning into fake 100/100 healthy scores.",
                how: "Missing metrics (such as unreadable storage totals) are excluded rather than assumed healthy, and restricted root/SIP counts lower confidence honestly.",
                extra: "Normal busy workloads are not treated as broken just because CPU rises briefly."
            ),
            HelpTopic(
                "explain.correlation",
                title: "Correlated Signals & Evidence Timestamp",
                what: "Shows which live signals point to the same app together (e.g., Sustained CPU + High Disk I/O + Thermal Warm) and the exact time observed.",
                why: "Stops ClearTask from blaming a random app based on one isolated spike.",
                how: "Findings with multiple matching signals over sustained readings earn High confidence; short or limited-visibility readings stay Medium or Low.",
                extra: "Apps growing in memory while Memory Pressure remains Green trigger a calm info notice instead of a warning."
            ),
            HelpTopic(
                "diag.storage_drilldown",
                title: "Storage Drill-Down & Scan Completeness",
                what: "Lists largest individual files, old downloads untouched for 30+ days, and clearly states whether the scan finished completely or hit the 25,000-file folder cap or 60-file SHA-256 duplicate cap.",
                why: "Helps you spot big space users quickly without crawling your whole drive blindly.",
                how: "Click Show in Finder next to any item to review it yourself.",
                extra: "Strictly read-only — ClearTask never deletes files or requests Full Disk Access."
            ),
            HelpTopic(
                "diag.duplicates",
                title: "Duplicate File Candidates (Read-Only)",
                what: "Finds identical copies (1 MB – 250 MB) inside Downloads, Desktop, Movies, and Documents by matching exact byte size and streaming SHA-256 hash.",
                why: "Old duplicate installers or exports often waste gigabytes silently.",
                how: "Click Show next to each copy to inspect its folder in Finder before keeping the one you want.",
                extra: "Identification only — capped at 60 candidate files hashed per scan to stay gentle on SSDs and battery. Never deletes automatically."
            ),
            HelpTopic(
                "nav.guide",
                title: "Version-Matched End-User Guide",
                what: "Complete in-app guide automatically stamped with your exact installed Version, Build, Architecture, and What's New.",
                why: "Gives step-by-step help for installing, upgrading, uninstalling, and using every feature offline.",
                how: "Open anytime via Sidebar → User Guide or Help → End-User Guide (Shift + Cmd + ?). Click Save Guide (.md) to keep a copy.",
                extra: "100% offline. Updated on every ClearTask release."
            ),
            HelpTopic(
                "setting.monitoring_mode",
                title: "Monitoring Mode (Eco vs. Classic)",
                what: "Lets you choose between Eco Smart-Throttled (default) and Classic Direct Polling.",
                why: "Eco reduces CPU and RAM by caching running apps & slow sensors (10s), throttling self-overhead text (10s), pausing the header clock when Paused, and using crisp non-animated bars/lines. Classic refreshes every sensor on every tick with full animations and chart fills.",
                how: "Leave Eco ON for laptops and everyday use, or switch to Classic if you prefer every-tick sensor reads on a plugged-in desktop.",
                extra: "Both modes keep the exact same accuracy for live CPU, Memory Pressure, and process lists, and manual Refresh (Cmd + R) always updates immediately."
            ),
            HelpTopic(
                "setting.custom_palette",
                title: "Accent Colors & Full Custom Palette",
                what: "Lets you pick from 10 quick-select themes (including AMOLED True Black #000000), 8 accent swatches, or customize every individual surface/text/border color.",
                why: "Tailors contrast, warmth, and night readability to your eyes and display.",
                how: "Click any preset or accent swatch, or expand Customize Full Color Palette to tweak Window, Sidebar, Card, Border, Primary Text, Secondary Text, and Accent using macOS color pickers.",
                extra: "Saved privately on this Mac via UserDefaults. A live readability warning alerts you if text-vs-card contrast drops below 4.5:1. Undo anytime with Reset Custom Colors."
            ),
            HelpTopic(
                "setting.auto_slow",
                title: "Auto-Slow When Hidden or Low Battery",
                what: "Automatically slows refresh polling to every 5 seconds when ClearTask's window is minimized, hidden, closed to the Menu Bar, or battery drops below 20%.",
                why: "Saves MacBook battery whenever you are not actively watching live graphs.",
                how: "Leave ON (recommended). If High-Usage Alerts are enabled, ClearTask keeps your chosen faster speed so alerts stay responsive.",
                extra: "Switches back to your normal speed automatically the moment you reopen ClearTask or plug in."
            ),
            HelpTopic(
                "setting.menubar_only",
                title: "Start in Menu Bar Only",
                what: "Launches ClearTask quietly into the top menu bar icon without popping open the main window on startup.",
                why: "Great if you want overnight sleep drain tracking or quick CPU/RAM peeking without cluttering your Dock.",
                how: "Requires Menu Bar Mini-Monitor ON. Click the menu bar readout → Open (or reopen ClearTask) to show the main window anytime.",
                extra: "Strictly OFF by default so first-time users always see the dashboard."
            ),
            HelpTopic(
                "setting.start_at_login",
                title: "Start ClearTask at Login (macOS SMAppService)",
                what: "Opt-in toggle registering ClearTask with Apple's official Login Items service so it opens automatically when you sign in.",
                why: "Useful for continuous Sleep Drain tracking without launching manually after every reboot.",
                how: "Toggle ON only if desired; macOS may ask you to approve inside System Settings → General → Login Items.",
                extra: "Zero admin password, zero LaunchAgent plist files. Because versioned .app filenames change path on upgrades, re-enable once after installing a newer build."
            ),
            HelpTopic(
                "setting.saved_palettes",
                title: "Saved Custom Color Presets (.json)",
                what: "Lets you name and save up to 10 custom color themes locally, switch between them in one click, or export/import a tiny hex .json file.",
                why: "Keep separate day, night, and presentation palettes without losing tweaks.",
                how: "Customize colors above, type a name, and click Save Current Palette. Export .json saves locally; Import Palette (.json) loads a saved file.",
                extra: "Stored only on your Mac via UserDefaults. Reset to Defaults leaves your saved presets intact."
            )
        ]

        // Map tip help keys to dedicated plain-English popovers
        for tip in AppInfo.tips {
            list.append(
                HelpTopic(
                    tip.helpKey,
                    title: tip.title,
                    what: tip.summary,
                    why: "Understanding this helps you make safe, calm choices instead of stopping important system items.",
                    how: tip.details,
                    extra: "Example: \(tip.example)"
                )
            )
        }

        return Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }()

    static func topic(for id: String) -> HelpTopic {
        topics[id] ?? fallback
    }
}
