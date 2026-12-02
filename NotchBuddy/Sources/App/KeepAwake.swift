import AppKit
import Foundation
import IOKit.pwr_mgt
import SwiftUI

/// Keeps the Mac awake from the island header (the cup next to the gear).
///
/// Same mechanism as `caffeinate -di`, held in-process: a power assertion that stops the
/// display and the system from idle-sleeping. No child process to track, and macOS drops the
/// assertion by itself if Coucou quits or crashes, so the Mac can never stay awake by accident.
/// Not persisted: every launch starts with the Mac free to sleep.
///
/// Click the cup: on until you click again. Right-click: for 30 min, 1 h, 2 h or 4 h, after
/// which the Mac may sleep again. While on, a cup with the time left sits in the menu bar.
///
/// Screen: by default the display stays on too (`caffeinate -di`). "Let the screen turn off"
/// holds the system assertion only (`caffeinate -i`): background tasks keep running and the
/// screen goes dark on its usual timer, which saves battery. "Turn screen off now" does the
/// same and blanks it at once (`pmset displaysleepnow`).
@MainActor
final class KeepAwake: NSObject, ObservableObject {
    static let shared = KeepAwake()

    /// The durations of the menu, in minutes.
    static let presets = [30, 60, 120, 240]

    static let screenSleepsKey = "keepAwakeScreenSleeps"

    @Published private(set) var isOn = false
    /// The screen may turn off while the Mac is kept awake (remembered between launches).
    @Published private(set) var screenSleeps = UserDefaults.standard.bool(forKey: KeepAwake.screenSleepsKey)
    /// When a timed session ends; nil while on without a limit.
    @Published private(set) var endsAt: Date?

    private var systemAssertion: IOPMAssertionID = 0
    private var displayAssertion: IOPMAssertionID = 0
    private var ticker: Timer?
    private var statusItem: NSStatusItem?

    func toggle() { isOn ? stop() : start() }

    /// Starts (or restarts with a new limit) keeping the Mac awake. `minutes` nil = until stopped.
    func start(minutes: Int? = nil) {
        if !isOn {
            let reason = "Coucou: keep the Mac awake" as CFString
            let sys = IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleSystemSleep as CFString,
                                                  IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                  reason, &systemAssertion)
            guard sys == kIOReturnSuccess else {
                release()
                return
            }
            isOn = true
            applyDisplayAssertion()
        }
        endsAt = minutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) }
        ticker?.invalidate()
        let timer = Timer(timeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
        showStatusItem()
        refreshStatusItem()
    }

    func stop() {
        ticker?.invalidate()
        ticker = nil
        release()
        isOn = false
        endsAt = nil
        hideStatusItem()
    }

    /// Holds the display assertion only while the screen is meant to stay on.
    private func applyDisplayAssertion() {
        if isOn && !screenSleeps {
            guard displayAssertion == 0 else { return }
            IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleDisplaySleep as CFString,
                                        IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                        "Coucou: keep the Mac awake" as CFString, &displayAssertion)
        } else if displayAssertion != 0 {
            IOPMAssertionRelease(displayAssertion)
            displayAssertion = 0
        }
    }

    func setScreenSleeps(_ on: Bool) {
        screenSleeps = on
        UserDefaults.standard.set(on, forKey: Self.screenSleepsKey)
        applyDisplayAssertion()
        refreshStatusItem()
    }

    /// Keeps the Mac awake with the screen allowed to sleep, and blanks it now.
    func screenOffNow() {
        setScreenSleeps(true)
        if !isOn { start() }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        p.arguments = ["displaysleepnow"]
        try? p.run()
    }

    private func release() {
        if systemAssertion != 0 { IOPMAssertionRelease(systemAssertion); systemAssertion = 0 }
        if displayAssertion != 0 { IOPMAssertionRelease(displayAssertion); displayAssertion = 0 }
    }

    private func tick() {
        if let end = endsAt, end <= Date() { stop(); return }
        refreshStatusItem()
    }

    // MARK: Labels

    /// "1h 12m" style, rounded up to the minute, in the user's language.
    static func format(_ seconds: TimeInterval) -> String {
        let f = DateComponentsFormatter()
        f.unitsStyle = .abbreviated
        f.allowedUnits = seconds >= 3600 ? [.hour, .minute] : [.minute]
        f.zeroFormattingBehavior = .dropAll
        return f.string(from: (seconds / 60).rounded(.up) * 60) ?? ""
    }

    static func presetLabel(_ minutes: Int) -> String { format(TimeInterval(minutes * 60)) }

    /// "1h 12m left", or nil without a limit.
    var remainingLabel: String? {
        guard let end = endsAt else { return nil }
        return String(format: String(localized: "keepawake.left %@"), Self.format(max(0, end.timeIntervalSinceNow)))
    }

    var tooltip: String {
        guard isOn else { return String(localized: "keepawake.help-off") }
        let base = String(localized: "keepawake.help-on")
        return remainingLabel.map { "\(base) (\($0))" } ?? base
    }

    // MARK: Menu bar

    private func showStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let image = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: String(localized: "keepawake.help-off"))
        image?.isTemplate = true
        item.button?.image = image
        item.button?.imagePosition = .imageLeading
        item.button?.toolTip = String(localized: "keepawake.help-off")
        statusItem = item
    }

    private func hideStatusItem() {
        if let item = statusItem { NSStatusBar.system.removeStatusItem(item) }
        statusItem = nil
    }

    private func refreshStatusItem() {
        guard let item = statusItem else { return }
        if let end = endsAt {
            item.button?.title = " " + Self.format(max(0, end.timeIntervalSinceNow))
        } else {
            item.button?.title = ""
        }
        item.menu = buildMenu()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        let header = NSMenuItem(title: remainingLabel ?? String(localized: "keepawake.help-on"), action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())
        for m in Self.presets {
            let item = NSMenuItem(title: Self.presetLabel(m), action: #selector(menuPreset(_:)), keyEquivalent: "")
            item.tag = m
            item.target = self
            menu.addItem(item)
        }
        let forever = NSMenuItem(title: String(localized: "keepawake.indefinite"), action: #selector(menuPreset(_:)), keyEquivalent: "")
        forever.tag = 0
        forever.target = self
        menu.addItem(forever)
        menu.addItem(.separator())
        let sleeps = NSMenuItem(title: String(localized: "keepawake.screen-sleeps"), action: #selector(menuScreenSleeps), keyEquivalent: "")
        sleeps.target = self
        sleeps.state = screenSleeps ? .on : .off
        menu.addItem(sleeps)
        let blank = NSMenuItem(title: String(localized: "keepawake.screen-off-now"), action: #selector(menuScreenOff), keyEquivalent: "")
        blank.target = self
        menu.addItem(blank)
        menu.addItem(.separator())
        let off = NSMenuItem(title: String(localized: "keepawake.stop"), action: #selector(menuStop), keyEquivalent: "")
        off.target = self
        menu.addItem(off)
        return menu
    }

    @objc private func menuPreset(_ sender: NSMenuItem) { start(minutes: sender.tag == 0 ? nil : sender.tag) }
    @objc private func menuStop() { stop() }
    @objc private func menuScreenSleeps() { setScreenSleeps(!screenSleeps) }
    @objc private func menuScreenOff() { screenOffNow() }
}

/// The header button: a cup, filled and amber while the Mac is kept awake.
/// Click toggles; right-click picks a duration.
struct KeepAwakeButton: View {
    @ObservedObject private var awake = KeepAwake.shared
    @State private var hovered = false

    var body: some View {
        Button { awake.toggle() } label: {
            Image(systemName: awake.isOn ? "cup.and.saucer.fill" : "cup.and.saucer")
                .font(.system(size: 14))
                .foregroundColor(awake.isOn ? Color(hex: "#F5A524")
                                 : (hovered ? Color(hex: "#F5F6F8") : Color(hex: "#8E939C")))
        }
        .buttonStyle(.plain)
        .help(awake.tooltip)
        .onHover { hovered = $0 }
        .contextMenu {
            ForEach(KeepAwake.presets, id: \.self) { m in
                Button(KeepAwake.presetLabel(m)) { awake.start(minutes: m) }
            }
            Button(String(localized: "keepawake.indefinite")) { awake.start() }
            Divider()
            Toggle(String(localized: "keepawake.screen-sleeps"),
                   isOn: Binding(get: { awake.screenSleeps }, set: { awake.setScreenSleeps($0) }))
            Button(String(localized: "keepawake.screen-off-now")) { awake.screenOffNow() }
            if awake.isOn {
                Divider()
                Button(String(localized: "keepawake.stop")) { awake.stop() }
            }
        }
    }
}
