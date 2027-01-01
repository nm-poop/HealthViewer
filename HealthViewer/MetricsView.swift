import SwiftUI
import Charts

struct MetricItem: Identifiable {
    let id = UUID()
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    let value: String
    let detail: String
}

struct MetricsView: View {
    @ObservedObject var health: HealthKitManager
    @State private var search = ""
    @State private var selected: MetricItem?

    private var items: [MetricItem] {
        [
            MetricItem(icon: "figure.walk", color: Color(hex: 0x2E7CF6), title: "步数",
                       subtitle: "建议 8,000 步", value: "\(Fmt.grouped(health.steps)) 步",
                       detail: "今日累计步数，包含 iPhone 与 Apple Watch 的记录。"),
            MetricItem(icon: "flame.fill", color: Color(hex: 0x22B573), title: "活动能量",
                       subtitle: "建议 400 千卡", value: "\(Fmt.int(health.activeEnergyKcal)) 千卡",
                       detail: "今日通过活动消耗的能量。"),
            MetricItem(icon: "flame.fill", color: Color(hex: 0xF59E0B), title: "静息能量",
                       subtitle: "基础能量消耗", value: "\(Fmt.int(health.basalEnergyKcal)) 千卡",
                       detail: "今日静息状态下的基础能量消耗。"),
            MetricItem(icon: "moon.zzz.fill", color: Color(hex: 0x8B5CF6), title: "睡眠时长",
                       subtitle: "建议 8 小时",
                       value: health.sleepHours > 0 ? Fmt.hoursMinutes(health.sleepHours) : "--",
                       detail: sleepDetail),
            MetricItem(icon: "waveform.path.ecg", color: Color(hex: 0x14B8A6), title: "心率变异性",
                       subtitle: "ms", value: "\(Fmt.int(health.hrv)) ms",
                       detail: "HRV 越高通常代表恢复状态越好，建议和自己的长期基线比较。"),
            MetricItem(icon: "heart.fill", color: Color(hex: 0xF43F5E), title: "心率",
                       subtitle: "次/分", value: "\(Fmt.int(health.heartRate)) 次/分",
                       detail: "最新一次心率测量值。"),
            MetricItem(icon: "heart.circle.fill", color: Color(hex: 0xFB7185), title: "静息心率",
                       subtitle: "次/分", value: "\(Fmt.int(health.restingHeartRate)) 次/分",
                       detail: "静息心率长期趋势比单次值更有参考意义。"),
            MetricItem(icon: "figure.walk.motion", color: Color(hex: 0xF97316), title: "步行平均心率",
                       subtitle: "次/分", value: "\(Fmt.int(health.walkingHeartRate)) 次/分",
                       detail: "步行时的平均心率。"),
            MetricItem(icon: "lungs.fill", color: Color(hex: 0x06B6D4), title: "血氧",
                       subtitle: "%",
                       value: health.oxygenSaturation.map { "\(Int(($0 * 100).rounded())) %" } ?? "--",
                       detail: "最新血氧饱和度。"),
            MetricItem(icon: "wind", color: Color(hex: 0x14B8A6), title: "呼吸频率",
                       subtitle: "次/分", value: "\(Fmt.oneDecimal(health.respiratoryRate)) 次/分",
                       detail: "最新呼吸频率。"),
            MetricItem(icon: "location.fill", color: Color(hex: 0x3B82F6), title: "步行距离",
                       subtitle: "公里", value: String(format: "%.2f 公里", health.distanceKm),
                       detail: "今日步行与跑步距离。"),
            MetricItem(icon: "timer", color: Color(hex: 0x0EA5E9), title: "运动时间",
                       subtitle: "分钟", value: "\(Fmt.int(health.exerciseMinutes)) 分钟",
                       detail: "今日 Apple 运动时间。"),
            MetricItem(icon: "scalemass.fill", color: Color(hex: 0xF59E0B), title: "体重",
                       subtitle: "公斤", value: "\(Fmt.oneDecimal(health.weightKg)) 公斤",
                       detail: "最新体重记录。")
        ]
    }

    private var sleepDetail: String {
        if let s = health.sleepStart, let e = health.sleepEnd {
            return "\(s.formatted(date: .omitted, time: .shortened)) 入睡 · \(e.formatted(date: .omitted, time: .shortened)) 醒来"
        }
        return "暂无昨晚睡眠记录。"
    }

    private var filtered: [MetricItem] {
        search.isEmpty ? items : items.filter { $0.title.contains(search) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                Text("指标")
                    .font(.title3.weight(.bold)).foregroundStyle(Theme.ink)

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.subInk)
                    TextField("搜索指标", text: $search)
                        .foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
                .background(Theme.card, in: Capsule())
                .overlay(Capsule().stroke(Color.primary.opacity(0.06)))
                .shadow(color: Color.black.opacity(0.04), radius: 8, y: 3)

                ForEach(filtered) { item in
                    Button { selected = item } label: { row(item) }
                        .buttonStyle(.plain)
                }
                Color.clear.frame(height: 84)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        .refreshable { await health.refresh() }
        .sheet(item: $selected) { item in
            MetricDetailView(item: item, health: health)
                .presentationDetents([.medium, .large])
        }
    }

    private func row(_ item: MetricItem) -> some View {
        HStack(spacing: 14) {
            IconBadge(icon: item.icon, color: item.color, size: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(item.subtitle).font(.subheadline).foregroundStyle(Theme.subInk)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("最新").font(.caption).foregroundStyle(Theme.subInk)
                Text(item.value).font(.headline).foregroundStyle(Theme.ink)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold)).foregroundStyle(Theme.subInk)
        }
        .padding(16)
        .healthCard(radius: 26)
    }
}

struct MetricDetailView: View {
    let item: MetricItem
    @ObservedObject var health: HealthKitManager

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    IconBadge(icon: item.icon, color: item.color, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title).font(.title2.weight(.bold)).foregroundStyle(Theme.ink)
                        Text(item.subtitle).font(.subheadline).foregroundStyle(Theme.subInk)
                    }
                }
                Text(item.value)
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Text(item.detail)
                    .font(.subheadline).foregroundStyle(Theme.subInk)

                if item.title == "步数" && !health.weekSteps.isEmpty {
                    Chart(health.weekSteps) { day in
                        BarMark(x: .value("日期", day.date, unit: .day),
                                y: .value("步数", day.steps))
                            .foregroundStyle(item.color.gradient)
                            .cornerRadius(5)
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisValueLabel(format: .dateTime.weekday(.narrow))
                        }
                    }
                    .frame(height: 200)
                    .padding(.top, 8)
                }
                Spacer()
            }
            .padding(22)
        }
    }
}
