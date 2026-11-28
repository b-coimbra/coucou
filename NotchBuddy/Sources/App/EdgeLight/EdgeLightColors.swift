#if !APPSTORE
import Foundation

// MARK: - Edge Light colours (pure logic, tested by scripts/test-qol.sh)
// The one place that says which colour a source or an alert lights up in. Colours are hex
// strings; those the user picked are saved in UserDefaults under `edgeLight.colors`, keyed by
// the source's or the alert's raw value.

enum EdgeLightSource: String, CaseIterable, Sendable {
    case claudeCode
    case cursor
    case codex
    case gemini
    case antigravity
    case copilot
    case muse
    case opencode
    case amp
    case hermes
    case claudeDesktop
    case grokBot
    case slack
    case mail

    /// A product name, never translated
    var name: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .cursor: return "Cursor"
        case .codex: return "Codex"
        case .gemini: return "Gemini"
        case .antigravity: return "Antigravity"
        case .copilot: return "Copilot"
        case .muse: return "Muse"
        case .opencode: return "OpenCode"
        case .amp: return "Amp"
        case .hermes: return "Hermes"
        case .claudeDesktop: return "Claude Desktop"
        case .grokBot: return "Grok Bot"
        case .slack: return "Slack"
        case .mail: return "Mail"
        }
    }

    var defaultColor: String {
        switch self {
        case .claudeCode, .claudeDesktop: return "#D97757"
        case .cursor: return "#C0C4CC"
        case .codex: return "#2DD4BF"
        case .gemini: return "#8AB4F8"
        case .antigravity: return "#E879F9"
        case .copilot: return "#818CF8"
        case .muse: return "#38BDF8"
        case .opencode: return "#4ADE80"
        case .amp: return "#F59E0B"
        case .hermes: return "#C084FC"
        case .grokBot: return "#10B981"
        case .slack: return "#E01E5A"
        case .mail: return "#2F8CFF"
        }
    }

    /// The colors a source sweeps through, instead of a single one
    var defaultPalette: [String]? {
        switch self {
        case .slack:
            return ["#36C5F0", "#2EB67D", "#ECB22E", "#E01E5A"]
        default:
            return nil
        }
    }

    var pillId: String? {
        switch self {
        case .claudeCode: return "integration_claude"
        case .cursor: return "agent_cursor"
        case .codex: return "agent_codex"
        case .gemini: return "agent_gemini"
        case .antigravity: return "agent_antigravity"
        case .copilot: return "agent_copilot"
        case .muse: return "agent_muse"
        case .opencode: return "agent_opencode"
        case .amp: return "agent_amp"
        case .hermes: return "agent_hermes"
        case .claudeDesktop: return "agent_claude-desktop"
        case .grokBot: return "agent_grokbot"
        default: return nil
        }
    }
}

/// A light that says what happened, beside the sources' own.
enum EdgeLightAlert: String, CaseIterable, Sendable {
    case ciPassed
    case ciFailed
    case cursorFinished
    /// A Cursor agent that asks something, or stopped on an error
    case cursorNeedsInput
    case meeting

    var defaultColor: String {
        switch self {
        case .ciPassed:         return "#22C55E"
        case .ciFailed:         return "#F4505E"
        case .cursorFinished:   return "#3B9EFF"
        case .cursorNeedsInput: return "#F5A524"
        case .meeting:          return "#60A5FA"  // the Next meeting pill's
        }
    }
}

enum EdgeLightColors {
    /// "#RRGGBB" in capitals, from six hex digits with or without "#"; nil for anything else.
    static func normalized(_ hex: String) -> String? {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.utf8.count == 6, text.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        return "#" + text.uppercased()
    }

    /// The three components, 0 to 1.
    static func rgb(_ hex: String) -> (red: Double, green: Double, blue: Double)? {
        guard let text = normalized(hex), let value = UInt32(text.dropFirst(), radix: 16) else { return nil }
        return (Double((value >> 16) & 0xFF) / 255,
                Double((value >> 8) & 0xFF) / 255,
                Double(value & 0xFF) / 255)
    }

    /// A source's colour: the one picked, if it reads as a colour, else its default.
    static func hex(for source: EdgeLightSource, custom: [String: String]) -> String {
        custom[source.rawValue].flatMap(normalized) ?? source.defaultColor
    }

    /// An alert's colour. With the alert colours switched off, always its default.
    static func hex(for alert: EdgeLightAlert, custom: [String: String], enabled: Bool) -> String {
        guard enabled else { return alert.defaultColor }
        return custom[alert.rawValue].flatMap(normalized) ?? alert.defaultColor
    }

    /// The colours without the alerts' own: theirs are back to the defaults.
    static func resettingAlerts(_ custom: [String: String]) -> [String: String] {
        let alerts = Set(EdgeLightAlert.allCases.map(\.rawValue))
        return custom.filter { !alerts.contains($0.key) }
    }
}
#endif
