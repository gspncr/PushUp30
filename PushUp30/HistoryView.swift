import SwiftUI

struct HistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: ChallengeStore

    @State private var selectedDay: DayLog?

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.challenge.days) { day in
                    Button {
                        selectedDay = day
                    } label: {
                        HStack {
                            // Date label with "Today" badge
                            if Calendar.current.isDate(day.date, inSameDayAs: Date()) {
                                Text("Today")
                                    .bold()
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.thinMaterial, in: Capsule())
                            } else {
                                Text(day.date, style: .date)
                            }

                            Spacer()

                            // Completed/Target with color cue
                            Text("\(day.completed)/\(day.target)")
                                .monospacedDigit()
                                .foregroundStyle(day.completed >= day.target ? .green : .secondary)
                        }
                    }
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .sheet(item: $selectedDay) { day in
                DayDetailView(day: day)
                    .environmentObject(store)
            }
        }
    }
}
