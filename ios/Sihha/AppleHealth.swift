import Foundation
import HealthKit

/// Watch data from Apple Health (Apple Watch and the iPhone itself), read only. The HUAWEI version reads HUAWEI Health
/// the same way; stress has no Apple Health equivalent, so it stays empty here unless a file brings it.
@MainActor
enum AppleHealth {
    static let name = "Apple Health"
    private static let store = HKHealthStore()

    static var available: Bool { HKHealthStore.isHealthDataAvailable() }

    private enum Kind {
        case sum(HKQuantityTypeIdentifier, HKUnit, Double)
        case average(HKQuantityTypeIdentifier, HKUnit, Double)
        case sleep
    }

    private static func kind(_ m: Metric) -> Kind? {
        switch m {
        case .steps: return .sum(.stepCount, .count(), 1)
        case .exercise: return .sum(.appleExerciseTime, .minute(), 1)
        case .heart: return .average(.heartRate, HKUnit.count().unitDivided(by: .minute()), 1)
        case .restingHeart: return .average(.restingHeartRate, HKUnit.count().unitDivided(by: .minute()), 1)
        case .oxygen: return .average(.oxygenSaturation, .percent(), 100)
        case .breathing: return .average(.respiratoryRate, HKUnit.count().unitDivided(by: .minute()), 1)
        case .skinTemp: return .average(.appleSleepingWristTemperature, .degreeCelsius(), 1)
        case .sleep: return .sleep
        case .stress: return nil
        }
    }

    /// The metrics Apple Health can give.
    static var metrics: [Metric] { Metric.allCases.filter { kind($0) != nil } }

    private static var readTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>()
        for m in metrics {
            switch kind(m) {
            case .sum(let id, _, _), .average(let id, _, _): types.insert(HKQuantityType(id))
            case .sleep: types.insert(HKCategoryType(.sleepAnalysis))
            case nil: break
            }
        }
        return types
    }

    /// Shows Apple's own permission sheet the first time; later calls return at once.
    static func requestAccess() async throws {
        try await store.requestAuthorization(toShare: [], read: readTypes)
    }

    /// One value per day for the last `days` days (days with no data are absent).
    static func read(_ m: Metric, days: Int) async throws -> [DayValue] {
        guard let kind = kind(m) else { return [] }
        let calendar = Calendar.current
        let end = Date()
        let start = calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: end)) ?? end
        let range = HKQuery.predicateForSamples(withStart: start, end: end)
        switch kind {
        case .sum(let id, let unit, let scale), .average(let id, let unit, let scale):
            let isSum: Bool
            if case .sum = kind { isSum = true } else { isSum = false }
            let descriptor = HKStatisticsCollectionQueryDescriptor(
                predicate: HKSamplePredicate.quantitySample(type: HKQuantityType(id), predicate: range),
                options: isSum ? .cumulativeSum : .discreteAverage,
                anchorDate: start,
                intervalComponents: DateComponents(day: 1))
            let collection = try await descriptor.result(for: store)
            var out: [DayValue] = []
            collection.enumerateStatistics(from: start, to: end) { stats, _ in
                let q = isSum ? stats.sumQuantity() : stats.averageQuantity()
                if let q { out.append(DayValue(date: Day.string(stats.startDate), value: q.doubleValue(for: unit) * scale)) }
            }
            return out
        case .sleep:
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: range)],
                sortDescriptors: [SortDescriptor(\.startDate)])
            let samples = try await descriptor.result(for: store)
            let asleep = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
            var hours: [String: Double] = [:]
            for s in samples where asleep.contains(s.value) {
                hours[Day.string(s.endDate), default: 0] += s.endDate.timeIntervalSince(s.startDate) / 3600
            }
            return hours.map { DayValue(date: $0.key, value: $0.value) }.sorted { $0.date < $1.date }
        }
    }

    /// Reads every metric for the last 30 days into the app's cache; returns how many metrics had data.
    static func syncAll(into data: HealthData) async throws -> Int {
        try await requestAccess()
        var got: [Metric: [DayValue]] = [:]
        for m in metrics {
            if let list = try? await read(m, days: 30), !list.isEmpty { got[m] = list }
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        data.putSeries(got, stamp: name + " · " + f.string(from: Date()))
        return got.count
    }
}
