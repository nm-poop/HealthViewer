import SwiftUI
import Charts

/// 二级详情页：每个指标点进来都有趋势图、统计和说明
struct MetricDetailView: View {
    let kind: MetricKind
    @ObservedObject var health: HealthKitManager
    @State private var days = 7
    @State private var series: [DayValue] = []
    @State private var loading = true

    private var values: [Double] { series.map(\.value).filter { $0 > 0 } }
    private var average: Double? { values.isEmpty ? nil : values.reduce(0, +) / Double(values.count) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                currentCard
                periodPicker
                chartCard
                statsRow
                if kind == .sleep { sleepStagesCard }
                if kind == .heartRate { heartRangeCard }
                explanationCard
            }
            .padding(18)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: days) {
            loading = true
            series = await health.dailySeries(for: kind, days: days)
            loading = false
        }
    }

    private var currentCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(kind == .sleep ? "昨晚" : "最新").font(.subheadline).foregroundStyle(Theme.subInk)
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(formatted(health.currentValue(for: kind)))
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Text(kind.unit).font(.headline).foregroundStyle(Theme.subInk)
            }
            if kind == .sleep, let s = health.sleepStart, let e = health.sleepEnd {
                Text("\(s.formatted(date: .omitted, time: .shortened)) 入睡 · \(e.formatted(date: .omitted, time: .shortened)) 醒来")
                    .font(.subheadline).foregroundStyle(Theme.subInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .healthCard()
    }

    private var periodPicker: some View {
        Picker("周期", selection: $days) {
            Text("近7天").tag(7)
            Text("近30天").tag(30)
            Text("近90天").tag(90)
        }
        .pickerStyle(.segmented)
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("趋势").font(.headline).foregroundStyle(Theme.ink)
            if loading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 180)
            } else if values.isEmpty {
                Text("这段时间没有记录")
                    .font(.subheadline).foregroundStyle(Theme.subInk)
                    .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                Chart(series) { day in
                    if kind == .steps || kind == .activeEnergy || kind == .exercise || kind == .sleep {
                        BarMark(x: .value("日期", day.date, unit: .day),
                                y: .value(kind.title, day.value))
                            .foregroundStyle(Theme.accent.gradient)
                            .cornerRadius(4)
                    } else {
                        LineMark(x: .value("日期", day.date, unit: .day),
                                 y: .value(kind.title, day.value))
                            .foregroundStyle(Theme.accent)
                            .interpolationMethod(.catmullRom)
                        PointMark(x: .value("日期", day.date, unit: .day),
                                  y: .value(kind.title, day.value))
                            .foregroundStyle(Theme.accent)
                            .symbolSize(30)
                    }
                    if let average {
                        RuleMark(y: .value("平均", average))
                            .foregroundStyle(Color.orange.opacity(0.7))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            .annotation(position: .top, alignment: .leading) {
                                Text("平均 \(formatted(average))")
                                    .font(.caption2).foregroundStyle(.orange)
                            }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: days > 30 ? 14 : days > 7 ? 7 : 1)) { _ in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.05))
                        AxisValueLabel(format: .dateTime.month().day())
                    }
                }
                .chartYAxis {
                    AxisMarks { _ in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.05))
                        AxisValueLabel()
                    }
                }
                .frame(height: 220)
            }
        }
        .padding(18)
        .healthCard()
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            statBox("平均", formatted(average))
            statBox("最高", formatted(values.max()))
            statBox("最低", formatted(values.min()))
        }
    }

    private func statBox(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.subInk)
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                Text(kind.unit).font(.caption2).foregroundStyle(Theme.subInk)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .healthCard(radius: 20)
    }

    private var sleepStagesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("昨晚睡眠结构").font(.headline).foregroundStyle(Theme.ink)
            stageRow("核心睡眠", health.sleepCoreHours, Color(hex: 0x60A5FA))
            stageRow("深度睡眠", health.sleepDeepHours, Color(hex: 0x4F46E5))
            stageRow("快速眼动", health.sleepREMHours, Color(hex: 0xC084FC))
            stageRow("清醒", health.sleepAwakeHours, Color(hex: 0xF59E0B))
        }
        .padding(18)
        .healthCard()
    }

    private func stageRow(_ title: String, _ hours: Double, _ color: Color) -> some View {
        HStack(spacing: 10) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(title).font(.subheadline).foregroundStyle(Theme.ink)
            Spacer()
            Text(hours > 0 ? Fmt.hoursMinutes(hours) : "--")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
        }
    }

    private var heartRangeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今日心率范围").font(.headline).foregroundStyle(Theme.ink)
            HStack {
                statBox("最低", Fmt.int(health.heartRateMin))
                statBox("平均", Fmt.int(health.heartRateAvg))
                statBox("最高", Fmt.int(health.heartRateMax))
            }
            Text("静息心率 \(Fmt.int(health.restingHeartRate)) 次/分 · 步行平均 \(Fmt.int(health.walkingHeartRate)) 次/分")
                .font(.subheadline).foregroundStyle(Theme.subInk)
        }
        .padding(18)
        .healthCard()
    }

    private var explanationCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("说明", systemImage: "info.circle.fill")
                .font(.headline).foregroundStyle(Theme.accent)
            Text(kind.explanation)
                .font(.subheadline).foregroundStyle(Theme.subInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .healthCard()
    }

    private func formatted(_ value: Double?) -> String {
        guard let value else { return "--" }
        switch kind {
        case .steps, .activeEnergy, .basalEnergy, .exercise:
            return Fmt.grouped(value)
        case .sleep, .distance, .weight, .respiratory:
            return String(format: "%.1f", value)
        default:
            return "\(Int(value.rounded()))"
        }
    }
}
