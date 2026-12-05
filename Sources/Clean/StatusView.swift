import SwiftUI

/// Status tab: two push buttons, left-aligned.
struct StatusView: View {
    @ObservedObject var model: AppModel
    /// Called after "Start & Hide" so the preferences window can close.
    var onHide: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button("Start & Hide") {
                model.startAndHide()
                onHide()
            }
            .glassButton(prominent: true)

            Button("Clean now") {
                model.cleanNow()
            }
            .glassButton()

            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(width: PreferencesWindowController.contentWidth, alignment: .leading)
    }
}
