import SwiftUI

/// Opened from the home screen and the battle menu. Changes apply straight away.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.enemyPreview) private var preview = EnemyPreview.standard
    @AppStorage(PreferenceKey.haptics) private var haptics = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(EnemyPreview.allCases, id: \.self) { choice in
                        row(choice)
                    }
                } header: {
                    Text("Enemy preview")
                } footer: {
                    Text("How much the enemy gives away about its next move.")
                }
                .listRowBackground(Theme.raised)

                Section {
                    Toggle("Vibration", isOn: $haptics)
                }
                .listRowBackground(Theme.raised)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
    }

    private func row(_ choice: EnemyPreview) -> some View {
        Button { preview = choice } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(choice.title).font(.headline).foregroundStyle(Theme.text)
                    Text(choice.summary).font(.subheadline).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "checkmark")
                    .font(.headline).foregroundStyle(Theme.accent)
                    .opacity(preview == choice ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(preview == choice ? [.isButton, .isSelected] : .isButton)
    }
}
