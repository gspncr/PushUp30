import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: ChallengeStore
    @State private var showSettings = false
    @State private var showHistory = false

    // UI feedback
    @State private var toastMessage: String?
    @State private var showGoalOverlay = false

    // Manual log sheet
    @State private var showLogSetSheet = false

    var body: some View {
        ZStack {
            // Background fills behind notch/home indicator
            Color(.systemGroupedBackground).ignoresSafeArea()

            // ===== Scrollable main content so nothing gets clipped on small screens =====
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    // Spacer to give breathing room under the top header inset
                    Spacer(minLength: 8)

                    // ----- Progress card -----
                    VStack(spacing: 14) {
                        let day = store.today

                        // Entire ring tappable: +1 to current set (gesture-based for reliability in ScrollView)
                        ZStack {
                            Circle()
                                .fill(Color.clear)
                                .contentShape(Circle())

                            ProgressRing(
                                progress: min(1, Double(day.completed) / Double(max(1, day.target))),
                                label: "\(day.completed)/\(day.target)"
                            )
                            .allowsHitTesting(false)
                        }
                        .frame(width: 200, height: 200)
                        .highPriorityGesture(
                            TapGesture().onEnded {
                                store.addRepsToOpenSet(1)
                            }
                        )
                        .accessibilityLabel("Add 1 rep to current set")

                        Text("Day \(min(store.todayIndex + 1, 30)) of 30")
                            .font(.headline)
                            .foregroundStyle(.secondary)

                        // Quick add row
                        HStack(spacing: 12) {
                            Button(action: { store.addReps(-1) }) {
                                Label("−1", systemImage: "minus.circle")
                            }
                            .buttonStyle(.bordered)

                            Button(action: { store.addReps(1) }) {
                                Label("+1", systemImage: "plus.circle.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)

                            Button(action: { store.addReps(10) }) {
                                Label("+10", systemImage: "plus.circle")
                            }
                            .buttonStyle(.bordered)
                        }

                        // Auto-set controls / recap
                        SetControls()

                        // Target slider + Manual log button
                        VStack(spacing: 8) {
                            Text("Daily Target: \(store.today.target)")
                            Slider(value: Binding(
                                get: { Double(store.today.target) },
                                set: { store.setTodayTarget(Int($0)) }
                            ), in: 200...300, step: 10)

                            Button(action: { showLogSetSheet = true }) {
                                Label("Log Finished Set", systemImage: "square.and.pencil")
                            }
                            .buttonStyle(.bordered)
                            .padding(.top, 2)
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 6)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
                    .padding(.horizontal)

                    // Spacer to ensure content can scroll above the bottom bar
                    Spacer(minLength: 80)
                }
            }

            // ===== Goal celebration overlay =====
            if showGoalOverlay {
                GoalCelebrateView()
                    .transition(.scale.combined(with: .opacity))
                    .zIndex(2)
            }

            // ===== Toast (motivation messages) =====
            if let msg = toastMessage {
                ToastView(text: msg)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(3)
            }
        }
        // Sheets
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showHistory) { HistoryView() }
        .sheet(isPresented: $showLogSetSheet) { LogSetSheet() }

        // App tasks
        .task {
            await store.requestNotifications()
            store.scheduleDailyReminder()
        }

        // Milestones: 25/50/75/100
        .onReceive(store.$lastMilestoneHit) { hit in
            guard let hit = hit else { return }
            switch hit {
            case 25: showToast("Nice start — 25% done! 🔥")
            case 50: showToast("Halfway there — keep going! 💪")
            case 75: showToast("75% — one big push left! 🚀")
            case 100:
                showToast("Goal hit — beast mode! 🏆")
                showGoal()
            default: break
            }
        }

        // ===== Top safe-area inset (HEADER) =====
        .safeAreaInset(edge: .top) {
            HStack {
                Text("Push-Up 30")
                    .font(.title2).bold()
                Spacer()
                // 🔥 Use the published streak so it updates on history edits
                Label("\(store.streak)", systemImage: "flame.fill")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(.thinMaterial, in: Capsule())
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.clear)
        }
        .id(store.streak) 
        
        .onAppear {
            store.recomputeStreak()
        }

        // ===== Bottom safe-area inset (ACTIONS) =====
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button(action: { showHistory = true }) {
                    Label("History", systemImage: "clock.arrow.circlepath")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button(action: { showSettings = true }) {
                    Label("Settings", systemImage: "gearshape")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
    }

    // MARK: - Helpers (toast & goal)
    private func showToast(_ text: String) {
        withAnimation(.spring()) { toastMessage = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeInOut) { toastMessage = nil }
        }
    }

    private func showGoal() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            showGoalOverlay = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeOut) { showGoalOverlay = false }
        }
    }
}

// MARK: - Set controls (auto-set UI)
struct SetControls: View {
    @EnvironmentObject var store: ChallengeStore
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Sets").font(.subheadline).bold()
                Spacer()
                if store.hasOpenSet, let start = store.openSetStart {
                    ActiveSetBadge(start: start)
                }
            }
            HStack(spacing: 12) {
                Button(action: { store.addRepsToOpenSet(1) }) {
                    Label("+1 to Set", systemImage: "dumbbell.fill")
                }
                .buttonStyle(.borderedProminent)

                if store.hasOpenSet {
                    Button(action: { store.endSet() }) {
                        Label("Finish Set", systemImage: "checkmark.circle")
                    }
                    .buttonStyle(.bordered)
                }
            }
            TodaySetsList()
        }
        .padding(.horizontal)
    }
}

// MARK: - Badge showing active set duration (updates every second)
struct ActiveSetBadge: View {
    let start: Date
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let secs = Int(Date().timeIntervalSince(start))
            Text("Active \(String(format: "%02d:%02d", secs/60, secs%60))")
                .font(.caption)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(.thinMaterial)
                .clipShape(Capsule())
        }
    }
}

// MARK: - Today sets list (compact)
struct TodaySetsList: View {
    @EnvironmentObject var store: ChallengeStore
    var body: some View {
        let day = store.today
        if !day.sets.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(day.sets) { set in
                    HStack {
                        Text(set.startedAt, style: .time)
                        Spacer()
                        if let end = set.endedAt {
                            let dur = Int(end.timeIntervalSince(set.startedAt))
                            Text("\(set.reps) reps • \(dur/60)m \(dur%60)s")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        } else {
                            Text("\(set.reps) reps • active")
                                .monospacedDigit()
                                .foregroundStyle(.blue)
                        }
                    }
                    .font(.caption)
                }
            }
        }
    }
}

// MARK: - Toast
struct ToastView: View {
    let text: String
    var body: some View {
        VStack {
            HStack {
                Image(systemName: "bolt.heart.fill")
                Text(text).bold()
                Spacer()
            }
            .padding()
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(radius: 6)
            Spacer()
        }
        .padding()
        .safeAreaPadding(.top) // keep toast below the notch
    }
}

// MARK: - Goal celebration overlay (simple)
struct GoalCelebrateView: View {
    @State private var scale: CGFloat = 0.6
    @State private var opacity: Double = 0.0
    var body: some View {
        ZStack {
            Color.black.opacity(0.15).ignoresSafeArea()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 120, weight: .bold))
                .foregroundStyle(.green)
                .scaleEffect(scale)
                .opacity(opacity)
                .onAppear {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                        scale = 1.0; opacity = 1.0
                    }
                }
        }
    }
}

// MARK: - Manual log sheet (add finished set after the fact)
struct LogSetSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: ChallengeStore
    @State private var repsText = ""
    @State private var durationText = "" // seconds (optional)

    var body: some View {
        NavigationStack {
            Form {
                Section("Finished Set") {
                    TextField("Reps (e.g. 30)", text: $repsText)
                        .keyboardType(.numberPad)
                    TextField("Duration seconds (optional)", text: $durationText)
                        .keyboardType(.numberPad)
                }
                Section {
                    Button("Save Set") {
                        let reps = Int(repsText) ?? 0
                        let secs = Int(durationText)
                        guard reps > 0 else { return }
                        store.addFinishedSet(reps: reps, durationSeconds: secs)
                        dismiss()
                    }
                    .disabled((Int(repsText) ?? 0) <= 0)

                    Button("Cancel", role: .cancel) { dismiss() }
                }
            }
            .navigationTitle("Log Finished Set")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Progress ring (dependency-free)
struct ProgressRing: View {
    let progress: Double
    let label: String

    var body: some View {
        ZStack {
            Circle().stroke(.gray.opacity(0.15), lineWidth: 18)

            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 18, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(radius: progress >= 1 ? 8 : 2, y: 2)
                .animation(.easeInOut(duration: 0.35), value: progress)

            Text(label).font(.title2).bold().monospacedDigit()
        }
    }
}
