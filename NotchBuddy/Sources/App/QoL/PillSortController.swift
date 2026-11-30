#if !APPSTORE
import Combine
import Foundation

/// Keeps `AppState.pillAttention` up to date from what the other features already know, and
/// holds the list still while the pointer is on it. It reads no source of its own and has no
/// timer: it looks again when something changes, and on the meeting watcher's own tick.
/// Turned off, nothing is watched and the island keeps the pills' own order.
@MainActor
final class PillSortController {
    static let shared = PillSortController()

    private var subscriptions: Set<AnyCancellable> = []
    private var isOn = false
    private var refreshQueued = false

    private init() {}

    /// Called at launch and whenever the setting changes.
    func apply() {
        let on = QoLSettings.attentionFirst
        guard on != isOn else { return }
        isOn = on
        if on {
            watch()
            refresh()
        } else {
            subscriptions = []
            release()
            AppState.shared.setIfChanged(\.pillAttention, nil)
            AppState.shared.revealFocusedPill()
        }
    }

    /// The pointer came onto the list of pills (or left it): nothing moves meanwhile.
    func hold(_ on: Bool) {
        guard on, isOn else { return release() }
        let state = AppState.shared
        if state.pillOrderHold == nil { state.pillOrderHold = state.listedCells }
    }

    func release() {
        AppState.shared.setIfChanged(\.pillOrderHold, nil)
    }

    private func watch() {
        let state = AppState.shared
        let changes: [AnyPublisher<Void, Never>] = [
            // Steps arrive all the time: only what the order depends on counts.
            state.$tasks.map { $0.map(Self.facts) }.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
            state.$pendingApproval.map { _ in }.eraseToAnyPublisher(),
            state.$waitingQuestions.map { _ in }.eraseToAnyPublisher(),
            state.$grokBotPending.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
            state.$mainPillId.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
            DevFlowStore.shared.$myPRs.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
            DayStore.shared.$meeting.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
        ]
        // Publishers speak before the value is stored: looked at on the next turn, once.
        Publishers.MergeMany(changes)
            .sink { [weak self] _ in self?.queueRefresh() }
            .store(in: &subscriptions)
    }

    private func queueRefresh() {
        guard !refreshQueued else { return }
        refreshQueued = true
        DispatchQueue.main.async { [weak self] in
            self?.refreshQueued = false
            self?.refresh()
        }
    }

    func refresh() {
        guard isOn else { return }
        let state = AppState.shared
        var pills = state.tasks.map(Self.facts)
        let approval = state.pendingApproval?.pillId
        let questions = Set(state.waitingQuestions.map(\.displayPill))
        for i in pills.indices {
            if pills[i].id == approval { pills[i].wantsApproval = true }
            if questions.contains(pills[i].id) { pills[i].wantsAnswer = true }
        }
        // The notch glance's own reading of Grok Bot, the pull requests and the meeting.
        let now = Date()
        var input = GlanceInputs()
        input.pills = Set(pills.map(\.id))
        input.myPRs = DevFlowStore.shared.myPRs
        input.meeting = DayStore.shared.meeting
        input.grokApprovals = state.grokBotPending.filter { $0.kind == .approval }.count
        input.grokQuestions = state.grokBotPending.count - input.grokApprovals

        let attention = PillOrder.attention(pills: pills, glance: Glance.items(input, now: now))
        guard state.pillAttention != attention else { return }
        state.pillAttention = attention
        // Closed, the island opens next time on the page of the pills that want a look.
        if state.mode != .expanded { state.revealFocusedPill() }
    }

    private static func facts(_ task: AgentTask) -> PillFacts {
        let category = PillCatalog.definition(for: task.id)?.category
        let badge: PillFacts.Badge? = switch task.pillBadge {
        case .approval?: .approval
        case .error?:    .error
        case .finished?: .finished
        case nil:        nil
        }
        return PillFacts(id: task.id,
                         isAgent: category.map { $0 == .workspace || $0 == .agent } ?? (task.source != .n8n),
                         wantsApproval: task.state == .approval,
                         wantsAnswer: task.state == .question || task.id != task.pill,
                         badge: badge)
    }
}
#endif
