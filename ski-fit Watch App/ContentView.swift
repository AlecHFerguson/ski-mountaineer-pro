import SwiftUI
import HealthKit

struct ContentView: View {
    @State private var manager = WorkoutManager()

    var body: some View {
        if manager.isActive {
            WorkoutView(manager: manager)
        } else {
            StartView(manager: manager)
        }
    }
}

// MARK: - Start View

struct StartView: View {
    var manager: WorkoutManager

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "figure.skiing.downhill")
                .font(.system(size: 40))
                .foregroundStyle(.blue)

            Text("Ski Fit")
                .font(.headline)

            Button {
                Task {
                    try? await manager.requestAuthorization()
                    try? await manager.startWorkout()
                }
            } label: {
                Label("Start", systemImage: "play.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
        }
    }
}

// MARK: - Workout View

struct WorkoutView: View {
    var manager: WorkoutManager

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    heartRateSection
                    Divider()
                    timeSection(at: context.date)
                    Divider()
                    distanceSection
                    Divider()
                    elevationSection

                    Button {
                        Task { await manager.endWorkout() }
                    } label: {
                        Label("End Workout", systemImage: "stop.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .padding(.top, 8)
                }
                .padding(.horizontal)
            }
        }
    }

    // MARK: Heart Rate

    private var heartRateSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(.red)
                Text("\(Int(manager.heartRate))")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                Text("BPM")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text(heartRateZoneLabel)
                .font(.caption2)
                .fontWeight(.semibold)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(heartRateZoneColor.opacity(0.3))
                .clipShape(Capsule())
                .foregroundStyle(heartRateZoneColor)
        }
    }

    // MARK: Time

    private func timeSection(at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: "timer")
                    .foregroundStyle(.yellow)
                Text(elapsedTimeString(at: date))
                    .font(.system(.body, design: .monospaced))
            }

            HStack {
                Image(systemName: "clock")
                    .foregroundStyle(.cyan)
                Text(date, format: .dateTime.hour().minute())
                    .font(.system(.body, design: .rounded))
            }
        }
    }

    // MARK: Distance

    private var distanceSection: some View {
        HStack {
            Image(systemName: "ruler")
                .foregroundStyle(.blue)
            let miles = manager.distance * 0.000621371
            Text(String(format: "%.2f", miles))
                .font(.system(.body, design: .rounded))
                .fontWeight(.semibold)
            Text("mi")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Elevation

    private var elevationSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: "arrow.up.right")
                    .foregroundStyle(.green)
                let gainFt = manager.elevationGain * 3.28084
                Text(String(format: "%.0f", gainFt))
                    .font(.system(.body, design: .rounded))
                    .fontWeight(.semibold)
                Text("ft gained")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Image(systemName: "mountain.2")
                    .foregroundStyle(.purple)
                let elevFt = manager.elevation * 3.28084
                Text(String(format: "%.0f", elevFt))
                    .font(.system(.body, design: .rounded))
                    .fontWeight(.semibold)
                Text("ft elev")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Helpers

    private func elapsedTimeString(at date: Date) -> String {
        guard let start = manager.startDate else { return "00:00:00" }
        let elapsed = max(0, date.timeIntervalSince(start))
        let hours = Int(elapsed) / 3600
        let minutes = (Int(elapsed) % 3600) / 60
        let seconds = Int(elapsed) % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    private var heartRateZoneLabel: String {
        switch manager.heartRateZone {
        case 1: return "Zone 1"
        case 2: return "Zone 2"
        case 3: return "Zone 3"
        case 4: return "Zone 4"
        case 5: return "Zone 5"
        default: return "--"
        }
    }

    private var heartRateZoneColor: Color {
        switch manager.heartRateZone {
        case 1: return .blue
        case 2: return .green
        case 3: return .yellow
        case 4: return .orange
        case 5: return .red
        default: return .gray
        }
    }
}

#Preview {
    ContentView()
}

