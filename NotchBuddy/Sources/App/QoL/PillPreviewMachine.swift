#if !APPSTORE
import CoreGraphics
import Foundation

// MARK: - Pill hover preview (pure state machine, tested by scripts/test-island-hover.sh)
// The pointer resting on a pill shows its card; leaving both the pill and the card puts it
// away after a short grace period. No timers and no AppKit in here: every input carries the
// time, and `deadline` says when `tick` has something to do.

struct PillPreviewMachine: Equatable, Sendable {
    /// How long the pointer rests on a pill before its card shows
    static let showDelay: TimeInterval = 0.35
    /// How long the card stays once the pointer is neither on a pill nor on it: the time to
    /// cross from one to the other
    static let hideDelay: TimeInterval = 0.3
    /// After a click, the pointer moves this far before a pill under it counts: the list just
    /// changed under a pointer that didn't move
    static let muteRadius: CGFloat = 12

    struct Pending: Equatable, Sendable {
        let id: String
        let at: TimeInterval
    }

    /// The pill whose card is previewed
    private(set) var shown: String?
    /// The pill about to be previewed
    private(set) var pending: Pending?
    private(set) var closeAt: TimeInterval?
    /// The pill under the pointer
    private(set) var hovered: String?
    private(set) var onPreview = false
    /// Where the last click was, until the pointer moves away from it
    private(set) var mutedAt: CGPoint?

    var isMuted: Bool { mutedAt != nil }
    var isIdle: Bool { shown == nil && pending == nil && hovered == nil && mutedAt == nil }

    /// When `tick` is next due; nil when nothing changes with time alone.
    var deadline: TimeInterval? { [pending?.at, closeAt].compactMap { $0 }.min() }

    // MARK: Inputs

    /// The pointer came onto the pill `id`. `point` is the pointer on screen.
    mutating func enterPill(_ id: String, at point: CGPoint, now: TimeInterval) {
        hovered = id
        onPreview = false
        if let muted = mutedAt {
            guard Self.distance(muted, point) > Self.muteRadius else { return }
            mutedAt = nil
        }
        rest(on: id, now: now)
    }

    /// The pointer left the pill `id`. A late exit, after another pill was entered, is ignored.
    mutating func exitPill(_ id: String, now: TimeInterval) {
        guard hovered == id else { return }
        hovered = nil
        pending = nil
        scheduleClose(now: now)
    }

    /// The pointer reached the card: it stays, and no pill crossed on the way takes over.
    mutating func enterPreview(now: TimeInterval) {
        guard shown != nil else { return }
        onPreview = true
        hovered = nil
        pending = nil
        closeAt = nil
    }

    mutating func exitPreview(now: TimeInterval) {
        guard onPreview else { return }
        onPreview = false
        scheduleClose(now: now)
    }

    /// The pointer left the island: the exits above may never come (the panel lets the
    /// pointer through from then on).
    mutating func leaveIsland(now: TimeInterval) {
        hovered = nil
        pending = nil
        onPreview = false
        mutedAt = nil
        scheduleClose(now: now)
    }

    /// Only matters after a click, until the pointer moves away.
    mutating func pointerMoved(to point: CGPoint, now: TimeInterval) {
        guard let muted = mutedAt, Self.distance(muted, point) > Self.muteRadius else { return }
        mutedAt = nil
        if let hovered { rest(on: hovered, now: now) }
    }

    /// A click chose a pill: the preview goes at once, and the pill now under the pointer
    /// doesn't open one until the pointer moves.
    mutating func click(at point: CGPoint) {
        reset()
        mutedAt = point
    }

    /// The island closed, the view changed or the feature was turned off.
    mutating func reset() {
        self = PillPreviewMachine()
    }

    /// Drops what refers to a pill that is gone from the list.
    mutating func keep(only ids: Set<String>) {
        if let pending, !ids.contains(pending.id) { self.pending = nil }
        if let hovered, !ids.contains(hovered) { self.hovered = nil }
        if let shown, !ids.contains(shown) {
            self.shown = nil
            closeAt = nil
            onPreview = false
        }
    }

    mutating func tick(now: TimeInterval) {
        if let due = pending, now >= due.at {
            shown = due.id
            pending = nil
            closeAt = nil
        }
        if let due = closeAt, now >= due {
            shown = nil
            closeAt = nil
            onPreview = false
        }
    }

    // MARK: -

    private mutating func rest(on id: String, now: TimeInterval) {
        closeAt = nil
        if shown == id {
            pending = nil
        } else if pending?.id != id {
            // The card already up stays until the pointer has rested on this one.
            pending = Pending(id: id, at: now + Self.showDelay)
        }
    }

    private mutating func scheduleClose(now: TimeInterval) {
        guard shown != nil, !onPreview, hovered == nil, closeAt == nil else { return }
        closeAt = now + Self.hideDelay
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let (dx, dy) = (a.x - b.x, a.y - b.y)
        return (dx * dx + dy * dy).squareRoot()
    }
}
#endif
