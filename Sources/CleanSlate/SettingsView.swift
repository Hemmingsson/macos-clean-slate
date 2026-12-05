import AppKit
import CleanSlateCore
import SwiftUI

extension Grouping {
    var title: String {
        switch self {
        case .none: return "Don't group"
        case .day: return "Group by day"
        case .week: return "Group by week"
        case .month: return "Group by month"
        case .year: return "Group by year"
        }
    }
}

extension Frequency {
    var title: String {
        switch self {
        case .hourly: return "Every hour"
        case .daily: return "Every day"
        case .weekly: return "Every week"
        case .monthly: return "Every month"
        }
    }
}

/// Settings tab: destination folder, grouping, frequency and label skipping.
struct SettingsView: View {
    @ObservedObject var model: AppModel

    /// Shows the destination with `~` abbreviation; stores whatever the user types.
    private var pathBinding: Binding<String> {
        Binding(
            get: { (model.destinationPath as NSString).abbreviatingWithTildeInPath },
            set: { model.destinationPath = $0 }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Folder for cleaned items")
                    .font(.system(size: 11))
                HStack(spacing: 6) {
                    TextField("", text: pathBinding)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        chooseFolder()
                    } label: {
                        Image(systemName: "magnifyingglass.circle.fill")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.bordered)
                    .help("Choose folder")
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Group items into subfolders")
                    .font(.system(size: 11))
                Picker("", selection: $model.grouping) {
                    ForEach(Grouping.allCases, id: \.self) { grouping in
                        Text(grouping.title).tag(grouping)
                    }
                }
                .labelsHidden()
                .frame(width: 150, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Clean frequency")
                    .padding(.top, 8)
                    .font(.system(size: 11))
                Picker("", selection: $model.frequency) {
                    ForEach(Frequency.allCases, id: \.self) { frequency in
                        Text(frequency.title).tag(frequency)
                    }
                }
                .labelsHidden()
                .frame(width: 150, alignment: .leading)
            }

            Toggle("Skip items with labels", isOn: $model.skipLabeled)
                .font(.system(size: 11))
                .toggleStyle(.checkbox)

            Toggle("Show menu bar icon", isOn: $model.showMenuBarIcon)
                .font(.system(size: 11))
                .toggleStyle(.checkbox)
        }
        .controlSize(.small)
        .padding(16)
        .frame(width: PreferencesWindowController.contentWidth, alignment: .leading)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        panel.directoryURL = model.destinationURL
        if panel.runModal() == .OK, let url = panel.url {
            model.destinationPath = (url.path as NSString).abbreviatingWithTildeInPath
        }
    }
}
