#if !APPSTORE
import SwiftUI

/// The card of the pill the pointer rests on, over the focused pill's card. Display only:
/// nothing in it can be pressed; a click anywhere on it chooses the pill, as a click on the
/// pill does.
struct PillPreviewOverlay: View {
    @ObservedObject var state: AppState
    @ObservedObject private var preview = PillPreviewController.shared

    private var task: AgentTask? {
        guard state.mode == .expanded, state.view == .overview, let id = preview.shownId,
              id != state.focusTask?.id else { return nil }
        return state.tasks.first { $0.id == id }
    }

    var body: some View {
        ZStack {
            if let task {
                card(task)
                    .id(task.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.14), value: task?.id)
    }

    private func card(_ task: AgentTask) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20)
        return ZStack(alignment: .topLeading) {
            CardBackground(wash: nil)
            AgentCardContent(agent: task, showingDetail: .constant(false), onDiffTap: { _ in })
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipShape(shape)
        // The pill's colour around it: this card is not the one chosen.
        .overlay(shape.strokeBorder(Color(hex: task.color).opacity(0.35), lineWidth: 1))
        .contentShape(shape)
        .onTapGesture { choose(task.id) }
        .onHover { preview.preview(hovering: $0) }
        .environment(\.isPillPreview, true)
        .accessibilityAddTraits(.isButton)
    }

    private func choose(_ id: String) {
        let page = state.shownPillPage
        preview.click()
        state.setFocus(id)
        state.pillPage = page
        SoundEngine.shared.play("blip")
    }
}
#endif
