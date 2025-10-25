import Foundation
import UserNotifications
#if canImport(UIKit)
import UIKit
#endif

@MainActor
final class ChallengeStore: ObservableObject {
    // MARK: - Config
    private let pastPadding = 30            // days before today
    private let futurePadding = 30          // days after today
    private var spanDays: Int { pastPadding + 1 + futurePadding } // 61

    // MARK: - Published state
    @Published private(set) var challenge: Challenge
    @Published var defaultTarget: Int { didSet { save(); recalcStreak() } }
    @Published var lastMilestoneHit: Int?
    @Published var streak: Int = 0

    // MARK: - Persistence
    private let saveURL: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("pushup30.json")
    }()

    // MARK: - Idle auto-end
    private var idleTimer: Timer?
    private let inactivitySeconds: Int = 60

    // MARK: - Init
    init() {
        if let data = try? Data(contentsOf: saveURL),
           let decoded = try? JSONDecoder().decode(Snapshot.self, from: data) {
            self.challenge = decoded.challenge
            self.defaultTarget = decoded.defaultTarget
            normalizeWindowAroundToday()     // ensure −30…+30 and real dates exist
        } else {
            let target = 200
            self.defaultTarget = target
            self.challenge = ChallengeStore.makeNewChallenge(defaultTarget: target,
                                                             pastPadding: pastPadding,
                                                             futurePadding: futurePadding)
            save()
        }
        recalcStreak()
    }

    // MARK: - Indices / Today
    /// Prefer exact date match; fallback to math if needed
    var todayIndex: Int {
        if let idx = challenge.days.firstIndex(where: {
            Calendar.current.isDate($0.date, inSameDayAs: Date())
        }) {
            return idx
        }
        let start = Calendar.current.startOfDay(for: challenge.startDate)
        let today = Calendar.current.startOfDay(for: Date())
        let d = Calendar.current.dateComponents([.day], from: start, to: today).day ?? pastPadding
        return max(0, min(d, challenge.days.count - 1))
    }

    var today: DayLog {
        ensureWindowIfNeeded()
        return challenge.days[todayIndex]
    }

    // MARK: - Streak
    private func computeStreak() -> Int {
        guard !challenge.days.isEmpty else { return 0 }
        let endCandidate = todayIndex
        let end = (challenge.days[endCandidate].completed >= challenge.days[endCandidate].target)
            ? endCandidate
            : max(0, endCandidate - 1)

        var s = 0
        if end >= 0 {
            for i in stride(from: end, through: 0, by: -1) {
                let d = challenge.days[i]
                if d.completed >= d.target { s += 1 } else { break }
            }
        }
        return s
    }
    private func recalcStreak() { streak = computeStreak() }

    // MARK: - Public mutations (UI)
    /// Route all rep changes through the set-based path (keeps completed == sum(sets))
    func addReps(_ n: Int) { addRepsToOpenSet(n) }

    func addRepsToOpenSet(_ n: Int) {
        guard n != 0 else { return }
        ensureWindowIfNeeded()
        var d = challenge.days[todayIndex]
        let prev = d.completed

        if let i = d.sets.firstIndex(where: { $0.endedAt == nil }) {
            var s = d.sets[i]
            s.reps = max(0, s.reps + n)
            d.sets[i] = s
        } else {
            guard n > 0 else { return } // don't create empty/open set for negatives
            let new = SetEntry(startedAt: Date(), endedAt: nil, reps: n)
            d.sets.insert(new, at: 0)
        }

        d.completed = d.sets.reduce(0) { $0 + $1.reps }
        challenge.days[todayIndex] = d
        save(); recalcStreak()

        restartIdleTimer()
        updateMilestone(previous: prev, new: d.completed, target: d.target)
        Haptics.bumpIfMilestone(d.completed)
    }

    func endSet() {
        ensureWindowIfNeeded()
        var d = challenge.days[todayIndex]
        if let i = d.sets.firstIndex(where: { $0.endedAt == nil }) {
            var s = d.sets[i]
            s.endedAt = Date()
            d.sets[i] = s
            d.completed = d.sets.reduce(0) { $0 + $1.reps }
            challenge.days[todayIndex] = d
            save(); recalcStreak()
        }
        invalidateIdleTimer()
    }

    /// Manual logging: add a finished set (for users who log after the workout)
    func addFinishedSet(reps: Int, durationSeconds: Int?) {
        guard reps > 0 else { return }
        ensureWindowIfNeeded()
        var d = challenge.days[todayIndex]
        let prev = d.completed

        let end = Date()
        let start = end.addingTimeInterval(-TimeInterval(max(0, durationSeconds ?? 0)))
        let s = SetEntry(startedAt: start, endedAt: end, reps: reps)

        d.sets.insert(s, at: 0)
        d.completed = d.sets.reduce(0) { $0 + $1.reps }
        challenge.days[todayIndex] = d
        save(); recalcStreak()

        updateMilestone(previous: prev, new: d.completed, target: d.target)
        Haptics.bumpIfMilestone(d.completed)
    }

    func setTodayTarget(_ t: Int) {
        ensureWindowIfNeeded()
        var d = challenge.days[todayIndex]
        d.target = t
        challenge.days[todayIndex] = d
        save(); recalcStreak()
    }

    func restart() {
        self.challenge = Self.makeNewChallenge(defaultTarget: defaultTarget,
                                               pastPadding: pastPadding,
                                               futurePadding: futurePadding)
        save(); recalcStreak()
    }

    // MARK: - History editing entry-point
    func updateDay(_ updated: DayLog) {
        var d = updated
        d.completed = d.sets.reduce(0) { $0 + $1.reps }

        // If day exists, replace; if not (e.g., out-of-window), ignore
        if let idx = challenge.days.firstIndex(where: { $0.id == d.id }) {
            let wasComplete = challenge.days[idx].completed >= challenge.days[idx].target
            challenge.days[idx] = d
            save(); recalcStreak()

            // Ping today celebration if today flips to complete
            if idx == todayIndex, !wasComplete, d.completed >= d.target {
                lastMilestoneHit = 100
            }
        }
    }

    // MARK: - Read helpers for UI
    var hasOpenSet: Bool {
        ensureWindowIfNeeded()
        return challenge.days[todayIndex].sets.contains { $0.endedAt == nil }
    }

    var openSetStart: Date? {
        ensureWindowIfNeeded()
        return challenge.days[todayIndex].sets.first(where: { $0.endedAt == nil })?.startedAt
    }

    // MARK: - Notifications (optional)
    func requestNotifications() async {
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    func scheduleDailyReminder(hour: Int = 19, minute: Int = 0) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        var dc = DateComponents(); dc.hour = hour; dc.minute = minute
        let content = UNMutableNotificationContent()
        content.title = "Push-ups today?"
        content.body = "Knock out a set now and keep the streak alive."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
        let req = UNNotificationRequest(identifier: "daily_pushups", content: content, trigger: trigger)
        center.add(req)
    }

    // MARK: - Window management (−30…+30 around today)
    private func ensureWindowIfNeeded() {
        // If array length or dates drift, normalize
        if challenge.days.count != spanDays ||
            todayIndex < 0 || todayIndex >= challenge.days.count ||
            !Calendar.current.isDate(challenge.days[todayIndex].date, inSameDayAs: Date()) {
            normalizeWindowAroundToday()
        }
    }

    private func normalizeWindowAroundToday() {
        let todaySoD = Calendar.current.startOfDay(for: Date())
        let start = Calendar.current.date(byAdding: .day, value: -pastPadding, to: todaySoD)!
        var days: [DayLog] = []

        for i in 0..<spanDays {
            let date = Calendar.current.date(byAdding: .day, value: i, to: start)!
            let dateSoD = Calendar.current.startOfDay(for: date)

            if let existing = challenge.days.first(where: { Calendar.current.isDate($0.date, inSameDayAs: dateSoD) }) {
                days.append(existing)
            } else {
                days.append(DayLog(date: dateSoD, target: defaultTarget))
            }
        }

        challenge.startDate = start
        challenge.days = days
        save(); recalcStreak()
    }

    private static func makeNewChallenge(defaultTarget: Int, pastPadding: Int, futurePadding: Int) -> Challenge {
        let todaySoD = Calendar.current.startOfDay(for: Date())
        let start = Calendar.current.date(byAdding: .day, value: -pastPadding, to: todaySoD)!
        var days: [DayLog] = []
        let spanDays = pastPadding + 1 + futurePadding

        for i in 0..<spanDays {
            let date = Calendar.current.date(byAdding: .day, value: i, to: start)!
            let dateSoD = Calendar.current.startOfDay(for: date)
            days.append(DayLog(date: dateSoD, target: defaultTarget))
        }
        return Challenge(startDate: start, days: days)
    }

    // MARK: - Milestones
    private func updateMilestone(previous: Int, new: Int, target: Int) {
        guard target > 0 else { return }
        let pPrev = Double(previous) / Double(target)
        let pNew  = Double(new) / Double(target)

        let thresholds: [Int: Double] = [25:0.25, 50:0.50, 75:0.75, 100:1.0]
        for (k, t) in thresholds.sorted(by: { $0.value < $1.value }) {
            if pPrev < t && pNew >= t { lastMilestoneHit = k; break }
        }
    }

    // MARK: - Idle auto-end
    private func restartIdleTimer() {
        invalidateIdleTimer()
        idleTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(inactivitySeconds),
                                         repeats: false) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.async { self.autoEndIfIdle() }
        }
    }

    private func invalidateIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = nil
    }

    private func autoEndIfIdle() {
        ensureWindowIfNeeded()
        var d = challenge.days[todayIndex]
        if let i = d.sets.firstIndex(where: { $0.endedAt == nil }) {
            var s = d.sets[i]
            s.endedAt = Date()
            d.sets[i] = s
            d.completed = d.sets.reduce(0) { $0 + $1.reps }
            challenge.days[todayIndex] = d
            save(); recalcStreak()
        }
    }

    // MARK: - Persistence
    private func save() {
        let snap = Snapshot(challenge: challenge, defaultTarget: defaultTarget)
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: saveURL)
        }
    }

    private struct Snapshot: Codable {
        var challenge: Challenge
        var defaultTarget: Int
    }

    // Public hook if you want to force a refresh from views
    func recomputeStreak() { recalcStreak() }
}

// MARK: - Tiny Haptics Helper
enum Haptics {
    static func bumpIfMilestone(_ reps: Int) {
        #if canImport(UIKit)
        guard reps > 0 else { return }
        let milestones = [50, 100, 150, 200, 250, 300]
        if milestones.contains(reps) {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        }
        #endif
    }
}
