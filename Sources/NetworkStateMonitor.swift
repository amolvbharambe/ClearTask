import Foundation
import Network

struct NetworkStateSnapshot: Equatable {
    var statusLabel: String = "Checking..."
    var interfaceLabel: String = "—"
    var isConnected: Bool = true
    var isExpensive: Bool = false // Hotspot / metered
    var isConstrained: Bool = false // Low Data Mode
    var plainExplanation: String = "Checking local network path status (no traffic is read or sent)."
}

/// Uses Apple's local NWPathMonitor purely to report connection type and Low Data Mode.
/// Makes zero remote requests and never reads packets, URLs, or personal traffic.
final class NetworkStateMonitor: ObservableObject {
    @Published var state = NetworkStateSnapshot()

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.amolvbharambe.cleartask.netpath", qos: .utility)

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let snap = Self.buildSnapshot(from: path)
            DispatchQueue.main.async {
                self?.state = snap
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }

    private static func buildSnapshot(from path: NWPath) -> NetworkStateSnapshot {
        let connected = path.status == .satisfied
        let statusLabel: String
        switch path.status {
        case .satisfied: statusLabel = "Connected"
        case .unsatisfied: statusLabel = "Offline"
        case .requiresConnection: statusLabel = "Needs Sign-In / Connect"
        @unknown default: statusLabel = "Unknown"
        }

        let iface: String
        if path.usesInterfaceType(.wifi) {
            iface = "Wi-Fi"
        } else if path.usesInterfaceType(.wiredEthernet) {
            iface = "Ethernet"
        } else if path.usesInterfaceType(.cellular) {
            iface = "Cellular / Hotspot"
        } else if path.usesInterfaceType(.loopback) {
            iface = "Loopback"
        } else if connected {
            iface = "Other"
        } else {
            iface = "None"
        }

        let note: String
        if !connected {
            note = "No active network path — cloud sync and updates wait until connected."
        } else if path.isConstrained {
            note = "Low Data Mode is ON — macOS slows background downloads and backups."
        } else if path.isExpensive {
            note = "Connected via a metered/hotspot link — large syncs may use extra mobile data."
        } else {
            note = "Normal \(iface) connection. ClearTask reads only path status — never traffic contents."
        }

        return NetworkStateSnapshot(
            statusLabel: statusLabel,
            interfaceLabel: iface,
            isConnected: connected,
            isExpensive: path.isExpensive,
            isConstrained: path.isConstrained,
            plainExplanation: note
        )
    }
}
