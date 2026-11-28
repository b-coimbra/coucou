import Foundation

// Pure logic of the quality of life features: the attention-first order of the pills, its
// pages, and the Edge Light colours. All data is synthetic; no AppKit, no network.
// The hover preview's state machine is tested by scripts/test-island-hover.sh.
// Run: scripts/test-qol.sh

// The real BotState lives in Sources/CoucouKit/IslandTypes.swift.
enum BotState: String, CaseIterable {
    case idle, working, thinking, searching
    case approval, question, error, finished
    case ratelimit, sleeping, dizzy
}

@main
enum QolTests {

    nonisolated(unsafe) static var failures = 0

    static func check(_ label: String, _ got: Bool) {
        if got { print("  ✓ \(label)") }
        else   { print("  ✗ \(label)"); failures += 1 }
    }

    static func section(_ name: String) { print(name) }

    static func main() {
        settings()
        order()
        holding()
        attention()
        glanceSignals()
        pages()
        hexParsing()
        colorDefaults()
        colorLookup()

        if failures > 0 {
            print("\n\(failures) test(s) failed.")
            exit(1)
        }
        print("\nAll tests passed.")
    }

    // MARK: - Settings

    static func settings() {
        section("Settings")
        let suite = "coucou.qol.tests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        for key in [QoLSettings.hoverPreviewKey, QoLSettings.attentionFirstKey, QoLSettings.alertColorsKey] {
            check("\(key) is on by default", QoLSettings.isOn(key, defaults: defaults))
            defaults.set(false, forKey: key)
            check("\(key) can be turned off", !QoLSettings.isOn(key, defaults: defaults))
        }
        defaults.removePersistentDomain(forName: suite)
    }

    // MARK: - Order

    static func sorted(_ ids: [String], main: String = "main",
                       _ attention: [String: PillAttention] = [:]) -> [String] {
        PillOrder.sorted(ids, id: { $0 }, main: main, attention: attention)
    }

    static func order() {
        section("Order")
        let ids = ["a", "b", "main", "c", "d"]
        check("the main pill is first", sorted(ids) == ["main", "a", "b", "c", "d"])
        check("the others keep their order", sorted(["d", "c", "b"]) == ["d", "c", "b"])
        check("a pill that wants a look follows the main one",
              sorted(ids, ["c": .news]) == ["main", "c", "a", "b", "d"])
        check("the main pill stays ahead of an approval",
              sorted(ids, ["d": .approval]) == ["main", "d", "a", "b", "c"])
        check("the main pill wanting a look is still first, once",
              sorted(ids, ["main": .finished, "b": .approval]) == ["main", "b", "a", "c", "d"])
        check("the most urgent comes first",
              sorted(ids, ["a": .finished, "b": .failingCI, "c": .meetingSoon, "d": .question])
                == ["main", "d", "c", "b", "a"])
        check("equal reasons keep their order",
              sorted(["e", "d", "c", "b", "a"], ["b": .news, "d": .news, "a": .news])
                == ["d", "b", "a", "e", "c"])
        check("sorting twice changes nothing",
              sorted(sorted(ids, ["c": .error]), ["c": .error]) == sorted(ids, ["c": .error]))
        check("a reason for a pill that isn't listed does nothing",
              sorted(ids, ["z": .approval]) == sorted(ids))
        check("without the main pill the rest is sorted all the same",
              sorted(["a", "b"], ["b": .news]) == ["b", "a"])
        check("an empty list", sorted([]) == [])
        check("the reasons' order", [PillAttention.finished, .news, .error, .failingCI, .meetingSoon,
                                     .question, .approval].sorted()
              == [.approval, .question, .meetingSoon, .failingCI, .error, .news, .finished])
    }

    static func holding() {
        section("Held under the pointer")
        func held(_ before: [String], _ now: [String]) -> [String] {
            PillOrder.holding(before, current: now, id: { $0 })
        }
        check("nothing moves", held(["main", "a", "b"], ["b", "main", "a"]) == ["main", "a", "b"])
        check("a pill that is gone drops out", held(["main", "a", "b"], ["main", "b"]) == ["main", "b"])
        check("new pills go at the end, in their order",
              held(["main", "a"], ["x", "main", "y", "a"]) == ["main", "a", "x", "y"])
        check("nothing held", held([], ["a", "b"]) == ["a", "b"])

        // A held cell keeps its state too: a pill that starts waiting doesn't jump.
        let before = [cell("main"), cell("a"), cell("b")]
        let now = [cell("main"), cell("a"), cell("b", .approval)]
        check("a held cell is the one that was held",
              PillOrder.holding(before, current: now, id: \.id) == before)
    }

    // MARK: - Why a pill wants a look

    static func attention() {
        section("Attention")
        func reasons(_ pills: [PillFacts]) -> [String: PillAttention] {
            PillOrder.attention(pills: pills, glance: [])
        }
        check("an idle pill wants nothing", reasons([PillFacts(id: "a")]).isEmpty)
        check("a pending approval", reasons([PillFacts(id: "a", wantsApproval: true)]) == ["a": .approval])
        check("a pending question", reasons([PillFacts(id: "a", wantsAnswer: true)]) == ["a": .question])
        check("an agent's amber dot means it waits",
              reasons([PillFacts(id: "a", isAgent: true, badge: .approval)]) == ["a": .question])
        check("a service's amber dot means news",
              reasons([PillFacts(id: "a", badge: .approval)]) == ["a": .news])
        check("an error dot", reasons([PillFacts(id: "a", badge: .error)]) == ["a": .error])
        check("a finished dot", reasons([PillFacts(id: "a", badge: .finished)]) == ["a": .finished])
        check("the most urgent reason wins",
              reasons([PillFacts(id: "a", isAgent: true, wantsApproval: true, wantsAnswer: true, badge: .finished)])
                == ["a": .approval])
    }

    static let now = ISO8601DateFormatter().date(from: "2026-06-10T12:00:00Z")!

    static func pr(_ number: Int, _ checks: PRCheckState, ageHours: Double) -> PRRow {
        let summary = PRSummary(ref: PRRef(repo: "example/repo", number: number)!, title: "Synthetic",
                                author: "someone", createdAt: now.addingTimeInterval(-ageHours * 3600),
                                isDraft: false)
        return PRRow(summary: summary, detail: PRDetail(checks: checks, activityCount: 0, latestActivity: nil))
    }

    static func meeting(inMinutes start: Double) -> MeetingEvent {
        let from = now.addingTimeInterval(start * 60)
        return MeetingEvent(id: "m", title: "Synthetic", start: from, end: from.addingTimeInterval(1800))
    }

    static func glanceSignals() {
        section("The notch glance's signals")
        let ids = [DevFlowPills.pullRequests, DevFlowPills.reviews, DayPills.meeting, Glance.grokPillId]
        func reasons(_ change: (inout GlanceInputs) -> Void) -> [String: PillAttention] {
            var input = GlanceInputs()
            input.pills = Set(ids)
            change(&input)
            return PillOrder.attention(pills: ids.map { PillFacts(id: $0) },
                                       glance: Glance.items(input, now: now))
        }
        check("failing checks", reasons { $0.myPRs = [pr(1, .failing, ageHours: 1)] }
              == [DevFlowPills.pullRequests: .failingCI])
        check("passing checks are no news", reasons { $0.myPRs = [pr(1, .passing, ageHours: 1)] }.isEmpty)
        check("running checks are no news", reasons { $0.myPRs = [pr(1, .running, ageHours: 1)] }.isEmpty)
        check("reviews waiting are no news", reasons { $0.reviewCount = 3 }.isEmpty)
        check("a meeting in 9 minutes", reasons { $0.meeting = meeting(inMinutes: 9) }
              == [DayPills.meeting: .meetingSoon])
        check("a meeting just started", reasons { $0.meeting = meeting(inMinutes: -2) }
              == [DayPills.meeting: .meetingSoon])
        check("a meeting in 10 minutes isn't soon yet",
              reasons { $0.meeting = meeting(inMinutes: 10) }.isEmpty)
        check("a Grok Bot approval", reasons { $0.grokApprovals = 1 } == [Glance.grokPillId: .approval])
        check("a Grok Bot question", reasons { $0.grokQuestions = 1 } == [Glance.grokPillId: .question])
        check("a Grok Bot message alone is left to the pill's dot",
              reasons { $0.grokUnread = true }.isEmpty)
        check("the glance's ranks keep their order",
              PillAttention(glance: .approval) == .approval && PillAttention(glance: .question) == .question
              && PillAttention(glance: .meetingSoon) == .meetingSoon
              && PillAttention(glance: .failingCI) == .failingCI && PillAttention(glance: .usage) == nil)
    }

    // MARK: - Pages

    static func cell(_ id: String, _ state: BotState = .idle, poppedOut: Bool = false) -> SessionBoard.Cell {
        SessionBoard.Cell(id: id, state: state, poppedOut: poppedOut)
    }

    static func pageIds(_ cells: [SessionBoard.Cell], pinned: String? = "main") -> [[String]] {
        SessionBoard.pages(cells, pinned: pinned).map { $0.map(\.id) }
    }

    static func arranged(_ cells: [SessionBoard.Cell],
                         _ attention: [String: PillAttention]) -> [SessionBoard.Cell] {
        PillOrder.sorted(cells, id: \.id, main: "main", attention: attention)
    }

    static func pages() {
        section("Pages")
        let cells = ["main", "a", "b", "c", "d", "e", "f", "g", "h"].map { cell($0) }
        check("without a reason the order is the pills'",
              pageIds(arranged(cells, [:])) == [["main", "a", "b", "c"], ["d", "e", "f", "g"], ["h"]])
        check("a pill on a later page comes to the first",
              pageIds(arranged(cells, ["h": .news]))
                == [["main", "h", "a", "b"], ["c", "d", "e", "f"], ["g"]])
        check("three reasons fill the first page after the main pill",
              pageIds(arranged(cells, ["f": .news, "g": .news, "h": .news]))[0] == ["main", "f", "g", "h"])
        let four = arranged(cells, ["e": .finished, "f": .news, "g": .error, "h": .failingCI])
        check("a fourth reason starts the second page, the least urgent",
              pageIds(four)[0] == ["main", "h", "g", "f"] && pageIds(four)[1].first == "e")
        check("every pill is listed once",
              pageIds(four).flatMap { $0 }.sorted() == cells.map(\.id).sorted())

        // A popped-out session takes an idle pill's place, never the main pill's.
        var popped = [cell("main"), cell("a", .working), cell("b", .working), cell("c", .working)]
        popped.append(cell("a#2", .approval, poppedOut: true))
        check("the main pill keeps its place when it is the only idle one",
              pageIds(popped)[0].first == "main" && pageIds(popped)[0].last == "waiting-stack")
        check("without a pinned pill the place is given away, as before",
              pageIds(popped, pinned: nil)[0] == ["a#2", "a", "b", "c"])
        let mixed = [cell("main"), cell("a"), cell("b", .working), cell("c", .working),
                     cell("a#2", .question, poppedOut: true)]
        check("another idle pill gives its place instead",
              pageIds(mixed)[0] == ["main", "a#2", "b", "c"])
        let finished = [cell("main", .finished), cell("a", .working), cell("b", .working), cell("c", .finished),
                        cell("a#2", .approval, poppedOut: true)]
        check("else a finished one", pageIds(finished)[0] == ["main", "a", "b", "a#2"])
        check("no pill, no page", pageIds([]) == [])
    }

    // MARK: - Edge Light colours

    static func hexParsing() {
        section("Hex colours")
        check("six digits", EdgeLightColors.normalized("#10B981") == "#10B981")
        check("without #", EdgeLightColors.normalized("10B981") == "#10B981")
        check("lower case and blanks", EdgeLightColors.normalized("  #d97757\n") == "#D97757")
        for bad in ["", "#", "#FFF", "#FFFFF", "#FFFFFFF", "#GGGGGG", "##FFFFFF", "#FF FFFF",
                    "0xFFFFFF", "red", "#ＦＦＦＦＦＦ", "-12345", "+12345"] {
            check("\"\(bad)\" is no colour", EdgeLightColors.normalized(bad) == nil && EdgeLightColors.rgb(bad) == nil)
        }
        let rgb = EdgeLightColors.rgb("#FF8000")
        check("components", rgb?.red == 1 && rgb?.green == 128.0 / 255 && rgb?.blue == 0)
        let black = EdgeLightColors.rgb("#000000")
        check("black is a colour", black?.red == 0 && black?.green == 0 && black?.blue == 0)
    }

    static func colorDefaults() {
        section("Default colours")
        let sources: [EdgeLightSource: String] = [
            .claudeCode: "#D97757", .claudeDesktop: "#D97757", .cursor: "#C0C4CC", .codex: "#2DD4BF",
            .gemini: "#8AB4F8", .antigravity: "#E879F9", .copilot: "#818CF8", .muse: "#38BDF8",
            .opencode: "#4ADE80", .amp: "#F59E0B", .hermes: "#C084FC", .grokBot: "#10B981",
            .slack: "#E01E5A", .mail: "#2F8CFF",
        ]
        check("every source has its colour", sources.count == EdgeLightSource.allCases.count
              && sources.allSatisfy { EdgeLightColors.hex(for: $0.key, custom: [:]) == $0.value })
        check("Slack sweeps through its four",
              EdgeLightSource.slack.defaultPalette == ["#36C5F0", "#2EB67D", "#ECB22E", "#E01E5A"])
        let alerts: [EdgeLightAlert: String] = [
            .ciPassed: "#22C55E", .ciFailed: "#F4505E", .cursorFinished: "#3B9EFF",
            .cursorNeedsInput: "#F5A524", .meeting: "#60A5FA",
        ]
        check("every alert has its colour", alerts.count == EdgeLightAlert.allCases.count
              && alerts.allSatisfy { EdgeLightColors.hex(for: $0.key, custom: [:], enabled: true) == $0.value })
        check("every default reads as a colour",
              (EdgeLightSource.allCases.map(\.defaultColor) + EdgeLightAlert.allCases.map(\.defaultColor))
                .allSatisfy { EdgeLightColors.normalized($0) == $0 })
        check("sources and alerts never share a key", Set(EdgeLightSource.allCases.map(\.rawValue))
              .isDisjoint(with: EdgeLightAlert.allCases.map(\.rawValue)))
    }

    static func colorLookup() {
        section("Colour lookup")
        let custom = ["ciPassed": "#112233", "meeting": "a855f7", "ciFailed": "nonsense",
                      "grokBot": "#445566", "mail": ""]
        func alert(_ a: EdgeLightAlert, on: Bool = true) -> String {
            EdgeLightColors.hex(for: a, custom: custom, enabled: on)
        }
        check("a picked colour", alert(.ciPassed) == "#112233")
        check("a picked colour is tidied", alert(.meeting) == "#A855F7")
        check("a saved value that is no colour gives the default", alert(.ciFailed) == "#F4505E")
        check("nothing picked gives the default", alert(.cursorFinished) == "#3B9EFF")
        check("switched off, alerts use their defaults",
              alert(.ciPassed, on: false) == "#22C55E" && alert(.meeting, on: false) == "#60A5FA")
        check("a source's picked colour", EdgeLightColors.hex(for: .grokBot, custom: custom) == "#445566")
        check("a source's broken colour gives the default",
              EdgeLightColors.hex(for: .mail, custom: custom) == "#2F8CFF")
        let reset = EdgeLightColors.resettingAlerts(custom)
        check("resetting the alerts keeps the sources'", reset == ["grokBot": "#445566", "mail": ""])
    }
}
