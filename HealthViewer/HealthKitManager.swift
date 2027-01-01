import Foundation
import HealthKit

struct DaySteps: Identifiable {
    let id = UUID()
    let date: Date
    let steps: Double
}

struct HRVPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}

struct PeriodStats {
    var days: Int = 7
    var avgSteps: Double = 0
    var avgSleepHours: Double = 0
    var avgHeartRate: Double?
    var avgRespiratory: Double?
    var avgOxygen: Double?
    var startDate: Date = Date()
    var endDate: Date = Date()
}

@MainActor
final class HealthKitManager: ObservableObject {
    private let store = HKHealthStore()

    @Published var authorized = false
    @Published var errorMessage: String?

    // 今日活动
    @Published var steps: Double = 0
    @Published var distanceKm: Double = 0
    @Published var activeEnergyKcal: Double = 0
    @Published var basalEnergyKcal: Double = 0
    @Published var exerciseMinutes: Double = 0

    // 最新测量值
    @Published var heartRate: Double?
    @Published var heartRateDate: Date?
    @Published var restingHeartRate: Double?
    @Published var walkingHeartRate: Double?
    @Published var hrv: Double?
    @Published var hrvDate: Date?
    @Published var weightKg: Double?
    @Published var oxygenSaturation: Double?
    @Published var respiratoryRate: Double?

    // 昨晚睡眠
    @Published var sleepHours: Double = 0
    @Published var sleepStart: Date?
    @Published var sleepEnd: Date?

    @Published var weekSteps: [DaySteps] = []
    @Published var hrvHistory: [HRVPoint] = []
    @Published var period = PeriodStats()

    /// 由 HRV 粗略换算的压力分（0-100，越高压力越大），仅作参考
    var stressScore: Int? {
        guard let hrv else { return nil }
        let score = 100 - min(max((hrv - 15) / 65, 0), 1) * 100
        return Int(score.rounded())
    }

    var statusText: String {
        guard let hrv else { return "暂无数据" }
        if hrv >= 50 { return "元气满满" }
        if hrv >= 30 { return "状态正常" }
        return "注意压力"
    }

    /// 健康分（0-100）：睡眠 40 + 活动 30 + 静息心率 15 + HRV 15，仅作参考
    var healthScore: Int {
        var score = 0.0
        score += min(period.avgSleepHours / 8, 1) * 40
        score += min(period.avgSteps / 8000, 1) * 30
        if let r = restingHeartRate { score += max(0, min((85 - r) / 35, 1)) * 15 }
        if let h = hrv { score += min(h / 60, 1) * 15 }
        return Int(score.rounded())
    }

    private var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = []
        let ids: [HKQuantityTypeIdentifier] = [
            .stepCount, .distanceWalkingRunning, .activeEnergyBurned, .basalEnergyBurned,
            .appleExerciseTime, .heartRate, .restingHeartRate, .walkingHeartRateAverage,
            .heartRateVariabilitySDNN, .bodyMass, .oxygenSaturation, .respiratoryRate
        ]
        for id in ids {
            if let t = HKObjectType.quantityType(forIdentifier: id) { types.insert(t) }
        }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(sleep) }
        return types
    }

    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            errorMessage = "此设备不支持 HealthKit"
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            authorized = true
            await refresh()
        } catch {
            errorMessage = "授权失败：\(error.localizedDescription)"
        }
    }

    func refresh() async {
        async let a: Void = fetchTodaySums()
        async let b: Void = fetchLatestValues()
        async let c: Void = fetchSleep()
        async let d: Void = fetchWeekSteps()
        async let e: Void = fetchHRVHistory()
        async let f: Void = fetchPeriod(days: period.days)
        _ = await (a, b, c, d, e, f)
    }

    // MARK: - 今日累计

    private func fetchTodaySums() async {
        let start = Calendar.current.startOfDay(for: Date())
        let p = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        steps = await statistic(.stepCount, unit: .count(), predicate: p, options: .cumulativeSum) ?? 0
        distanceKm = (await statistic(.distanceWalkingRunning, unit: .meter(), predicate: p, options: .cumulativeSum) ?? 0) / 1000
        activeEnergyKcal = await statistic(.activeEnergyBurned, unit: .kilocalorie(), predicate: p, options: .cumulativeSum) ?? 0
        basalEnergyKcal = await statistic(.basalEnergyBurned, unit: .kilocalorie(), predicate: p, options: .cumulativeSum) ?? 0
        exerciseMinutes = await statistic(.appleExerciseTime, unit: .minute(), predicate: p, options: .cumulativeSum) ?? 0
    }

    private func statistic(_ id: HKQuantityTypeIdentifier, unit: HKUnit,
                           predicate: NSPredicate, options: HKStatisticsOptions) async -> Double? {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return nil }
        return await withCheckedContinuation { cont in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: options) { _, result, _ in
                let quantity = options == .cumulativeSum ? result?.sumQuantity() : result?.averageQuantity()
                cont.resume(returning: quantity?.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    // MARK: - 最新值

    private func fetchLatestValues() async {
        let bpm = HKUnit.count().unitDivided(by: .minute())
        if let s = await latestSample(.heartRate) {
            heartRate = s.quantity.doubleValue(for: bpm); heartRateDate = s.endDate
        }
        restingHeartRate = await latestSample(.restingHeartRate)?.quantity.doubleValue(for: bpm)
        walkingHeartRate = await latestSample(.walkingHeartRateAverage)?.quantity.doubleValue(for: bpm)
        if let s = await latestSample(.heartRateVariabilitySDNN) {
            hrv = s.quantity.doubleValue(for: .secondUnit(with: .milli)); hrvDate = s.endDate
        }
        weightKg = await latestSample(.bodyMass)?.quantity.doubleValue(for: .gramUnit(with: .kilo))
        oxygenSaturation = await latestSample(.oxygenSaturation)?.quantity.doubleValue(for: .percent())
        respiratoryRate = await latestSample(.respiratoryRate)?.quantity.doubleValue(for: bpm)
    }

    private func latestSample(_ id: HKQuantityTypeIdentifier) async -> HKQuantitySample? {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return nil }
        return await withCheckedContinuation { cont in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                cont.resume(returning: samples?.first as? HKQuantitySample)
            }
            store.execute(query)
        }
    }

    // MARK: - 睡眠

    private func asleepSamples(from: Date, to: Date) async -> [HKCategorySample] {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: [])
        let samples: [HKCategorySample] = await withCheckedContinuation { cont in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                cont.resume(returning: (samples as? [HKCategorySample]) ?? [])
            }
            store.execute(query)
        }
        let asleep: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue
        ]
        return samples.filter { asleep.contains($0.value) }
    }

    private func fetchSleep() async {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let from = cal.date(byAdding: .hour, value: -6, to: todayStart)!
        let to = cal.date(byAdding: .hour, value: 12, to: todayStart)!
        let asleep = await asleepSamples(from: from, to: to)
        sleepHours = asleep.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 3600
        sleepStart = asleep.map(\.startDate).min()
        sleepEnd = asleep.map(\.endDate).max()
    }

    // MARK: - 趋势

    private func fetchWeekSteps() async {
        guard let type = HKObjectType.quantityType(forIdentifier: .stepCount) else { return }
        let cal = Calendar.current
        let start = cal.date(byAdding: .day, value: -6, to: cal.startOfDay(for: Date()))!
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        var interval = DateComponents(); interval.day = 1
        weekSteps = await withCheckedContinuation { cont in
            let query = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: predicate,
                                                    options: .cumulativeSum, anchorDate: start, intervalComponents: interval)
            query.initialResultsHandler = { _, collection, _ in
                var days: [DaySteps] = []
                collection?.enumerateStatistics(from: start, to: Date()) { stat, _ in
                    days.append(DaySteps(date: stat.startDate,
                                         steps: stat.sumQuantity()?.doubleValue(for: .count()) ?? 0))
                }
                Task { @MainActor in cont.resume(returning: days) }
            }
            store.execute(query)
        }
    }

    private func fetchHRVHistory() async {
        guard let type = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }
        let from = Date().addingTimeInterval(-24 * 3600)
        let predicate = HKQuery.predicateForSamples(withStart: from, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        hrvHistory = await withCheckedContinuation { cont in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
                let points = ((samples as? [HKQuantitySample]) ?? []).map {
                    HRVPoint(date: $0.endDate, value: $0.quantity.doubleValue(for: .secondUnit(with: .milli)))
                }
                Task { @MainActor in cont.resume(returning: points) }
            }
            store.execute(query)
        }
    }

    // MARK: - 分析页周期统计

    func fetchPeriod(days: Int) async {
        let cal = Calendar.current
        let end = Date()
        let start = cal.date(byAdding: .day, value: -(days - 1), to: cal.startOfDay(for: end))!
        let p = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let bpm = HKUnit.count().unitDivided(by: .minute())

        var stats = PeriodStats(days: days, startDate: start, endDate: end)
        let totalSteps = await statistic(.stepCount, unit: .count(), predicate: p, options: .cumulativeSum) ?? 0
        stats.avgSteps = totalSteps / Double(days)
        stats.avgHeartRate = await statistic(.heartRate, unit: bpm, predicate: p, options: .discreteAverage)
        stats.avgRespiratory = await statistic(.respiratoryRate, unit: bpm, predicate: p, options: .discreteAverage)
        stats.avgOxygen = await statistic(.oxygenSaturation, unit: .percent(), predicate: p, options: .discreteAverage)
        let asleep = await asleepSamples(from: start.addingTimeInterval(-6 * 3600), to: end)
        let totalSleep = asleep.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 3600
        stats.avgSleepHours = totalSleep / Double(days)
        period = stats
    }
}
