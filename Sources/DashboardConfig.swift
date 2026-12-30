import Foundation

enum DashboardCardID: String, CaseIterable, Identifiable, Codable {
    case processor = "processor"
    case memory = "memory"
    case disk = "disk"
    case network = "network"
    case energy = "energy"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .processor: return "Processor Power"
        case .memory: return "Active Memory"
        case .disk: return "Disk & Drives"
        case .network: return "Internet & Networks"
        case .energy: return "Live Power & Drain"
        }
    }
}

struct DashboardLayout: Codable, Equatable {
    var cardOrder: [DashboardCardID]
    var hiddenCards: [DashboardCardID]
    var showSecondaryStrip: Bool
    var showLiveChart: Bool
    var showTopApps: Bool

    static let defaultLayout = DashboardLayout(
        cardOrder: DashboardCardID.allCases,
        hiddenCards: [],
        showSecondaryStrip: true,
        showLiveChart: true,
        showTopApps: true
    )

    var visibleCardsInOrder: [DashboardCardID] {
        let normalized = normalizedOrder()
        let visible = normalized.filter { !hiddenCards.contains($0) }
        return visible.isEmpty ? [normalized[0]] : visible
    }

    func normalizedOrder() -> [DashboardCardID] {
        var result: [DashboardCardID] = []
        for card in cardOrder where !result.contains(card) {
            result.append(card)
        }
        for card in DashboardCardID.allCases where !result.contains(card) {
            result.append(card)
        }
        return result
    }

    func isVisible(_ card: DashboardCardID) -> Bool {
        !hiddenCards.contains(card)
    }

    func moving(_ card: DashboardCardID, direction: Int) -> DashboardLayout {
        var copy = self
        var order = normalizedOrder()
        guard let idx = order.firstIndex(of: card) else { return copy }
        let target = idx + direction
        guard target >= 0 && target < order.count else { return copy }
        order.swapAt(idx, target)
        copy.cardOrder = order
        return copy
    }

    func togglingVisibility(_ card: DashboardCardID) -> DashboardLayout {
        var copy = self
        copy.cardOrder = normalizedOrder()
        if copy.hiddenCards.contains(card) {
            copy.hiddenCards.removeAll { $0 == card }
        } else {
            // Never allow hiding every single metric card — keep Overview meaningful.
            let visibleCount = copy.cardOrder.filter { !copy.hiddenCards.contains($0) }.count
            guard visibleCount > 1 else { return copy }
            copy.hiddenCards.append(card)
        }
        return copy
    }

    private enum CodingKeys: String, CodingKey {
        case cardOrder, hiddenCards, showSecondaryStrip, showLiveChart, showTopApps
    }

    init(
        cardOrder: [DashboardCardID],
        hiddenCards: [DashboardCardID],
        showSecondaryStrip: Bool,
        showLiveChart: Bool,
        showTopApps: Bool
    ) {
        self.cardOrder = cardOrder
        self.hiddenCards = hiddenCards
        self.showSecondaryStrip = showSecondaryStrip
        self.showLiveChart = showLiveChart
        self.showTopApps = showTopApps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawOrder = (try? c.decode([String].self, forKey: .cardOrder)) ?? []
        let rawHidden = (try? c.decode([String].self, forKey: .hiddenCards)) ?? []
        self.cardOrder = Self.expandLegacy(rawOrder)
        self.hiddenCards = Self.expandLegacy(rawHidden)
        self.showSecondaryStrip = (try? c.decode(Bool.self, forKey: .showSecondaryStrip)) ?? true
        self.showLiveChart = (try? c.decode(Bool.self, forKey: .showLiveChart)) ?? true
        self.showTopApps = (try? c.decode(Bool.self, forKey: .showTopApps)) ?? true
    }

    private static func expandLegacy(_ raw: [String]) -> [DashboardCardID] {
        var out: [DashboardCardID] = []
        for token in raw {
            if token == "diskNet" {
                out.append(.disk)
                out.append(.network)
            } else if let mapped = DashboardCardID(rawValue: token) {
                out.append(mapped)
            }
        }
        return out
    }

    func encode() -> Data? {
        try? JSONEncoder().encode(self)
    }

    static func decode(from data: Data?) -> DashboardLayout {
        guard let data = data,
              var decoded = try? JSONDecoder().decode(DashboardLayout.self, from: data) else {
            return .defaultLayout
        }
        decoded.cardOrder = decoded.normalizedOrder()
        // Deduplicate hidden list and guarantee at least one visible card
        var uniqueHidden: [DashboardCardID] = []
        for h in decoded.hiddenCards where !uniqueHidden.contains(h) {
            uniqueHidden.append(h)
        }
        if uniqueHidden.count >= DashboardCardID.allCases.count {
            uniqueHidden.removeLast()
        }
        decoded.hiddenCards = uniqueHidden
        return decoded
    }
}
