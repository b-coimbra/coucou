#if !APPSTORE
import SwiftUI

/// Settings → General → Pills: the hover preview and the order of the pills.
struct QoLSettingsSection: View {
    @AppStorage(QoLSettings.hoverPreviewKey) private var hoverPreview = true
    @AppStorage(QoLSettings.attentionFirstKey) private var attentionFirst = true

    var body: some View {
        GroupBox(String(localized: "qol.title")) {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(String(localized: "qol.preview.toggle"), isOn: $hoverPreview)
                caption(String(localized: "qol.preview.hint"))
                Toggle(String(localized: "qol.sort.toggle"), isOn: $attentionFirst)
                caption(String(localized: "qol.sort.hint"))
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onChange(of: hoverPreview) { _, on in
            if !on { PillPreviewController.shared.close() }
        }
        .onChange(of: attentionFirst) { _, _ in PillSortController.shared.apply() }
    }

    private func caption(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
#endif
