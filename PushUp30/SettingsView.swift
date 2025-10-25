import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: ChallengeStore
    @State private var hour: Int = 19
    @State private var minute: Int = 0

    var body: some View {
        NavigationStack {
            Form {
                Section("Default Daily Target") {
                    Stepper(value: $store.defaultTarget, in: 200...300, step: 10) {
                        Text("\(store.defaultTarget) reps")
                    }
                    Text("New 30-day cycles will start with this target. You can still tweak today’s target from the main screen.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Reminder") {
                    HStack {
                        Picker("Hour", selection: $hour) {
                            ForEach(0..<24, id: \.self) { Text("\($0)") }
                        }.pickerStyle(.wheel)
                        Picker("Min", selection: $minute) {
                            ForEach([0,5,10,15,20,25,30,35,40,45,50,55], id: \.self) { Text("\($0)") }
                        }.pickerStyle(.wheel)
                    }.frame(height: 120)
                    Button("Schedule Daily Reminder") {
                        store.scheduleDailyReminder(hour: hour, minute: minute)
                    }
                }
                Section {
                    Button("Export Summary (copy)") {
                        UIPasteboard.general.string = exportSummary(store: store)
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }

    private func exportSummary(store: ChallengeStore) -> String {
        let done = store.challenge.days.map { $0.completed }.reduce(0,+)
        let hit = store.challenge.days.filter { $0.completed >= $0.target }.count
        return "Push-Up 30 Summary: \(done) reps total; \(hit)/30 days hit."
    }
}
