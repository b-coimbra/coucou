import SwiftUI

// MARK: - Pill hover preview: what both builds see (the feature is in the GitHub build)

private struct IsPillPreviewKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True in the card shown while the pointer rests on a pill. Such a card only shows what
    /// is already known: it reads nothing and asks nobody when it appears.
    var isPillPreview: Bool {
        get { self[IsPillPreviewKey.self] }
        set { self[IsPillPreviewKey.self] = newValue }
    }
}

extension View {
    /// The pointer resting on this pill previews the card of `id`.
    @ViewBuilder func pillPreviewSource(_ id: String) -> some View {
        #if !APPSTORE
        self
            .onHover { PillPreviewController.shared.pill(id, hovering: $0) }
            .onDisappear { PillPreviewController.shared.pill(id, hovering: false) }
        #else
        self
        #endif
    }
}
