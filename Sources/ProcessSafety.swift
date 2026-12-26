import Foundation

struct TerminationTarget: Identifiable {
    let id = UUID()
    let pid: Int32
    let expectedStartSec: UInt64
    let expectedStartUSec: UInt64
    let expectedRawName: String
    let displayName: String
    let isProtected: Bool
    let isForce: Bool
}

enum TerminationCheckOutcome: Equatable {
    case safeToProceed
    case blockedProtected(String)
    case blockedProcessGone(String)
    case blockedPIDReused(String)
    case blockedNameMismatch(String)
}

struct ActionAuditEntry: Identifiable, Equatable {
    let id = UUID()
    let timestamp: Date
    let actionLabel: String // "Quit Gently" or "Force Quit"
    let targetName: String
    let pid: Int32
    let resultLabel: String // "Sent", "Blocked (Protected)", "Blocked (PID Reused)", "Denied (EPERM)", "Failed"
    let detail: String
}

enum ProcessSafety {
    /// Revalidates process identity immediately before calling terminate()/kill()
    /// to close the PID-reuse race window while a confirmation dialog is open.
    static func validateBeforeTermination(
        target: TerminationTarget,
        liveStartSec: UInt64?,
        liveStartUSec: UInt64?,
        liveRawName: String?
    ) -> TerminationCheckOutcome {
        if target.isProtected || target.pid <= 1 {
            return .blockedProtected(
                "\(target.displayName) is a protected macOS system service. ClearTask blocked stopping it to protect your Mac."
            )
        }

        guard let liveSec = liveStartSec, let liveUSec = liveStartUSec, let liveName = liveRawName else {
            return .blockedProcessGone(
                "\(target.displayName) (PID \(target.pid)) already closed before you confirmed, so no action was sent."
            )
        }

        if target.expectedStartSec > 0 &&
           (liveSec != target.expectedStartSec || liveUSec != target.expectedStartUSec) {
            return .blockedPIDReused(
                "Safety stop: macOS already reused PID \(target.pid) for another process (\(liveName)). ClearTask aborted so the wrong app was NOT closed."
            )
        }

        if !target.expectedRawName.isEmpty &&
           !liveName.isEmpty &&
           liveName.caseInsensitiveCompare(target.expectedRawName) != .orderedSame {
            return .blockedNameMismatch(
                "Safety stop: PID \(target.pid) now belongs to \"\(liveName)\" instead of \"\(target.expectedRawName)\". Action cancelled."
            )
        }

        return .safeToProceed
    }

    static func appendAudit(
        existing: [ActionAuditEntry],
        entry: ActionAuditEntry,
        maxCount: Int = 50
    ) -> [ActionAuditEntry] {
        var copy = existing
        copy.insert(entry, at: 0)
        if copy.count > maxCount {
            copy = Array(copy.prefix(maxCount))
        }
        return copy
    }
}
