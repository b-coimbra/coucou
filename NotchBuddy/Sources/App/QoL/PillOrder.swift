#if !APPSTORE
import Foundation

// MARK: - Attention-first pill order (pure logic, tested by scripts/test-qol.sh)
// Which pills want a look, how soon, and the order the island lists them in. The first four
// reasons are the notch glance's own (GlanceRank). No AppKit, no AppState.

/// Why a pill comes first. Lower comes earlier.
enum PillAttention: Int, Comparable, Sendable {
    /// An agent is stopped until you answer. Approvals first.
    case approval = 0
    case question = 1
    /// A meeting starting within 10 minutes, or just started
    case meetingSoon = 2
    case failingCI = 3
    /// The pill's badge: something failed, there is news, something finished
    case error = 4
    case news = 5
    case finished = 6

    static func < (a: PillAttention, b: PillAttention) -> Bool { a.rawValue < b.rawValue }

    /// The glance's reasons that put a pill first; the rest of the glance is no news.
    init?(glance rank: GlanceRank) {
        switch rank {
        case .approval:    self = .approval
        case .question:    self = .question
        case .meetingSoon: self = .meetingSoon
        case .failingCI:   self = .failingCI
        case .reviews, .meetingLater, .message, .ci, .slack, .jira, .usage: return nil
        }
    }
}

/// What the sort needs to know about one pill.
struct PillFacts: Equatable, Sendable {
    enum Badge: Equatable, Sendable { case approval, error, finished }

    let id: String
    /// A coding tool or an agent: its amber dot means something waits for you. On a service
    /// pill the same dot only means there is news.
    var isAgent = false
    /// Waiting for a permission
    var wantsApproval = false
    /// Waiting for an answer, or a session popped out of its client's pill because it waits
    var wantsAnswer = false
    var badge: Badge?
}

enum PillOrder {
    /// The pills that want a look, each with its most urgent reason. `glance` holds the notch
    /// glance's items, whatever is switched on or shown beside the notch.
    static func attention(pills: [PillFacts], glance: [GlanceItem]) -> [String: PillAttention] {
        var result: [String: PillAttention] = [:]
        let known = Set(pills.map(\.id))
        func raise(_ id: String, _ reason: PillAttention) {
            guard known.contains(id) else { return }
            result[id] = min(result[id] ?? reason, reason)
        }
        for pill in pills {
            if pill.wantsApproval { raise(pill.id, .approval) }
            if pill.wantsAnswer { raise(pill.id, .question) }
            switch pill.badge {
            case .approval?: raise(pill.id, pill.isAgent ? .question : .news)
            case .error?:    raise(pill.id, .error)
            case .finished?: raise(pill.id, .finished)
            case nil:        break
            }
        }
        for item in glance {
            if let reason = PillAttention(glance: item.rank) { raise(item.pillId, reason) }
        }
        return result
    }

    /// The main pill first, then those that want a look, the most urgent first, then the
    /// rest. Pills with the same reason, and those with none, keep the order they came in.
    static func sorted<T>(_ items: [T], id: (T) -> String, main: String,
                          attention: [String: PillAttention]) -> [T] {
        let last = Int.max
        func key(_ item: T) -> Int {
            let name = id(item)
            if name == main { return -1 }
            return attention[name]?.rawValue ?? last
        }
        return items.enumerated()
            .sorted { (key($0.element), $0.offset) < (key($1.element), $1.offset) }
            .map(\.element)
    }

    /// The list as it was when the pointer came onto it: nothing moves under the pointer.
    /// Pills that are gone drop out; new ones go at the end.
    static func holding<T>(_ held: [T], current: [T], id: (T) -> String) -> [T] {
        let live = Set(current.map(id))
        let known = Set(held.map(id))
        return held.filter { live.contains(id($0)) } + current.filter { !known.contains(id($0)) }
    }
}
#endif
