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

struct DayValue: Identifiable {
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

enum MetricKind: String, CaseIterable, Identifiable {
    case steps, sleep, heartRate, restingHeartRate, hrv, oxygen, respiratory
    case weight, activeEnergy, basalEnergy, distance, exercise, walkingHeartRate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .steps: return "步数"
        case .sleep: return "睡眠时长"
        case .heartRate: return "心率"
        case .restingHeartRate: return "静息心率"
        case .hrv: return "心率变异性"
        case .oxygen: return "血氧"
        case .respiratory: return "呼吸频率"
        case .weight: return "体重"
        case .activeEnergy: return "活动能量"
        case .basalEnergy: return "静息能量"
        case .distance: return "步行距离"
        case .exercise: return "运动时间"
        case .walkingHeartRate: return "步行平均心率"
        }
    }

    var unit: String {
        switch self {
        case .steps: return "步"
        case .sleep: return "小时"
        case .heartRate, .restingHeartRate, .respiratory, .walkingHeartRate: return "次/分"
        case .hrv: return "ms"
        case .oxygen: return "%"
        case .weight: return "公斤"
        case .activeEnergy, .basalEnergy: return "千卡"
        case .distance: return "公里"
        case .exercise: return "分钟"
        }
    }

    var explanation: String {
        switch self {
        case .steps: return "每日步数反映日常活动量，建议逐步提升到每天 8,000 步左右。"
        case .sleep: return "成年人建议每晚睡 7-9 小时。入睡时间尽量固定，睡前减少屏幕使用。"
        case .heartRate: return "心率随活动、情绪、咖啡因变化，单次值意义有限，看全天范围和趋势。"
        case .restingHeartRate: return "静息心率长期下降通常代表心肺功能改善，突然升高可能与疲劳、生病有关。"
        case .hrv: return "HRV 越高通常代表恢复状态越好，建议和自己的长期基线比较，而不是和别人比。"
        case .oxygen: return "血氧正常范围一般在 95% 以上，睡眠中短暂下降较常见，持续偏低请咨询医生。"
        case .respiratory: return "成人静息呼吸频率一般为每分钟 12-20 次，睡眠中会更平稳。"
        case .weight: return "体重看周平均趋势，不要被单日波动影响，称重尽量固定时间。"
        case .activeEnergy: return "活动能量是运动和日常活动消耗的能量，不包含基础代谢。"
        case .basalEnergy: return "静息能量是身体维持基本生命活动消耗的能量。"
        case .distance: return "步行与跑步距离，来自 iPhone 和 Apple Watch 的记录。"
        case .exercise: return "Apple 运动时间统计达到快走强度以上的活动分钟数，建议每天 30 分钟。"
        case .walkingHeartRate: return "步行平均心率可以粗略反映步行强度和心肺负担。"
        }
    }
}

@MainActor
final class HealthKitManager: ObservableObject {
    private let store = HKHealthStore()

    @Published var authorized = false
    @Published var errorMessage: String?
    @Published var lastRefresh: Date?
    @Published var authStatusText = "未检查"

    @Published var steps: Double = 0
    @Published var distanceKm: Double = 0
    @Published var activeEnergyKcal: Double = 0
    @Published var basalEnergyKcal: Double = 0
    @Published var exerciseMinutes: Double = 0

    @Published var heartRate: Double?
    @Published var heartRateDate: Date?
    @Published var heartRateMin: Double?
    @Published var heartRateMax: Double?
    @Published var heartRateAvg: Double?
    @Published var restingHeartRate: Double?
    @Published var walkingHeartRate: Double?
    @Published var hrv: Double?
    @Published var hrvDate: Date?
    @Published var weightKg: Double?
    @Published var oxygenSaturation: Double?
    @Published var respiratoryRate: Double?

    @Published var sleepHours: Double = 0
    @Published var sleepStart: Date?
    @Published var sleepEnd: Date?
    @Published var sleepCoreHours: Double = 0
    @Published var sleepDeepHours: Double = 0
    @Published var sleepREMHours: Double = 0
    @Published var sleepAwakeHours: Double = 0

    @Published var weekSteps: [DaySteps] = []
    @Published var hrvHistory: [HRVPoint] = []
    @Published var period = PeriodStats()

    var hasAnyData: Bool {
        steps > 0 || hrv != nil || heartRate != nil || sleepHours > 0 || weightKg != nil
    }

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

    var healthScore: Int {
        var score = 0.0
        score += min(period.avgSleepHours / 8, 1) * 40
        score += min(period.avgSteps / 8000, 1) * 30
        if let r = restingHeartRate { score += max(0, min((85 - r) / 35, 1)) * 15 }
        if let h = hrv { score += min(h / 60, 1) * 15 }
        return Int(score.rounded())
    }

    func currentValue(for kind: MetricKind) -> Double? {
        switch kind {
        case .steps: return steps
        case .sleep: return sleepHours
        case .heartRate: return heartRate
        case .restingHeartRate: return restingHeartRate
        case .hrv: return hrv
        case .oxygen: return oxygenSaturation.map { $0 * 100 }
        case .respiratory: return respiratoryRate
        case .weight: return weightKg
        case .activeEnergy: return activeEnergyKcal
        case .basalEnergy: return basalEnergyKcal
        case .distance: return distanceKm
        case .exercise: return exerciseMinutes
        case .walkingHeartRate: return walkingHeartRate
        }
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
            authStatusText = "设备不支持 HealthKit"
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            authorized = true
            await refresh()
            authStatusText = hasAnyData ? "已授权，数据读取正常" : "已请求授权，但没有读到数据"
            if !hasAnyData {
                errorMessage = "没有读到健康数据。请打开「健康」App → 头像 → App 与服务 → HealthViewer，确认所有类别都已打开；如果列表里没有本 App，说明签名时健康权限被去掉了，需要换一种签名方式重新安装。"
            } else {
                errorMessage = nil
            }
        } catch {
            errorMessage = "授权失败：\(error.localizedDescription)"
            authStatusText = "授权失败"
        }
    }

    func refresh() async {
        async let a: Void = fetchTodaySums()
        async let b: Void = fetchLatestValues()
        async let c: Void = fetchSleep()
        async let d: Void = fetchWeekSteps()
        async let e: Void = fetchHRVHistory()
        async let f: Void = fetchPeriod(days: period.days)
        async let g: Void = fetchHeartRateRange()
        _ = await (a, b, c, d, e, f, g)
        lastRefresh = Date()
    }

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
                let quantity: HKQuantity?
                switch options {
                case .cumulativeSum: quantity = result?.sumQuantity()
                case .discreteMin: quantity = result?.minimumQuantity()
                case .discreteMax: quantity = result?.maximumQuantity()
                default: quantity = result?.averageQuantity()
                }
                cont.resume(returning: quantity?.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    private func fetchHeartRateRange() async {
        let start = Calendar.current.startOfDay(for: Date())
        let p = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let bpm = HKUnit.count().unitDivided(by: .minute())
        heartRateMin = await statistic(.heartRate, unit: bpm, predicate: p, options: .discreteMin)
        heartRateMax = await statistic(.heartRate, unit: bpm, predicate: p, options: .discreteMax)
        heartRateAvg = await statistic(.heartRate, unit: bpm, predicate: p, options: .discreteAverage)
    }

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

    private func sleepSamples(from: Date, to: Date) async -> [HKCategorySample] {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: [])
        return await withCheckedContinuation { cont in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                cont.resume(returning: (samples as? [HKCategorySample]) ?? [])
            }
            store.execute(query)
        }
    }

    private func asleepSamples(from: Date, to: Date) async -> [HKCategorySample] {
        let asleep: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue
        ]
        return await sleepSamples(from: from, to: to).filter { asleep.contains($0.value) }
    }

    private func fetchSleep() async {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let from = cal.date(byAdding: .hour, value: -6, to: todayStart)!
        let to = cal.date(byAdding: .hour, value: 12, to: todayStart)!
        let all = await sleepSamples(from: from, to: to)
        func hours(_ value: HKCategoryValueSleepAnalysis) -> Double {
            all.filter { $0.value == value.rawValue }
                .reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 3600
        }
        sleepCoreHours = hours(.asleepCore) + hours(.asleepUnspecified)
        sleepDeepHours = hours(.asleepDeep)
        sleepREMHours = hours(.asleepREM)
        sleepAwakeHours = hours(.awake)
        let asleep = all.filter {
            [HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
             HKCategoryValueSleepAnalysis.asleepCore.rawValue,
             HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
             HKCategoryValueSleepAnalysis.asleepREM.rawValue].contains($0.value)
        }
        sleepHours = asleep.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 3600
        sleepStart = asleep.map(\.startDate).min()
        sleepEnd = asleep.map(\.endDate).max()
    }

    private func fetchWeekSteps() async {
        let series = await dailySeries(for: .steps, days: 7)
        weekSteps = series.map { DaySteps(date: $0.date, steps: $0.value) }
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

    /// 某个指标最近 N 天的每日数据（详情页趋势图）
    func dailySeries(for kind: MetricKind, days: Int) async -> [DayValue] {
        let cal = Calendar.current
        let start = cal.date(byAdding: .day, value: -(days - 1), to: cal.startOfDay(for: Date()))!

        if kind == .sleep {
            let asleep = await asleepSamples(from: start.addingTimeInterval(-6 * 3600), to: Date())
            var byDay: [Date: Double] = [:]
            for s in asleep {
                // 按醒来那天归属
                let day = cal.startOfDay(for: s.endDate)
                byDay[day, default: 0] += s.endDate.timeIntervalSince(s.startDate) / 3600
            }
            return (0..<days).map { offset in
                let day = cal.date(byAdding: .day, value: offset, to: start)!
                return DayValue(date: day, value: byDay[day] ?? 0)
            }
        }

        let config: (HKQuantityTypeIdentifier, HKUnit, HKStatisticsOptions, Double)
        let bpm = HKUnit.count().unitDivided(by: .minute())
        switch kind {
        case .steps: config = (.stepCount, .count(), .cumulativeSum, 1)
        case .activeEnergy: config = (.activeEnergyBurned, .kilocalorie(), .cumulativeSum, 1)
        case .basalEnergy: config = (.basalEnergyBurned, .kilocalorie(), .cumulativeSum, 1)
        case .distance: config = (.distanceWalkingRunning, .meter(), .cumulativeSum, 0.001)
        case .exercise: config = (.appleExerciseTime, .minute(), .cumulativeSum, 1)
        case .heartRate: config = (.heartRate, bpm, .discreteAverage, 1)
        case .restingHeartRate: config = (.restingHeartRate, bpm, .discreteAverage, 1)
        case .walkingHeartRate: config = (.walkingHeartRateAverage, bpm, .discreteAverage, 1)
        case .hrv: config = (.heartRateVariabilitySDNN, .secondUnit(with: .milli), .discreteAverage, 1)
        case .oxygen: config = (.oxygenSaturation, .percent(), .discreteAverage, 100)
        case .respiratory: config = (.respiratoryRate, bpm, .discreteAverage, 1)
        case .weight: config = (.bodyMass, .gramUnit(with: .kilo), .discreteAverage, 1)
        case .sleep: return []
        }

        guard let type = HKObjectType.quantityType(forIdentifier: config.0) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        var interval = DateComponents(); interval.day = 1
        let isSum = config.2 == .cumulativeSum
        let scale = config.3
        let unit = config.1
        return await withCheckedContinuation { cont in
            let query = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: predicate,
                                                    options: config.2, anchorDate: start, intervalComponents: interval)
            query.initialResultsHandler = { _, collection, _ in
                var days: [DayValue] = []
                collection?.enumerateStatistics(from: start, to: Date()) { stat, _ in
                    let q = isSum ? stat.sumQuantity() : stat.averageQuantity()
                    days.append(DayValue(date: stat.startDate, value: (q?.doubleValue(for: unit) ?? 0) * scale))
                }
                Task { @MainActor in cont.resume(returning: days) }
            }
            store.execute(query)
        }
    }

    /// 分享用健康报告文本
    var reportText: String {
        """
        我的健康报告（\(Date().formatted(date: .abbreviated, time: .shortened))）
        健康分：\(healthScore) 分
        昨晚睡眠：\(sleepHours > 0 ? Fmt.hoursMinutes(sleepHours) : "无记录")
        今日步数：\(Fmt.grouped(steps)) 步 · \(String(format: "%.2f", distanceKm)) 公里
        活动能量：\(Fmt.int(activeEnergyKcal)) 千卡 · 运动 \(Fmt.int(exerciseMinutes)) 分钟
        心率：\(Fmt.int(heartRate)) 次/分（今日 \(Fmt.int(heartRateMin))-\(Fmt.int(heartRateMax))）
        静息心率：\(Fmt.int(restingHeartRate)) 次/分
        HRV：\(Fmt.int(hrv)) ms · 状态：\(statusText)
        血氧：\(oxygenSaturation.map { "\(Int(($0 * 100).rounded()))%" } ?? "--")
        呼吸频率：\(Fmt.oneDecimal(respiratoryRate)) 次/分
        体重：\(Fmt.oneDecimal(weightKg)) 公斤
        近\(period.days)天平均：\(Fmt.grouped(period.avgSteps)) 步/天，睡眠 \(Fmt.hoursMinutes(period.avgSleepHours))/晚
        """
    }
}
