import Foundation

enum DashboardCardID: String, CaseIterable, Identifiable, Codable {
    case processor = "processor"
    case memory = "memory"
    case energy = "energy"
    case diskNet = "diskNet"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .processor: return "Processor Power"
        case .memory: return "Active Memory"
        case .energy: return "Power Drain (Estimate)"
        case .diskNet: return "Disk & Internet"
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
