import Foundation
import HealthKit
import CoreMotion
import Observation

@Observable
class WorkoutManager: NSObject {
    let healthStore = HKHealthStore()
    private let altimeter = CMAltimeter()

    var session: HKWorkoutSession?
    var builder: HKLiveWorkoutBuilder?

    var heartRate: Double = 0
    var distance: Double = 0
    var startDate: Date?
    var elevation: Double = 0
    var elevationGain: Double = 0
    var isActive = false

    private var lastRelativeAltitude: Double?
    private var cumulativeElevationGain: Double = 0

    var heartRateZone: Int {
        let maxHR = 190.0
        let pct = heartRate / maxHR
        switch pct {
        case ..<0.5: return 0
        case 0.5..<0.6: return 1
        case 0.6..<0.7: return 2
        case 0.7..<0.8: return 3
        case 0.8..<0.9: return 4
        default: return 5
        }
    }

    func requestAuthorization() async throws {
        let typesToShare: Set = [HKQuantityType.workoutType()]
        let typesToRead: Set<HKObjectType> = [
            HKQuantityType(.heartRate),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.distanceDownhillSnowSports),
            HKObjectType.workoutType()
        ]
        try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    func startWorkout() async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .downhillSkiing
        configuration.locationType = .outdoor

        session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
        builder = session?.associatedWorkoutBuilder()
        builder?.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore,
                                                      workoutConfiguration: configuration)

        session?.delegate = self
        builder?.delegate = self

        let start = Date()
        startDate = start

        session?.startActivity(with: start)
        try await builder?.beginCollection(at: start)

        isActive = true
        startAltimeterUpdates()
    }

    func endWorkout() async {
        guard isActive else { return }
        isActive = false

        if let session, session.state == .running || session.state == .paused {
            session.end()
        }
        if let builder {
            try? await builder.endCollection(at: Date())
            _ = try? await builder.finishWorkout()
        }
        stopAltimeterUpdates()
    }

    // MARK: - Altimeter

    private func startAltimeterUpdates() {
        lastRelativeAltitude = nil
        cumulativeElevationGain = 0

        if CMAltimeter.isRelativeAltitudeAvailable() {
            altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, error in
                guard let self, let data, error == nil else { return }
                let current = data.relativeAltitude.doubleValue
                if let last = self.lastRelativeAltitude {
                    let delta = current - last
                    if delta > 0 {
                        self.cumulativeElevationGain += delta
                    }
                }
                self.lastRelativeAltitude = current
                self.elevationGain = self.cumulativeElevationGain
            }
        }

        if CMAltimeter.isAbsoluteAltitudeAvailable() {
            altimeter.startAbsoluteAltitudeUpdates(to: .main) { [weak self] data, error in
                guard let self, let data, error == nil else { return }
                self.elevation = data.altitude
            }
        }
    }

    private func stopAltimeterUpdates() {
        altimeter.stopRelativeAltitudeUpdates()
        if CMAltimeter.isAbsoluteAltitudeAvailable() {
            altimeter.stopAbsoluteAltitudeUpdates()
        }
    }

    // MARK: - Statistics

    private func updateStatistics() {
        guard let builder else { return }

        if let stats = builder.statistics(for: HKQuantityType(.heartRate)) {
            let unit = HKUnit.count().unitDivided(by: .minute())
            heartRate = stats.mostRecentQuantity()?.doubleValue(for: unit) ?? 0
        }

        if let stats = builder.statistics(for: HKQuantityType(.distanceDownhillSnowSports)) {
            distance = stats.sumQuantity()?.doubleValue(for: .meter()) ?? 0
        }
    }
}

// MARK: - HKWorkoutSessionDelegate

extension WorkoutManager: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession,
                                    didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState,
                                    date: Date) {
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession,
                                    didFailWithError error: Error) {
    }
}

// MARK: - HKLiveWorkoutBuilderDelegate

extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder,
                                    didCollectDataOf collectedTypes: Set<HKSampleType>) {
        DispatchQueue.main.async { [weak self] in
            self?.updateStatistics()
        }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
    }
}
