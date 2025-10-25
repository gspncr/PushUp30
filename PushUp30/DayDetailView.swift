import SwiftUI

struct DayDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: ChallengeStore

    @State var day: DayLog
    @State private var newRepsText = ""

    var body: some View {
        NavigationStack {
            Form {
                // ===== Existing Sets =====
                Section("Sets") {
                    if day.sets.isEmpty {
                        Text("No sets recorded.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(day.sets.indices, id: \.self) { i in
                            HStack {
                                Text(day.sets[i].startedAt, style: .time)
                                Spacer()
                                Stepper(value: $day.sets[i].reps, in: 0...500) {
                                    Text("\(day.sets[i].reps) reps")
                                }
                            }
                        }
                        .onDelete { idx in
                            day.sets.remove(atOffsets: idx)
                        }
                    }
                }

                // ===== Add New Set =====
                Section("Add a Set") {
                    TextField("Reps (e.g. 30)", text: $newRepsText)
                        .keyboardType(.numberPad)
                    Button {
                        let reps = Int(newRepsText) ?? 0
                        guard reps > 0 else { return }
                        let newSet = SetEntry(
                            id: UUID(),
                            startedAt: Date(),
                            endedAt: Date(),
                            reps: reps
                        )
                        day.sets.append(newSet)
                        newRepsText = ""
                    } label: {
                        Label("Add Set", systemImage: "plus.circle.fill")
                    }
                }

                // ===== Daily Target =====
                Section("Target") {
                    Stepper(value: $day.target, in: 50...500, step: 10) {
                        Text("Daily Target: \(day.target)")
                    }
                }
            }
            .navigationTitle(
                day.date.formatted(
                    Date.FormatStyle(date: .abbreviated, time: .omitted)
                )
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.updateDay(day)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
