#if !APPSTORE
import AppKit
import Combine

/// Feeds PillPreviewMachine and wakes it when something is due. It shows a card and nothing
/// else: the focus, the island's open and close logic and the pills' dots are left alone.
/// Turned off, nothing is kept and nothing is scheduled.
@MainActor
final class PillPreviewController: ObservableObject {
    static let shared = PillPreviewController()

    /// The pill whose card is previewed
    @Published private(set) var shownId: String?

    private var machine = PillPreviewMachine()
    private var wake: DispatchWorkItem?

    /// After a click: the island's poll then reports where the pointer goes.
    var isMuted: Bool { machine.isMuted }

    private init() {}

    func pill(_ id: String, hovering: Bool) {
        if hovering {
            guard QoLSettings.hoverPreview, canShow else { return }
            run { $0.enterPill(id, at: NSEvent.mouseLocation, now: $1) }
        } else if !machine.isIdle {
            run { $0.exitPill(id, now: $1) }
        }
    }

    func preview(hovering: Bool) {
        guard !machine.isIdle else { return }
        run {
            if hovering { $0.enterPreview(now: $1) } else { $0.exitPreview(now: $1) }
        }
    }

    func pointerLeftIsland() {
        guard !machine.isIdle else { return }
        run { $0.leaveIsland(now: $1) }
    }

    func pointerMoved(to point: CGPoint) {
        guard machine.isMuted else { return }
        run { $0.pointerMoved(to: point, now: $1) }
    }

    /// A pill was chosen (a click, a shortcut, an alert): the preview goes at once.
    func click() {
        guard QoLSettings.hoverPreview else { return }
        run { machine, _ in machine.click(at: NSEvent.mouseLocation) }
    }

    /// The island closed, another view or page came up, or the feature was turned off.
    func close() {
        guard !machine.isIdle else { return }
        run { machine, _ in machine.reset() }
    }

    /// Only over the open island's home, and not over a reply being typed or a drag.
    private var canShow: Bool {
        let state = AppState.shared
        return state.mode == .expanded && state.view == .overview
            && !state.isDraggingBot && !state.fileDragOver
            && !WhatsAppController.shared.composing
    }

    private func run(_ change: (inout PillPreviewMachine, TimeInterval) -> Void) {
        let now = ProcessInfo.processInfo.systemUptime
        change(&machine, now)
        // A pill that left the island takes its card with it.
        machine.keep(only: Set(AppState.shared.tasks.map(\.id)))
        machine.tick(now: now)
        // Between the pointer coming onto a pill and its card being due, things may change.
        if machine.shown != nil && !canShow { machine.reset() }
        if shownId != machine.shown { shownId = machine.shown }
        schedule(after: now)
    }

    private func schedule(after now: TimeInterval) {
        wake?.cancel()
        wake = nil
        guard let due = machine.deadline else { return }
        let item = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.run { _, _ in } }
        }
        wake = item
        // A hair late, so the machine finds it due.
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, due - now) + 0.005, execute: item)
    }
}
#endif
