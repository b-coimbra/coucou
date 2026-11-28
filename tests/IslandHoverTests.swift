import Foundation

@main
enum IslandHoverTests {
    @MainActor
    static func main() async throws {
        // Off (default): hovering only peeks, as before.
        let off = IslandStateMachine()
        off.mouseEntered()
        precondition(off.state == .petit)

        // On: hovering a hidden island opens it, leaving folds it after the short delay.
        let on = machine()
        on.mouseEntered()
        precondition(on.state == .home && on.openedByHover)
        on.mouseLeft()
        precondition(on.state == .home)        // folds after the grace period, not at once
        try await waitFor(.petit, on, timeout: 5)
        precondition(!on.openedByHover)

        // Coming back before the delay keeps it open.
        let back = machine()
        back.mouseEntered()
        back.mouseLeft()
        back.mouseEntered()
        try await Task.sleep(for: .milliseconds(600))   // well past the 0.3 s grace period
        precondition(back.state == .home)

        // A click inside turns it into a normal open island: the auto-close delay applies.
        let clicked = machine()
        clicked.homeToPetitDelay = 3
        clicked.mouseEntered()
        clicked.userInteracted()
        clicked.mouseLeft()
        try await Task.sleep(for: .milliseconds(600))   // past the hover grace, far from 3 s
        precondition(clicked.state == .home)
        clicked.homeToPetitDelay = 0.05
        try await waitFor(.petit, clicked, timeout: 5)

        // A pending approval holds the island: hover never opens or folds it on its own.
        let held = machine()
        held.isHeldOpen = { true }
        held.mouseEntered()
        precondition(held.state == .home && !held.openedByHover)
        held.mouseLeft()
        try await Task.sleep(for: .milliseconds(600))
        precondition(held.state == .home)

        // An island opened by an alert keeps the normal delay even with hover on.
        let alert = machine()
        alert.homeToPetitDelay = 3
        alert.openedExternally()
        alert.mouseEntered()
        alert.mouseLeft()
        try await Task.sleep(for: .milliseconds(600))
        precondition(alert.state == .home)

        print("Island open on hover: 6 cases passed")

        previewShows()
        previewCloses()
        previewSwitches()
        previewReached()
        previewAfterClick()
        previewResets()
        try await previewLeavesTheIslandAlone()
        print("Pill hover preview: 7 cases passed")
    }

    // MARK: - Pill hover preview (PillPreviewMachine)

    private static let here = CGPoint(x: 100, y: 100)

    /// A machine showing the card of "a" since `now` = 1, the pointer on its pill.
    private static func showing() -> PillPreviewMachine {
        var m = PillPreviewMachine()
        m.enterPill("a", at: here, now: 0)
        m.tick(now: 1)
        precondition(m.shown == "a")
        return m
    }

    /// The card comes once the pointer has rested on the pill, not before.
    private static func previewShows() {
        let delay = PillPreviewMachine.showDelay
        precondition(delay == 0.35)
        var m = PillPreviewMachine()
        precondition(m.isIdle && m.deadline == nil)
        m.enterPill("a", at: here, now: 10)
        precondition(m.shown == nil && m.deadline == 10 + delay)
        m.tick(now: 10 + delay - 0.01)
        precondition(m.shown == nil)
        // Entering again (the pointer moving on the same pill) doesn't start the wait over.
        m.enterPill("a", at: CGPoint(x: 104, y: 100), now: 10.2)
        precondition(m.deadline == 10 + delay)
        m.tick(now: 10 + delay)
        precondition(m.shown == "a" && m.pending == nil && m.deadline == nil)
        // Resting there longer changes nothing.
        m.tick(now: 100)
        precondition(m.shown == "a")

        // Leaving before the wait is over: nothing ever shows.
        var brief = PillPreviewMachine()
        brief.enterPill("a", at: here, now: 0)
        brief.exitPill("a", now: 0.2)
        brief.tick(now: 5)
        precondition(brief.shown == nil && brief.deadline == nil && brief.isIdle)
    }

    /// Leaving puts the card away after the grace period; coming back within it keeps it.
    private static func previewCloses() {
        let grace = PillPreviewMachine.hideDelay
        var m = showing()
        m.exitPill("a", now: 2)
        precondition(m.shown == "a" && m.deadline == 2 + grace)
        m.tick(now: 2 + grace - 0.01)
        precondition(m.shown == "a")
        m.tick(now: 2 + grace)
        precondition(m.shown == nil && m.isIdle)

        var back = showing()
        back.exitPill("a", now: 2)
        back.enterPill("a", at: here, now: 2.1)
        precondition(back.deadline == nil)
        back.tick(now: 10)
        precondition(back.shown == "a")

        // The pointer leaving the island does the same, with or without the pill's own exit,
        // and a pill about to show doesn't.
        var gone = showing()
        gone.enterPill("b", at: here, now: 2)
        gone.leaveIsland(now: 2.1)
        precondition(gone.pending == nil && gone.hovered == nil && gone.deadline == 2.1 + grace)
        gone.leaveIsland(now: 2.3)          // told twice: the first grace period stands
        precondition(gone.deadline == 2.1 + grace)
        gone.tick(now: 2.1 + grace)
        precondition(gone.shown == nil && gone.isIdle)
    }

    /// Another pill takes over once rested on, and only then.
    private static func previewSwitches() {
        var m = showing()
        m.exitPill("a", now: 2)
        m.enterPill("b", at: here, now: 2.05)
        precondition(m.shown == "a" && m.closeAt == nil)     // no blank between two pills
        m.tick(now: 2.05 + PillPreviewMachine.showDelay)
        precondition(m.shown == "b")

        // The next pill's entry may come before the last one's exit.
        var late = showing()
        late.enterPill("b", at: here, now: 2)
        late.exitPill("a", now: 2.01)
        precondition(late.hovered == "b" && late.pending?.id == "b" && late.closeAt == nil)

        // Crossing a pill quickly and leaving it: the shown card closes, the other never shows.
        var crossed = showing()
        crossed.exitPill("a", now: 2)
        crossed.enterPill("b", at: here, now: 2.05)
        crossed.exitPill("b", now: 2.1)
        crossed.tick(now: 2.1 + PillPreviewMachine.hideDelay)
        precondition(crossed.shown == nil && crossed.pending == nil)
    }

    /// From the pill to the card: it stays for as long as the pointer is on it.
    private static func previewReached() {
        var m = showing()
        m.exitPill("a", now: 2)
        m.enterPill("b", at: here, now: 2.05)   // a pill on the way
        m.exitPill("b", now: 2.1)
        m.enterPreview(now: 2.2)
        precondition(m.onPreview && m.pending == nil && m.deadline == nil)
        m.tick(now: 60)
        precondition(m.shown == "a")
        m.exitPreview(now: 61)
        precondition(m.shown == "a" && m.deadline == 61 + PillPreviewMachine.hideDelay)
        m.tick(now: 62)
        precondition(m.shown == nil && !m.onPreview)

        // Back from the card to its pill: still there.
        var back = showing()
        back.exitPill("a", now: 2)
        back.enterPreview(now: 2.1)
        back.enterPill("a", at: here, now: 3)
        back.exitPreview(now: 3.01)
        back.tick(now: 10)
        precondition(back.shown == "a")

        // Out of the island from the card.
        var out = showing()
        out.enterPreview(now: 2)
        out.leaveIsland(now: 3)
        out.tick(now: 4)
        precondition(out.shown == nil)

        // Nothing to reach while no card is up.
        var none = PillPreviewMachine()
        none.enterPreview(now: 0)
        precondition(none.isIdle)
    }

    /// A click chooses the pill: the card goes, and the pill now under the pointer waits for
    /// the pointer to move.
    private static func previewAfterClick() {
        var m = showing()
        m.click(at: here)
        precondition(m.shown == nil && m.pending == nil && m.isMuted && m.deadline == nil)
        // The list changed under a pointer that didn't move.
        m.enterPill("old-focus", at: here, now: 2)
        m.tick(now: 10)
        precondition(m.shown == nil && m.pending == nil)
        m.pointerMoved(to: CGPoint(x: 100 + PillPreviewMachine.muteRadius, y: 100), now: 11)
        precondition(m.isMuted && m.pending == nil)          // a tremor
        m.pointerMoved(to: CGPoint(x: 140, y: 100), now: 12)
        precondition(!m.isMuted && m.pending?.id == "old-focus")
        m.tick(now: 12 + PillPreviewMachine.showDelay)
        precondition(m.shown == "old-focus")

        // Moving straight onto another pill, far enough, works at once.
        var far = showing()
        far.click(at: here)
        far.enterPill("b", at: CGPoint(x: 180, y: 130), now: 2)
        precondition(!far.isMuted && far.pending?.id == "b")

        // Leaving the island forgets the click.
        var left = showing()
        left.click(at: here)
        left.leaveIsland(now: 2)
        precondition(left.isIdle)
    }

    /// The island closing, or the pill going away, leaves nothing behind.
    private static func previewResets() {
        var m = showing()
        m.reset()
        precondition(m == PillPreviewMachine() && m.isIdle)

        var removed = showing()
        removed.keep(only: ["b"])
        precondition(removed.shown == nil && removed.hovered == nil && removed.deadline == nil)
        var kept = showing()
        kept.keep(only: ["a", "b"])
        precondition(kept.shown == "a")
    }

    /// A preview holds nothing open: a hover-opened island still folds when the pointer
    /// leaves, with a card up.
    @MainActor
    private static func previewLeavesTheIslandAlone() async throws {
        let island = machine()
        island.mouseEntered()
        var preview = showing()
        island.mouseLeft()
        preview.leaveIsland(now: 2)
        try await waitFor(.petit, island, timeout: 5)
        preview.tick(now: 3)
        precondition(preview.shown == nil && island.state == .petit)
    }

    @MainActor
    private static func machine() -> IslandStateMachine {
        let m = IslandStateMachine()
        m.openOnHover = true
        m.hoverCloseDelay = 0.3
        return m
    }

    @MainActor
    private static func waitFor(_ s: IslandStateMachine.State, _ m: IslandStateMachine, timeout: TimeInterval) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while m.state != s && Date() < deadline { try await Task.sleep(for: .milliseconds(10)) }
        precondition(m.state == s, "state \(m.state) after \(timeout) s, expected \(s)")
    }
}
