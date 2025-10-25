import Foundation

struct DayLog: Identifiable, Codable {
    let id: UUID
    let date: Date // midnight-local for the day
    var target: Int
    var completed: Int
    var sets: [SetEntry]

    init(date: Date, target: Int) {
        self.id = UUID()
        self.date = date.startOfDay()
        self.target = target
        self.completed = 0
        self.sets = []
    }
}

struct SetEntry: Identifiable, Codable {
    let id: UUID
    let startedAt: Date
    var endedAt: Date?
    var reps: Int

    init() {
        id = UUID()
        startedAt = Date()
        endedAt = nil
        reps = 0
    }

    init(id: UUID = UUID(), startedAt: Date, endedAt: Date?, reps: Int) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.reps = reps
    }
}

struct Challenge: Codable {
    var startDate: Date
    var days: [DayLog] // 30 items
}

extension Date {
    func startOfDay() -> Date {
        Calendar.current.startOfDay(for: self)
    }

    var dayIndexFromStart: Int {  // if you renamed it
        0
    }

    func dayIndexFrom(_ start: Date) -> Int {
        let d = Calendar.current.dateComponents([.day],
                                                from: start.startOfDay(),
                                                to: self.startOfDay()).day ?? 0
        return max(0, d)
    }
}

