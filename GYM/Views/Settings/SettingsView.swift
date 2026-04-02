import SwiftUI
import SwiftData

struct SettingsView: View {
    var body: some View {
        List {
            Section("Your Data") {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "icloud.fill")
                        .font(.title2)
                        .foregroundStyle(.blue)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("iCloud Backup")
                            .font(.headline)
                        Text("All your workout data is stored locally on this device using SwiftData. If you have iCloud Backup enabled in Settings → [Your Name] → iCloud → iCloud Backup, your GYM data is automatically included in every device backup.\n\nTo restore your data, simply restore your device from an iCloud Backup.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Storage") {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "internaldrive.fill")
                        .font(.title2)
                        .foregroundStyle(.orange)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Local Storage")
                            .font(.headline)
                        Text("Exercise images you upload are saved to the app's Documents folder on your device. This folder is included in iCloud device backups.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("About") {
                HStack {
                    Label("App Version", systemImage: "info.circle")
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                        .foregroundStyle(.secondary)
                }

                Link(destination: URL(string: "https://support.apple.com/en-us/108978")!) {
                    Label("About iCloud Backup", systemImage: "arrow.up.right.square")
                }
            }

            Section("Privacy") {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "hand.raised.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Your data stays with you")
                            .font(.headline)
                        Text("GYM does not collect, transmit, or share any personal data. No account or internet connection is required.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Settings")
    }
}
