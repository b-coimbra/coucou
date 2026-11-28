#if !APPSTORE
import Foundation

/// The quality of life switches (Settings → General → Pills, and Settings → Edge Light).
/// All on until turned off.
enum QoLSettings {
    /// The pointer resting on a pill shows its card
    static let hoverPreviewKey = "qol.hoverPreview"
    /// Pills that need a look come first
    static let attentionFirstKey = "qol.attentionFirst"
    /// The alerts of the Edge Light take the colours picked for them
    static let alertColorsKey = "qol.edgeLightAlertColors"

    static func isOn(_ key: String, defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: key) as? Bool ?? true
    }

    static var hoverPreview: Bool { isOn(hoverPreviewKey) }
    static var attentionFirst: Bool { isOn(attentionFirstKey) }
    static var alertColors: Bool { isOn(alertColorsKey) }
}
#endif
