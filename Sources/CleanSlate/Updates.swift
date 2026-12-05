import Combine
import Sparkle
import SwiftUI

/// Owns the app's single Sparkle updater. Feed URL and public key come from the `SU*` keys in
/// `Resources/Info.plist`. The updater does not start in Debug builds.
@MainActor
final class Updates {
    static let shared = Updates()

    private let controller: SPUStandardUpdaterController

    var updater: SPUUpdater { controller.updater }

    private init() {
        #if DEBUG
        let startUpdater = false
        #else
        let startUpdater = true
        #endif
        controller = SPUStandardUpdaterController(startingUpdater: startUpdater, updaterDelegate: nil, userDriverDelegate: nil)
    }
}

/// "Check for Updates…", enabled only while Sparkle can check.
struct CheckForUpdatesView: View {
    @StateObject private var model: Model
    private let updater: SPUUpdater

    init(updater: SPUUpdater) {
        self.updater = updater
        _model = StateObject(wrappedValue: Model(updater: updater))
    }

    var body: some View {
        Button("Check for Updates…", action: updater.checkForUpdates)
            .disabled(!model.canCheckForUpdates)
    }

    @MainActor
    private final class Model: ObservableObject {
        @Published var canCheckForUpdates = false
        private var cancellable: AnyCancellable?

        init(updater: SPUUpdater) {
            cancellable = updater.publisher(for: \.canCheckForUpdates)
                .receive(on: RunLoop.main)
                .sink { [weak self] in self?.canCheckForUpdates = $0 }
        }
    }
}
