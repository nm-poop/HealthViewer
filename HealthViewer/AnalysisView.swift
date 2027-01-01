import SwiftUI

struct AnalysisView: View {
    @ObservedObject var health: HealthKitManager
    @State private var days = 7

    private var scoreLabel: String {
        switch health.healthScore {
        case 85...: return "优秀"
        case 70..<85: return "良好"
        case 55..<70: return "一般"
        default: return "待改善"
        }
    }

    private var scoreComment: String {
        if health.period.avgSleepHours < 6.5 { return "平均睡眠偏短，恢复时长还不够。" }
        if health.period.avgSteps < 5000 { return "日常活动量偏低，可以多走一走。" }
        return "整体状态不错，继续保持。"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                periodPicker
                scoreCard
                Text("维度概览")
                    .font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                dimensionCards
                dimensionRows
                Color.clear.frame(height: 90)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        .navigationTitle("分析")
        .refreshable { await health.refresh() }
    }

    private var periodPicker: some View {
        HStack(spacing: 0) {
            ForEach([7, 30, 90], id: \.self) { d in
                Button {
                    days = d
                    Task { await health.fetchPeriod(days: d) }
                } label: {
                    Text("近\(d)天")
                        .font(.subheadline.weight(days == d ? .semibold : .regular))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(days == d ? Theme.card : Color.clear, in: Capsule())
                        .shadow(color: days == d ? Color.black.opacity(0.06) : .clear, radius: 6, y: 2)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Theme.softCard.opacity(0.8), in: Capsule())
    }

    private var scoreCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("健康状态").font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                Image(systemName: "info.circle").foregroundStyle(Theme.subInk)
                Spacer()
                Text(scoreLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Theme.accent.opacity(0.12), in: Capsule())
            }
            Label("\(health.period.startDate.formatted(.dateTime.year().month().day())) - \(health.period.endDate.formatted(.dateTime.year().month().day()))",
                  systemImage: "calendar")
                .font(.subheadline).foregroundStyle(Theme.subInk)

            HStack(alignment: .center, spacing: 14) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Theme.accent)
                    .frame(width: 5, height: 64)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .lastTextBaseline, spacing: 4) {
                        Text("\(health.healthScore)")
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                        Text("分").font(.title3.weight(.semibold)).foregroundStyle(Theme.accent)
                    }
                    Text("健康分").font(.caption).foregroundStyle(Theme.subInk)
                }
                Text(scoreComment)
                    .font(.subheadline).foregroundStyle(Theme.subInk)
            }

            Divider().opacity(0.5)

            HStack {
                HStack(spacing: 10) {
                    IconBadge(icon: "moon.zzz.fill", color: Color(hex: 0x8B5CF6), size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("主要影响").font(.caption).foregroundStyle(Theme.subInk)
                        Text(health.period.avgSleepHours < 7 ? "睡眠" : "活动量")
                            .font(.headline).foregroundStyle(Theme.ink)
                    }
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text("下一步").font(.caption).foregroundStyle(Theme.subInk)
                    Text(health.period.avgSleepHours < 7 ? "今晚早点睡" : "保持每日步数")
                        .font(.headline).foregroundStyle(Theme.ink)
                }
            }
        }
        .padding(20)
        .healthCard()
    }

    private var dimensionCards: some View {
        HStack(spacing: 12) {
            miniCard(icon: "lungs.fill", title: "呼吸", color: Color(hex: 0x06B6D4),
                     value: Fmt.oneDecimal(health.period.avgRespiratory), unit: "次/分")
            miniCard(icon: "heart.fill", title: "心率", color: Color(hex: 0xF43F5E),
                     value: Fmt.int(health.period.avgHeartRate), unit: "次/分")
            miniCard(icon: "drop.fill", title: "血氧", color: Color(hex: 0x8B5CF6),
                     value: health.period.avgOxygen.map { String(format: "%.1f", $0 * 100) } ?? "--", unit: "%")
        }
    }

    private func miniCard(icon: String, title: String, color: Color, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                IconBadge(icon: icon, color: color, size: 34)
                Text(title).font(.subheadline).foregroundStyle(Theme.subInk)
            }
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value).font(.title2.weight(.bold)).foregroundStyle(Theme.ink)
                Text(unit).font(.caption).foregroundStyle(Theme.subInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(color.opacity(0.06), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(color.opacity(0.18)))
    }

    private var dimensionRows: some View {
        VStack(spacing: 14) {
            linkRow(kind: .sleep, icon: "moon.zzz.fill", color: Color(hex: 0x8B5CF6), title: "睡眠",
                status: health.period.avgSleepHours >= 7 ? "良好" : "一般",
                statusColor: health.period.avgSleepHours >= 7 ? .green : .orange,
                value: Fmt.hoursMinutes(health.period.avgSleepHours), unit: "平均")
            linkRow(kind: .hrv, icon: "bolt.heart.fill", color: Color(hex: 0x06B6D4), title: "压力",
                status: (health.stressScore ?? 0) < 50 ? "正常" : "偏高",
                statusColor: (health.stressScore ?? 0) < 50 ? Color(hex: 0x06B6D4) : .orange,
                value: health.stressScore.map { "\($0)" } ?? "--", unit: "分")
            linkRow(kind: .weight, icon: "figure.arms.open", color: Color(hex: 0x22B573), title: "代谢",
                status: "体重", statusColor: Color(hex: 0x22B573),
                value: Fmt.oneDecimal(health.weightKg), unit: "kg")
            linkRow(kind: .steps, icon: "figure.run", color: Color(hex: 0xF59E0B), title: "运动",
                status: health.period.avgSteps >= 8000 ? "优秀" : health.period.avgSteps >= 5000 ? "良好" : "偏低",
                statusColor: health.period.avgSteps >= 5000 ? .green : .orange,
                value: Fmt.grouped(health.period.avgSteps), unit: "步/天")
        }
    }

    private func linkRow(kind: MetricKind, icon: String, color: Color, title: String, status: String,
                         statusColor: Color, value: String, unit: String) -> some View {
        NavigationLink {
            MetricDetailView(kind: kind, health: health)
        } label: {
            row(icon: icon, color: color, title: title, status: status,
                statusColor: statusColor, value: value, unit: unit)
        }
        .buttonStyle(.plain)
    }

    private func row(icon: String, color: Color, title: String, status: String,
                     statusColor: Color, value: String, unit: String) -> some View {
        HStack(spacing: 14) {
            IconBadge(icon: icon, color: color, size: 54)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(status).font(.subheadline).foregroundStyle(statusColor)
            }
            Spacer()
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(value).font(.title2.weight(.bold)).foregroundStyle(Theme.ink)
                Text(unit).font(.caption).foregroundStyle(Theme.subInk)
            }
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.subInk)
        }
        .padding(16)
        .healthCard(radius: 24)
    }
}
